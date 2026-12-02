--!strict
-- ProfileService.luau
-- Server-side player persistence with Schema v2 (per-car GarageSlots),
-- lossless v1 -> v2 migration, atomic UpdateAsync saving, and leaderstats sync.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))

local ProfileService = {}

-- Keep v1 DataStore name so existing player profiles migrate seamlessly to Schema v2
local DATASTORE_NAME = "PixelDragRacer_Profile_v1"
local profileStore: DataStore? = nil
do
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		profileStore = store
	else
		warn("[ProfileService] DataStore unavailable (local Studio without API access). Progress lasts for this session.")
	end
end

local playerProfiles: { [number]: any } = {}
local dirtyProfiles: { [number]: boolean } = {}
local activeSaves: { [number]: boolean } = {}

---------------------------------------------------------------------
-- UTILITIES
---------------------------------------------------------------------
local function deepCopy(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local copy = {}
	for k, v in pairs(t) do
		copy[k] = deepCopy(v)
	end
	return copy
end

ProfileService.DeepCopy = deepCopy

local function fillMissing(target: { [any]: any }, defaults: { [any]: any })
	for k, v in pairs(defaults) do
		if target[k] == nil then
			target[k] = deepCopy(v)
		elseif type(v) == "table" and type(target[k]) == "table" then
			fillMissing(target[k], v)
		end
	end
end

local function reconcileCarSlot(carId: string, rawSlot: any): any
	local defSlot = GameConfig.CreateDefaultCarSlot(carId)
	if type(rawSlot) ~= "table" then
		return defSlot
	end

	local slot = deepCopy(rawSlot)
	fillMissing(slot, defSlot)

	-- Ensure every stock upgrade is always owned and every category has a valid equipped part
	for _, cat in ipairs(GameConfig.UPGRADE_CATEGORIES) do
		local list = GameConfig.UPGRADES[cat]
		if list and list[1] then
			local stockId = list[1].Id
			slot.OwnedUpgrades[stockId] = true

			local eqId = slot.Equipped[cat]
			if type(eqId) ~= "string" or not GameConfig.FindUpgrade(cat, eqId) or not slot.OwnedUpgrades[eqId] then
				slot.Equipped[cat] = stockId
			end
		end
	end

	-- Clamp cosmetics (respecting Suspension stance range + Phase 2 liveries/underglow/tire lettering)
	if type(slot.Cosmetics.Paint) ~= "table" or #slot.Cosmetics.Paint < 3 then
		slot.Cosmetics.Paint = deepCopy(defSlot.Cosmetics.Paint)
	end
	if type(slot.Cosmetics.RimColor) ~= "table" or #slot.Cosmetics.RimColor < 3 then
		slot.Cosmetics.RimColor = deepCopy(defSlot.Cosmetics.RimColor)
	end
	if type(slot.Cosmetics.Spoiler) ~= "string" or not GameConfig.FindSpoilerById(slot.Cosmetics.Spoiler) then
		slot.Cosmetics.Spoiler = defSlot.Cosmetics.Spoiler
	end
	if type(slot.Cosmetics.Livery) ~= "string" or not GameConfig.FindLiveryByCode(slot.Cosmetics.Livery) then
		slot.Cosmetics.Livery = "none"
	end
	slot.Cosmetics.UnderglowEnabled = slot.Cosmetics.UnderglowEnabled == true
	if type(slot.Cosmetics.UnderglowColor) ~= "table" or #slot.Cosmetics.UnderglowColor < 3 then
		slot.Cosmetics.UnderglowColor = deepCopy(defSlot.Cosmetics.UnderglowColor)
	end
	if type(slot.Cosmetics.TireLettering) ~= "string" or not GameConfig.FindTireLetteringByCode(slot.Cosmetics.TireLettering) then
		slot.Cosmetics.TireLettering = "none"
	end
	if type(slot.Cosmetics.SmokeColor) ~= "string" or not GameConfig.FindSmokeColorByCode(slot.Cosmetics.SmokeColor) then
		slot.Cosmetics.SmokeColor = "default"
	end
	if type(slot.Cosmetics.FlameColor) ~= "string" or not GameConfig.FindFlameColorByCode(slot.Cosmetics.FlameColor) then
		slot.Cosmetics.FlameColor = "default"
	end
	local susPart = GameConfig.GetUpgrade("Suspension", slot.Equipped.Suspension or "sus_0")
	local minRH = if susPart and susPart.StanceMin then susPart.StanceMin else -0.45
	local maxRH = if susPart and susPart.StanceMax then susPart.StanceMax else 0.35
	slot.Cosmetics.RideHeight = math.clamp(tonumber(slot.Cosmetics.RideHeight) or 0, minRH, maxRH)

	-- Clamp gear ratios & 2-Step Launch Control RPM
	for g = 1, 6 do
		local gKey = "G" .. tostring(g)
		local val = tonumber(slot.Tuning[gKey]) or GameConfig.DEFAULT_GEAR_RATIOS[gKey]
		slot.Tuning[gKey] = math.clamp(val, 0.45, 5.0)
	end
	slot.Tuning.FinalDrive = math.clamp(
		tonumber(slot.Tuning.FinalDrive) or GameConfig.DEFAULT_GEAR_RATIOS.FinalDrive,
		2.0,
		5.5
	)
	local rawTwoStep = math.floor(tonumber(slot.Tuning.TwoStepRPM) or 0)
	slot.Tuning.TwoStepRPM = if rawTwoStep >= 2500 then math.clamp(rawTwoStep, 2500, 10500) else 0

	slot.BestQuarterET = tonumber(slot.BestQuarterET) or 99.999
	slot.BestEighthET = tonumber(slot.BestEighthET) or 99.999
	slot.BestTrapMPH = tonumber(slot.BestTrapMPH) or 0

	return slot
end

---------------------------------------------------------------------
-- SCHEMA V1 -> V2 MIGRATION & RECONCILIATION
---------------------------------------------------------------------
function ProfileService.MigrateAndReconcile(saved: any): any
	local def = GameConfig.CreateDefaultProfile()
	if type(saved) ~= "table" then
		return def
	end

	local data = deepCopy(saved)
	local version = tonumber(data.SchemaVersion) or 1

	-- Lossless v1 -> v2 migration: lift flat OwnedUpgrades/Equipped/Cosmetics/Tuning into per-car GarageSlots
	if version < 2 or type(data.GarageSlots) ~= "table" then
		local v1OwnedCars = if type(data.OwnedCars) == "table" then data.OwnedCars else { civic_92 = true }
		local v1Selected = if type(data.SelectedCar) == "string" and GameConfig.FindCarById(data.SelectedCar)
			then data.SelectedCar
			else "civic_92"
		v1OwnedCars[v1Selected] = true
		v1OwnedCars.civic_92 = true

		local garageSlots: { [string]: any } = {}
		for carId, isOwned in pairs(v1OwnedCars) do
			if isOwned == true and GameConfig.FindCarById(carId) then
				local slot = GameConfig.CreateDefaultCarSlot(carId)
				-- Preserve all v1 paid parts & gear tuning on every car owned in v1 so nothing is lost
				if type(data.OwnedUpgrades) == "table" then
					for upgId, owned in pairs(data.OwnedUpgrades) do
						if owned == true then
							slot.OwnedUpgrades[upgId] = true
						end
					end
				end
				if type(data.Equipped) == "table" then
					for cat, eqId in pairs(data.Equipped) do
						slot.Equipped[cat] = eqId
					end
				end
				if type(data.Tuning) == "table" then
					for k, v in pairs(data.Tuning) do
						slot.Tuning[k] = v
					end
				end
				if type(data.Cosmetics) == "table" then
					if carId == v1Selected then
						slot.Cosmetics = deepCopy(data.Cosmetics)
					else
						if type(data.Cosmetics.RimColor) == "table" then
							slot.Cosmetics.RimColor = deepCopy(data.Cosmetics.RimColor)
						end
						if type(data.Cosmetics.Spoiler) == "string" then
							slot.Cosmetics.Spoiler = data.Cosmetics.Spoiler
						end
						if type(data.Cosmetics.RideHeight) == "number" then
							slot.Cosmetics.RideHeight = data.Cosmetics.RideHeight
						end
					end
				end
				if carId == v1Selected and type(data.Stats) == "table" then
					slot.BestQuarterET = tonumber(data.Stats.BestQuarterET) or 99.999
					slot.BestEighthET = tonumber(data.Stats.BestEighthET) or 99.999
					slot.BestTrapMPH = tonumber(data.Stats.BestTrapMPH) or 0
				end
				garageSlots[carId] = reconcileCarSlot(carId, slot)
			end
		end

		data.GarageSlots = garageSlots
		data.OwnedCars = {}
		for carId in pairs(garageSlots) do
			data.OwnedCars[carId] = true
		end
		data.SelectedCar = v1Selected
		data.SchemaVersion = GameConfig.PROFILE_SCHEMA_VERSION

		-- Clean up legacy flat fields
		data.Equipped = nil
		data.OwnedUpgrades = nil
		data.Cosmetics = nil
		data.Tuning = nil
	end

	-- Reconcile top-level Schema v2 fields
	data.SchemaVersion = GameConfig.PROFILE_SCHEMA_VERSION
	data.Cash = math.max(0, math.floor(tonumber(data.Cash) or def.Cash))
	fillMissing(data, def)

	-- Synchronize OwnedCars <-> GarageSlots and validate every slot
	local validSlots: { [string]: any } = {}
	if type(data.GarageSlots) == "table" then
		for carId, rawSlot in pairs(data.GarageSlots) do
			if GameConfig.FindCarById(carId) then
				validSlots[carId] = reconcileCarSlot(carId, rawSlot)
			end
		end
	end
	if type(data.OwnedCars) == "table" then
		for carId, owned in pairs(data.OwnedCars) do
			if owned == true and GameConfig.FindCarById(carId) and not validSlots[carId] then
				validSlots[carId] = GameConfig.CreateDefaultCarSlot(carId)
			end
		end
	end

	-- Guarantee at least one owned car
	if next(validSlots) == nil then
		validSlots.civic_92 = GameConfig.CreateDefaultCarSlot("civic_92", "ducktail")
	end

	data.GarageSlots = validSlots
	data.OwnedCars = {}
	for carId in pairs(validSlots) do
		data.OwnedCars[carId] = true
	end

	if type(data.SelectedCar) ~= "string" or not validSlots[data.SelectedCar] then
		if validSlots.civic_92 then
			data.SelectedCar = "civic_92"
		else
			local firstCarId = next(validSlots)
			data.SelectedCar = firstCarId or "civic_92"
		end
	end

	-- Always keep starter track unlocked
	data.Story.UnlockedTracks.alpine_highway = true

	-- Ensure Schema v3 Retention / Monetization / Season invariants
	if (tonumber(data.Retention.FirstJoinUnix) or 0) <= 0 then
		data.Retention.FirstJoinUnix = os.time()
	end
	data.Monetization.CrateKeys = math.max(0, math.floor(tonumber(data.Monetization.CrateKeys) or 0))
	data.Monetization.CratesOpened = math.max(0, math.floor(tonumber(data.Monetization.CratesOpened) or 0))
	data.Season.XP = math.max(0, math.floor(tonumber(data.Season.XP) or 0))
	if data.Season.SeasonId ~= GameConfig.RETENTION.SEASON.Id then
		data.Season.SeasonId = GameConfig.RETENTION.SEASON.Id
		data.Season.XP = 0
		data.Season.PremiumUnlocked = false
		data.Season.ClaimedFree = {}
		data.Season.ClaimedPremium = {}
	end

	return data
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
	local profile = GameConfig.CreateDefaultProfile()
	if profileStore then
		local ok, rawData = pcall(function()
			return profileStore:GetAsync("u_" .. tostring(player.UserId))
		end)
		if ok and rawData ~= nil then
			profile = ProfileService.MigrateAndReconcile(rawData)
		elseif not ok then
			warn("[ProfileService] GetAsync failed for " .. player.Name .. ": " .. tostring(rawData))
		end
	end

	if (tonumber(profile.Retention.FirstJoinUnix) or 0) <= 0 then
		profile.Retention.FirstJoinUnix = os.time()
	end

	-- Apply live Admin Account privileges (computed server-side from UserId/Group; never trusted from DataStore!)
	local isAdmin = GameConfig.ADMIN.IsAdmin(player)
	profile.IsAdmin = isAdmin
	if isAdmin then
		-- Unlock all tracks, gamepasses, Season Pass Premium & grant the Admin-Only 911!
		for _, trk in ipairs(GameConfig.TRACKS) do
			profile.Story.UnlockedTracks[trk.Id] = true
		end
		profile.Monetization.OwnedPasses.DoubleCash = true
		profile.Monetization.OwnedPasses.VIPClub = true
		profile.Monetization.OwnedPasses.CustomFlex = true
		profile.Season.PremiumUnlocked = true
	else
		-- Safety guard: strip any AdminExclusive car if a non-admin somehow holds it
		for carId in pairs(profile.GarageSlots) do
			local cDef = GameConfig.FindCarById(carId)
			if cDef and cDef.AdminExclusive then
				profile.GarageSlots[carId] = nil
				profile.OwnedCars[carId] = nil
			end
		end
		if not profile.GarageSlots[profile.SelectedCar] then
			if not profile.GarageSlots.civic_92 then
				profile.GarageSlots.civic_92 = GameConfig.CreateDefaultCarSlot("civic_92", "ducktail")
				profile.OwnedCars.civic_92 = true
			end
			profile.SelectedCar = next(profile.GarageSlots) or "civic_92"
		end
	end

	playerProfiles[player.UserId] = profile
	dirtyProfiles[player.UserId] = false

	if isAdmin then
		-- Grant Admin-Only 911 GT2 RS automatically on join (auto-select on first unlock!)
		local adminCarId = GameConfig.ADMIN.ADMIN_CAR_ID
		if adminCarId and not profile.GarageSlots[adminCarId] then
			ProfileService.GrantCar(player, adminCarId, true)
		end
	end

	ProfileService.UpdateLeaderstats(player, profile)
	return profile
end

function ProfileService.HasDataStore(): boolean
	return profileStore ~= nil
end

-- Grants a car with its factory DefaultCosmetics / BossCosmetics if not already owned.
-- Returns true if newly granted, false if already owned.
function ProfileService.GrantCar(player: Player, carId: string, autoSelect: boolean?): boolean
	local car = GameConfig.FindCarById(carId)
	if not car then
		return false
	end
	local profile = ProfileService.GetProfile(player)
	if profile.GarageSlots[carId] then
		return false
	end
	local newSlot = GameConfig.CreateDefaultCarSlot(carId)
	if type(car.BossCosmetics) == "table" then
		for ck, cv in pairs(car.BossCosmetics) do
			newSlot.Cosmetics[ck] = deepCopy(cv)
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
		slot = GameConfig.CreateDefaultCarSlot(carId)
		profile.GarageSlots[carId] = slot
		profile.OwnedCars[carId] = true
	end
	return profile, slot, carId
end

function ProfileService.GetSnapshot(player: Player): any
	return deepCopy(ProfileService.GetProfile(player))
end

function ProfileService.MarkDirty(player: Player)
	dirtyProfiles[player.UserId] = true
end

function ProfileService.SaveProfile(player: Player): boolean
	local userId = player.UserId
	local profile = playerProfiles[userId]
	if not profile or not profileStore then
		return false
	end
	if activeSaves[userId] then
		return false
	end

	activeSaves[userId] = true
	local snapshot = deepCopy(profile)
	snapshot.IsAdmin = nil -- Transient live flag; never persist admin flag into DataStore
	snapshot._LastSavedAt = os.time()

	local ok, err = pcall(function()
		profileStore:UpdateAsync("u_" .. tostring(userId), function(oldData: any)
			-- Preserve higher SaveRevision if ever needed while committing authoritative in-memory snapshot
			local prevRev = if type(oldData) == "table" then (tonumber(oldData._SaveRev) or 0) else 0
			snapshot._SaveRev = prevRev + 1
			return snapshot
		end)
	end)

	activeSaves[userId] = false
	if ok then
		dirtyProfiles[userId] = false
		return true
	else
		warn("[ProfileService] UpdateAsync failed for " .. player.Name .. ": " .. tostring(err))
		return false
	end
end

function ProfileService.ReleaseProfile(player: Player)
	ProfileService.SaveProfile(player)
	playerProfiles[player.UserId] = nil
	dirtyProfiles[player.UserId] = nil
	activeSaves[player.UserId] = nil
end

function ProfileService.SaveAll()
	for _, player in ipairs(Players:GetPlayers()) do
		ProfileService.SaveProfile(player)
	end
end

-- Periodic background autosave for dirty profiles (every 120s)
task.spawn(function()
	while true do
		task.wait(120)
		for _, player in ipairs(Players:GetPlayers()) do
			if dirtyProfiles[player.UserId] then
				ProfileService.SaveProfile(player)
			end
		end
	end
end)

return ProfileService
