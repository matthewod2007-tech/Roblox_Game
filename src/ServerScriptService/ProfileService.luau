--!strict
-- ProfileService.luau
-- Server-side player persistence with Schema v4:
-- - Field-level validation & in-place repair + FNV-1a critical checksums (Phase 1)
-- - Exponential backoff retries (fast on shutdown, up to 30s on autosave) (Phase 2)
-- - Offline Safe-Mode on load failure (never overwrites real saves + HUD banner) (Phase 2)
-- - Cross-server JobId session locking + revision compare-and-swap auto-merge (Phase 2)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SchemaV4 = require(Modules:WaitForChild("Data"):WaitForChild("SchemaV4"))
local ProfileMigration = require(script.Parent:WaitForChild("ProfileMigration"))

local DataStoreStatusRemote = Remotes:FindFirstChild("DataStoreStatus") :: RemoteEvent?

local ProfileService = {}

-- Keep v1 DataStore name so existing player profiles migrate seamlessly to Schema v4
local DATASTORE_NAME = "PixelDragRacer_Profile_v1"
local SESSION_LOCK_TTL = 180 -- seconds before a crashed server's session lock is considered stale
local MAX_RETRIES_PER_OP = 3
local MAX_AUTOSAVE_BACKOFF = 30
local SERVER_JOB_ID = if game.JobId ~= "" then game.JobId else ("Studio_" .. tostring(os.time()))

local profileStore: DataStore? = nil
do
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		profileStore = store
	else
		warn("[ProfileService] DataStore unavailable (local Studio without API access). Entering Offline Safe-Mode.")
	end
end

type RetryEntry = {
	nextAttempt: number,
	backoffSec: number,
	attempts: number,
}

local playerProfiles: { [number]: any } = {}
local dirtyProfiles: { [number]: boolean } = {}
local activeSaves: { [number]: boolean } = {}
local readOnlyOffline: { [number]: boolean } = {}
local loadedRevisions: { [number]: number } = {}
local retryQueue: { [number]: RetryEntry } = {}
local lastMigrationReports: { [number]: any } = {}

---------------------------------------------------------------------
-- STATUS BROADCAST & RETRY HELPERS
---------------------------------------------------------------------
local function notifyDataStoreStatus(player: Player, status: string, message: string)
	if not DataStoreStatusRemote then
		DataStoreStatusRemote = Remotes:FindFirstChild("DataStoreStatus") :: RemoteEvent?
	end
	if DataStoreStatusRemote and player.Parent == Players then
		DataStoreStatusRemote:FireClient(player, {
			Status = status,
			Message = message,
		})
	end
end

-- Exponential backoff retry helper: 1s -> 2s -> 4s (max 3 retries)
local function executeWithRetry(label: string, fn: () -> any, isShutdown: boolean?): (boolean, any)
	local delaySec = 1
	local maxAttempts = MAX_RETRIES_PER_OP
	local lastErr: any = nil

	for attempt = 1, maxAttempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		if attempt < maxAttempts then
			warn(
				string.format(
					"[ProfileService] %s failed (attempt %d/%d): %s — retrying in %ds",
					label,
					attempt,
					maxAttempts,
					tostring(result),
					delaySec
				)
			)
			task.wait(delaySec)
			local cap = if isShutdown then 4 else MAX_AUTOSAVE_BACKOFF
			delaySec = math.min(delaySec * 2, cap)
		end
	end

	return false, lastErr
end

-- Non-conflicting field auto-merge when remote DataStore revision advanced ahead of our loaded revision
local function mergeRemoteChanges(snapshot: { [string]: any }, remote: { [string]: any })
	if type(remote) ~= "table" then
		return
	end

	-- Union OwnedCars & GarageSlots + OwnedUpgrades
	if type(remote.GarageSlots) == "table" and type(snapshot.GarageSlots) == "table" then
		for carId, rSlot in pairs(remote.GarageSlots) do
			if type(carId) == "string" and type(rSlot) == "table" then
				local lSlot = snapshot.GarageSlots[carId]
				if not lSlot then
					snapshot.GarageSlots[carId] = SchemaV4.DeepCopy(rSlot)
					if type(snapshot.OwnedCars) == "table" then
						snapshot.OwnedCars[carId] = true
					end
				elseif type(lSlot) == "table" then
					if type(rSlot.OwnedUpgrades) == "table" and type(lSlot.OwnedUpgrades) == "table" then
						for upgId, owned in pairs(rSlot.OwnedUpgrades) do
							if owned == true then
								lSlot.OwnedUpgrades[upgId] = true
							end
						end
					end
					if type(rSlot.BestQuarterET) == "number" and rSlot.BestQuarterET < (lSlot.BestQuarterET or 99.999) then
						lSlot.BestQuarterET = rSlot.BestQuarterET
					end
					if type(rSlot.BestEighthET) == "number" and rSlot.BestEighthET < (lSlot.BestEighthET or 99.999) then
						lSlot.BestEighthET = rSlot.BestEighthET
					end
					if type(rSlot.BestTrapMPH) == "number" and rSlot.BestTrapMPH > (lSlot.BestTrapMPH or 0) then
						lSlot.BestTrapMPH = rSlot.BestTrapMPH
					end
				end
			end
		end
	end

	-- Best career records (min ET, max MPH/Wins)
	if type(remote.Stats) == "table" and type(snapshot.Stats) == "table" then
		for _, etKey in ipairs({ "BestQuarterET", "BestEighthET", "BestHalfET", "BestMileET" }) do
			local rv = remote.Stats[etKey]
			if type(rv) == "number" and rv > 0 and rv < (snapshot.Stats[etKey] or 99.999) then
				snapshot.Stats[etKey] = rv
			end
		end
		if type(remote.Stats.BestTrapMPH) == "number" and remote.Stats.BestTrapMPH > (snapshot.Stats.BestTrapMPH or 0) then
			snapshot.Stats.BestTrapMPH = remote.Stats.BestTrapMPH
		end
		for _, maxKey in ipairs({ "Wins", "Losses", "TournamentsWon" }) do
			local rv = remote.Stats[maxKey]
			if type(rv) == "number" and rv > (snapshot.Stats[maxKey] or 0) then
				snapshot.Stats[maxKey] = rv
			end
		end
	end

	-- Union ProcessedReceipts & OwnedPasses (never lose real Robux purchases!)
	if type(remote.Monetization) == "table" and type(snapshot.Monetization) == "table" then
		if type(remote.Monetization.ProcessedReceipts) == "table" and type(snapshot.Monetization.ProcessedReceipts) == "table" then
			for rid, v in pairs(remote.Monetization.ProcessedReceipts) do
				if v then
					snapshot.Monetization.ProcessedReceipts[rid] = v
				end
			end
		end
		if type(remote.Monetization.OwnedPasses) == "table" and type(snapshot.Monetization.OwnedPasses) == "table" then
			for passKey, owned in pairs(remote.Monetization.OwnedPasses) do
				if owned == true then
					snapshot.Monetization.OwnedPasses[passKey] = true
				end
			end
		end
	end

	-- Union Story unlocks/completions/collectibles & Retention redeemed codes
	if type(remote.Story) == "table" and type(snapshot.Story) == "table" then
		for _, mapKey in ipairs({ "CompletedEvents", "UnlockedTracks", "ClaimedBossCars", "Collectibles", "SeenCutscenes" }) do
			if type(remote.Story[mapKey]) == "table" and type(snapshot.Story[mapKey]) == "table" then
				for k, v in pairs(remote.Story[mapKey]) do
					if v == true then
						snapshot.Story[mapKey][k] = true
					end
				end
			end
		end
		if type(remote.Story.CurrentChapter) == "number" and remote.Story.CurrentChapter > (snapshot.Story.CurrentChapter or 1) then
			snapshot.Story.CurrentChapter = remote.Story.CurrentChapter
		end
	end

	if type(remote.Retention) == "table" and type(snapshot.Retention) == "table" then
		if type(remote.Retention.RedeemedCodes) == "table" and type(snapshot.Retention.RedeemedCodes) == "table" then
			for code, v in pairs(remote.Retention.RedeemedCodes) do
				if v == true then
					snapshot.Retention.RedeemedCodes[code] = true
				end
			end
		end
	end
end

---------------------------------------------------------------------
-- UTILITIES & VALIDATION
---------------------------------------------------------------------
ProfileService.DeepCopy = SchemaV4.DeepCopy

function ProfileService.ValidateProfile(profile: any): (boolean, string?)
	local _isHealthy, _repairedCount, fatalErr = SchemaV4.ValidateAndRepair(profile)
	if fatalErr then
		return false, fatalErr
	end
	return true, nil
end

function ProfileService.MigrateAndReconcile(saved: any, playerLabel: string?): (any, any)
	return ProfileMigration.MigrateAndReconcile(saved, playerLabel)
end

function ProfileService.DryRunMigration(saved: any): (boolean, any, any)
	return ProfileMigration.DryRunValidate(saved)
end

function ProfileService.GetLastMigrationReport(player: Player): any?
	return lastMigrationReports[player.UserId]
end

function ProfileService.IsOfflineSafeMode(player: Player): boolean
	return readOnlyOffline[player.UserId] == true
end

---------------------------------------------------------------------
-- LEADERSTATS
---------------------------------------------------------------------
function ProfileService.UpdateLeaderstats(player: Player, profile: any)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player

		local cashVal = Instance.new("IntValue")
		cashVal.Name = "Cash"
		cashVal.Parent = ls

		local winsVal = Instance.new("IntValue")
		winsVal.Name = "Wins"
		winsVal.Parent = ls

		local bestVal = Instance.new("StringValue")
		bestVal.Name = "Best 1/4"
		bestVal.Parent = ls
	end

	local cashVal = ls:FindFirstChild("Cash") :: IntValue?
	if cashVal then
		cashVal.Value = math.floor(profile.Cash or 0)
	end
	local winsVal = ls:FindFirstChild("Wins") :: IntValue?
	if winsVal then
		winsVal.Value = math.floor(profile.Stats.Wins or 0)
	end
	local bestVal = ls:FindFirstChild("Best 1/4") :: StringValue?
	if bestVal then
		local bestET = profile.Stats.BestQuarterET or 99.999
		bestVal.Value = if bestET < 90 then string.format("%.3fs", bestET) else "--"
	end
end

---------------------------------------------------------------------
-- LOAD / SAVE / ACCESS
---------------------------------------------------------------------
function ProfileService.LoadProfile(player: Player): any
	local userId = player.UserId
	local profile = SchemaV4.CreateDefaultProfile()
	local migrationReport: any = nil
	local isOffline = false
	local key = "u_" .. tostring(userId)

	if profileStore then
		local ok, rawData = executeWithRetry("GetAsync(" .. player.Name .. ")", function()
			return (profileStore :: DataStore):GetAsync(key)
		end, false)

		if ok and type(rawData) == "table" then
			-- Respect active cross-server session lock briefly in case the prior server is finishing PlayerRemoving
			local lock = rawData._SessionLock
			if type(lock) == "table" and lock.JobId ~= SERVER_JOB_ID then
				local lockAge = os.time() - (tonumber(lock.Timestamp) or 0)
				if lockAge >= 0 and lockAge < SESSION_LOCK_TTL then
					warn(
						string.format(
							"[ProfileService] Active session lock on %s from %s (age %ds) — waiting 1.5s for release.",
							player.Name,
							tostring(lock.JobId),
							lockAge
						)
					)
					task.wait(1.5)
					local ok2, rawData2 = executeWithRetry("GetAsyncLockRecheck(" .. player.Name .. ")", function()
						return (profileStore :: DataStore):GetAsync(key)
					end, false)
					if ok2 and rawData2 ~= nil then
						rawData = rawData2
					end
				end
			end

			rawData = SchemaV4.UnpackFromStorage(rawData)
			local migrated, report = ProfileMigration.MigrateAndReconcile(rawData, player.Name)
			migrationReport = report
			if report.FatalError then
				warn("[ProfileService] Fatal load corruption for " .. player.Name .. ": " .. tostring(report.FatalError))
				isOffline = true -- Protect existing DataStore record from accidental overwrite!
			else
				profile = migrated
				if report.RepairedCount > 0 then
					warn(
						string.format(
							"[ProfileService] Repaired %d profile field(s) for %s: %s",
							report.RepairedCount,
							player.Name,
							table.concat(report.RepairNotes, "; ")
						)
					)
				end
			end
		elseif not ok then
			warn("[ProfileService] GetAsync failed after retries for " .. player.Name .. ": " .. tostring(rawData) .. " — entering Offline Safe-Mode.")
			isOffline = true
		end
	else
		isOffline = true
	end

	if (tonumber(profile.Retention.FirstJoinUnix) or 0) <= 0 then
		profile.Retention.FirstJoinUnix = os.time()
	end

	-- Apply live Admin Account privileges (computed server-side from UserId/Group; never trusted from DataStore!)
	local isAdmin = GameConfig.ADMIN.IsAdmin(player)
	profile.IsAdmin = isAdmin
	if isAdmin then
		for _, trk in ipairs(GameConfig.TRACKS) do
			profile.Story.UnlockedTracks[trk.Id] = true
		end
		profile.Monetization.OwnedPasses.DoubleCash = true
		profile.Monetization.OwnedPasses.VIPClub = true
		profile.Monetization.OwnedPasses.CustomFlex = true
		profile.Season.PremiumUnlocked = true
	else
		for carId in pairs(profile.GarageSlots) do
			local cDef = GameConfig.FindCarById(carId)
			if cDef and cDef.AdminExclusive then
				profile.GarageSlots[carId] = nil
				profile.OwnedCars[carId] = nil
			end
		end
		if not profile.GarageSlots[profile.SelectedCar] then
			if not profile.GarageSlots.civic_92 then
				profile.GarageSlots.civic_92 = SchemaV4.CreateDefaultCarSlot("civic_92", "ducktail")
				profile.OwnedCars.civic_92 = true
			end
			profile.SelectedCar = next(profile.GarageSlots) or "civic_92"
		end
	end

	profile._Checksum = SchemaV4.ComputeCriticalChecksum(profile)
	profile._ReadOnlyOffline = if isOffline then true else nil

	playerProfiles[userId] = profile
	readOnlyOffline[userId] = isOffline
	loadedRevisions[userId] = tonumber(profile._SaveRev) or 0
	dirtyProfiles[userId] = (not isOffline)
		and (migrationReport ~= nil and (migrationReport.FromVersion < SchemaV4.VERSION or migrationReport.RepairedCount > 0))
	lastMigrationReports[userId] = migrationReport

	if isAdmin then
		local adminCarId = GameConfig.ADMIN.ADMIN_CAR_ID
		if adminCarId and not profile.GarageSlots[adminCarId] then
			ProfileService.GrantCar(player, adminCarId, true)
		end
	end

	ProfileService.UpdateLeaderstats(player, profile)

	if isOffline then
		task.defer(function()
			notifyDataStoreStatus(player, "OFFLINE_SAFE", "OFFLINE SAFE-MODE — SAVES PAUSED")
		end)
	else
		task.defer(function()
			notifyDataStoreStatus(player, "ONLINE", "")
		end)
	end

	return profile
end

function ProfileService.HasDataStore(): boolean
	return profileStore ~= nil
end

function ProfileService.GrantCar(player: Player, carId: string, autoSelect: boolean?): boolean
	local car = GameConfig.FindCarById(carId)
	if not car then
		return false
	end
	local profile = ProfileService.GetProfile(player)
	if profile.GarageSlots[carId] then
		return false
	end
	local newSlot = SchemaV4.CreateDefaultCarSlot(carId)
	if type(car.BossCosmetics) == "table" then
		for ck, cv in pairs(car.BossCosmetics) do
			(newSlot.Cosmetics :: any)[ck] = SchemaV4.DeepCopy(cv)
		end
	end
	profile.GarageSlots[carId] = newSlot
	profile.OwnedCars[carId] = true
	if autoSelect then
		profile.SelectedCar = carId
	end
	ProfileService.MarkDirty(player)
	return true
end

function ProfileService.GetProfile(player: Player): any
	local existing = playerProfiles[player.UserId]
	if existing then
		return existing
	end
	return ProfileService.LoadProfile(player)
end

function ProfileService.GetActiveSlot(player: Player): (any, any, string)
	local profile = ProfileService.GetProfile(player)
	local carId = profile.SelectedCar
	local slot = profile.GarageSlots[carId]
	if not slot then
		slot = SchemaV4.CreateDefaultCarSlot(carId)
		profile.GarageSlots[carId] = slot
		profile.OwnedCars[carId] = true
	end
	return profile, slot, carId
end

function ProfileService.GetSnapshot(player: Player): any
	local snap = SchemaV4.DeepCopy(ProfileService.GetProfile(player))
	-- On-demand telemetry loading: omit heavy replay sample arrays from frequent profile sync payloads
	if type(snap) == "table" and type(snap.TournamentReplays) == "table" then
		snap.TournamentReplayCount = #snap.TournamentReplays
		snap.TournamentReplays = {}
	end
	return snap
end

function ProfileService.MarkDirty(player: Player)
	dirtyProfiles[player.UserId] = true
end

export type SaveOptions = {
	ReleaseLock: boolean?,
	IsShutdown: boolean?,
}

function ProfileService.SaveProfile(player: Player, opts: SaveOptions?): boolean
	local userId = player.UserId
	local profile = playerProfiles[userId]
	if not profile or not profileStore then
		return false
	end
	-- Offline Safe-Mode guard: NEVER overwrite a player's real DataStore save if initial load failed!
	if readOnlyOffline[userId] then
		return false
	end
	if activeSaves[userId] then
		return false
	end

	local releaseLock = if opts and opts.ReleaseLock == true then true else false
	local isShutdown = if opts and opts.IsShutdown == true then true else false

	-- Field-level validate & repair in-place; NEVER wipe player data to default on failure!
	local _isHealthy, repairedCount, fatalErr, repairNotes = SchemaV4.ValidateAndRepair(profile)
	if fatalErr then
		warn(
			string.format(
				"[ProfileService] Aborting save for %s due to catastrophic corruption: %s",
				player.Name,
				fatalErr
			)
		)
		return false
	end
	if repairedCount > 0 then
		warn(
			string.format(
				"[ProfileService] Auto-repaired %d field(s) before saving for %s: %s",
				repairedCount,
				player.Name,
				table.concat(repairNotes, "; ")
			)
		)
	end

	activeSaves[userId] = true
	local snapshot = SchemaV4.DeepCopy(profile)
	snapshot.IsAdmin = nil -- Transient live flag; never persist admin flag into DataStore
	snapshot._ReadOnlyOffline = nil
	snapshot._LastSavedAt = os.time()

	local expectedRev = loadedRevisions[userId] or 0
	local committedRev = expectedRev
	local mergedConflict = false
	local key = "u_" .. tostring(userId)

	local ok, err = executeWithRetry("UpdateAsync(" .. player.Name .. ")", function()
		(profileStore :: DataStore):UpdateAsync(key, function(oldData: any)
			local unpackedOld = if type(oldData) == "table" then SchemaV4.UnpackFromStorage(oldData) else nil
			local prevRev = if type(unpackedOld) == "table" then (tonumber(unpackedOld._SaveRev) or 0) else 0

			-- Revision conflict / cross-server lock check -> auto-merge non-conflicting additive fields
			if type(unpackedOld) == "table" and prevRev > expectedRev then
				mergedConflict = true
				mergeRemoteChanges(snapshot, unpackedOld)
				SchemaV4.ValidateAndRepair(snapshot)
			end

			committedRev = prevRev + 1
			snapshot._SaveRev = committedRev
			snapshot._Checksum = SchemaV4.ComputeCriticalChecksum(snapshot)

			if releaseLock then
				snapshot._SessionLock = nil
			else
				snapshot._SessionLock = {
					JobId = SERVER_JOB_ID,
					Timestamp = os.time(),
				}
			end

			return SchemaV4.PackForStorage(snapshot)
		end)
	end, isShutdown)

	activeSaves[userId] = false

	if ok then
		profile._SaveRev = committedRev
		profile._Checksum = snapshot._Checksum
		loadedRevisions[userId] = committedRev
		dirtyProfiles[userId] = false
		if retryQueue[userId] then
			retryQueue[userId] = nil
			notifyDataStoreStatus(player, "ONLINE", "")
		end
		if mergedConflict then
			warn(
				string.format(
					"[ProfileService] Auto-merged revision conflict for %s (rev %d -> %d).",
					player.Name,
					expectedRev,
					committedRev
				)
			)
		end
		return true
	else
		warn("[ProfileService] UpdateAsync failed after retries for " .. player.Name .. ": " .. tostring(err))
		if not isShutdown and player.Parent == Players then
			local prev = retryQueue[userId]
			local nextBackoff = if prev then math.min(prev.backoffSec * 2, MAX_AUTOSAVE_BACKOFF) else 4
			retryQueue[userId] = {
				nextAttempt = os.clock() + nextBackoff,
				backoffSec = nextBackoff,
				attempts = (if prev then prev.attempts else 0) + 1,
			}
			dirtyProfiles[userId] = true
			notifyDataStoreStatus(player, "RETRYING", "SYNC RETRYING...")
		end
		return false
	end
end

function ProfileService.ReleaseProfile(player: Player)
	local userId = player.UserId
	ProfileService.SaveProfile(player, { ReleaseLock = true, IsShutdown = true })
	playerProfiles[userId] = nil
	dirtyProfiles[userId] = nil
	activeSaves[userId] = nil
	readOnlyOffline[userId] = nil
	loadedRevisions[userId] = nil
	retryQueue[userId] = nil
	lastMigrationReports[userId] = nil
end

function ProfileService.SaveAll()
	local players = Players:GetPlayers()
	local remaining = #players
	if remaining == 0 then
		return
	end
	local done = false
	for _, player in ipairs(players) do
		task.spawn(function()
			ProfileService.SaveProfile(player, { ReleaseLock = true, IsShutdown = true })
			remaining -= 1
			if remaining <= 0 then
				done = true
			end
		end)
	end
	local deadline = os.clock() + 24 -- Stay safely inside Roblox's 30s BindToClose budget
	while not done and os.clock() < deadline do
		task.wait(0.1)
	end
end

-- Periodic background autosave for dirty profiles (every 120s)
task.spawn(function()
	while true do
		task.wait(120)
		for _, player in ipairs(Players:GetPlayers()) do
			local uid = player.UserId
			if dirtyProfiles[uid] and not retryQueue[uid] and not readOnlyOffline[uid] then
				ProfileService.SaveProfile(player)
			end
		end
	end
end)

-- Exponential backoff background retry worker for failed mid-session saves (checks every 2s)
task.spawn(function()
	while true do
		task.wait(2)
		local now = os.clock()
		for _, player in ipairs(Players:GetPlayers()) do
			local uid = player.UserId
			local entry = retryQueue[uid]
			if entry and now >= entry.nextAttempt and not activeSaves[uid] then
				ProfileService.SaveProfile(player)
			end
		end
	end
end)

return ProfileService
