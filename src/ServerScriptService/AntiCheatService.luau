--!strict
-- AntiCheatService.luau
-- Server-side Anti-Cheat v2:
--   • Dynamic CarPhysics multi-split simulation (30ft / 60ft / 100ft / FinishET / MaxTrapMPH)
--   • Wall-clock duration & reaction-time / perfect-shift / "too perfect" pattern checks
--   • 20Hz PvP telemetry speed, acceleration-curve, and teleport verification
--   • Persistent rolling 24-hour suspicion log in DataStore (survives server hops)
--   • Admin dry-run bypass (logs warnings for whitelisted Admins without rejecting runs)

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))

local AntiCheatService = {}

local DATASTORE_NAME = "PixelDragRacer_AntiCheat_v1"
local SUSPICION_THRESHOLD = 5 -- Auto-flag for review after this many events in 24h
local LOOKUP_WINDOW = 86400 -- 24 hours in seconds
local MAX_STORED_ENTRIES = 30
local MIN_REACTION_TIME = 0.001
local MAX_REACTION_TIME = 9.999
local MAX_PERFECT_SHIFTS = 14

local antiCheatStore: DataStore? = nil
do
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		antiCheatStore = store
	end
end

export type SuspicionEntry = {
	reason: string,
	timestamp: number,
	et: number,
	weight: number,
}

export type RunValidationResult = {
	Valid: boolean,
	Rejected: boolean,
	AdminDryRun: boolean,
	Reasons: { string },
	IdealSplits: CarPhysics.IdealSplits,
	SuspicionScore: number,
	IsFlagged: boolean,
}

type TelemetryTracker = {
	lastTime: number,
	lastDistFt: number,
	lastSpeedFtSec: number,
	violations: number,
}

-- Rolling 24h suspicion log per UserId
local suspicionLog: { [number]: { SuspicionEntry } } = {}
local loadedUsers: { [number]: boolean } = {}
local savePending: { [number]: boolean } = {}
local telemetryTrackers: { [string]: TelemetryTracker } = {}

---------------------------------------------------------------------
-- PERSISTENT 24-HOUR SUSPICION LOG
---------------------------------------------------------------------
local function pruneEntries(entries: { SuspicionEntry }?): { SuspicionEntry }
	local out: { SuspicionEntry } = {}
	if type(entries) ~= "table" then
		return out
	end
	local cutoff = os.time() - LOOKUP_WINDOW
	for _, entry in ipairs(entries) do
		if type(entry) == "table" and type(entry.timestamp) == "number" and entry.timestamp > cutoff then
			table.insert(out, {
				reason = tostring(entry.reason or "Unknown"),
				timestamp = math.floor(entry.timestamp),
				et = tonumber(entry.et) or 0,
				weight = math.max(1, math.floor(tonumber(entry.weight) or 1)),
			})
		end
	end
	while #out > MAX_STORED_ENTRIES do
		table.remove(out, 1)
	end
	return out
end

local function persistSuspicionAsync(userId: number)
	if not antiCheatStore or savePending[userId] then
		return
	end
	savePending[userId] = true
	task.defer(function()
		task.wait(0.25)
		local snapshot = pruneEntries(suspicionLog[userId])
		suspicionLog[userId] = snapshot
		local ok, err = pcall(function()
			(antiCheatStore :: DataStore):UpdateAsync("ac_" .. tostring(userId), function(oldData: any)
				local merged = pruneEntries(oldData)
				local seen: { [string]: boolean } = {}
				for _, e in ipairs(merged) do
					seen[tostring(e.timestamp) .. "|" .. e.reason] = true
				end
				for _, e in ipairs(snapshot) do
					local k = tostring(e.timestamp) .. "|" .. e.reason
					if not seen[k] then
						table.insert(merged, e)
						seen[k] = true
					end
				end
				return pruneEntries(merged)
			end)
		end)
		if not ok then
			warn("[AntiCheatService] Failed to persist suspicion log for " .. tostring(userId) .. ": " .. tostring(err))
		end
		savePending[userId] = nil
	end)
end

function AntiCheatService.OnPlayerAdded(player: Player)
	local uid = player.UserId
	if loadedUsers[uid] then
		return
	end
	loadedUsers[uid] = true
	if not antiCheatStore then
		return
	end
	task.spawn(function()
		local ok, raw = pcall(function()
			return (antiCheatStore :: DataStore):GetAsync("ac_" .. tostring(uid))
		end)
		if ok and type(raw) == "table" then
			local existing = pruneEntries(suspicionLog[uid])
			local loaded = pruneEntries(raw)
			for _, e in ipairs(existing) do
				table.insert(loaded, e)
			end
			suspicionLog[uid] = pruneEntries(loaded)
		end
	end)
end

function AntiCheatService.OnPlayerRemoving(player: Player)
	local uid = player.UserId
	loadedUsers[uid] = nil
	-- Clean up any telemetry trackers belonging to this player
	local suffix = "_" .. tostring(uid)
	for key in pairs(telemetryTrackers) do
		if string.sub(key, -#suffix) == suffix then
			telemetryTrackers[key] = nil
		end
	end
end

function AntiCheatService.ClearMatchTelemetry(matchId: string)
	local prefix = matchId .. "_"
	for key in pairs(telemetryTrackers) do
		if string.sub(key, 1, #prefix) == prefix then
			telemetryTrackers[key] = nil
		end
	end
end

function AntiCheatService.RecordSuspiciousActivity(player: Player, reason: string, et: number, weight: number?): number
	local uid = player.UserId
	local list = pruneEntries(suspicionLog[uid])
	table.insert(list, {
		reason = reason,
		timestamp = os.time(),
		et = math.floor((tonumber(et) or 0) * 1000 + 0.5) / 1000,
		weight = math.max(1, math.floor(weight or 1)),
	})
	suspicionLog[uid] = pruneEntries(list)
	persistSuspicionAsync(uid)

	local score = AntiCheatService.GetSuspicionScore(player)
	if score >= SUSPICION_THRESHOLD then
		warn(
			string.format(
				"[AntiCheat][FLAGGED] %s (%d) reached suspicion score %d (latest: %s)",
				player.Name,
				uid,
				score,
				reason
			)
		)
	end
	return score
end

function AntiCheatService.GetSuspicionCount(player: Player): number
	local list = pruneEntries(suspicionLog[player.UserId])
	suspicionLog[player.UserId] = list
	return #list
end

function AntiCheatService.GetSuspicionScore(player: Player): number
	local list = pruneEntries(suspicionLog[player.UserId])
	suspicionLog[player.UserId] = list
	local total = 0
	for _, entry in ipairs(list) do
		total += entry.weight
	end
	return math.clamp(total, 0, 20)
end

function AntiCheatService.GetRecentReasons(player: Player): { string }
	local reasons: { string } = {}
	for _, entry in ipairs(pruneEntries(suspicionLog[player.UserId])) do
		table.insert(reasons, string.format("%s (ET: %.3fs)", entry.reason, entry.et))
	end
	return reasons
end

function AntiCheatService.IsFlagged(player: Player): boolean
	return AntiCheatService.GetSuspicionScore(player) >= SUSPICION_THRESHOLD
end

---------------------------------------------------------------------
-- INDIVIDUAL CHECK HELPERS (Backwards-compatible + upgraded)
---------------------------------------------------------------------
function AntiCheatService.ValidateReactionTime(reactionTime: number): (boolean, string?)
	if type(reactionTime) ~= "number" or reactionTime ~= reactionTime then
		return false, "Non-numeric reaction time"
	end
	if reactionTime < MIN_REACTION_TIME then
		return false, "Reaction time below minimum"
	end
	if reactionTime > MAX_REACTION_TIME then
		return false, "Reaction time above maximum"
	end
	return true, nil
end

function AntiCheatService.ValidatePerfectShifts(perfectShifts: number): (boolean, string?)
	if type(perfectShifts) ~= "number" or perfectShifts ~= perfectShifts then
		return false, "Non-numeric perfect shifts"
	end
	if perfectShifts < 0 then
		return false, "Negative perfect shifts"
	end
	if perfectShifts > MAX_PERFECT_SHIFTS then
		return false, "Too many perfect shifts: " .. tostring(perfectShifts)
	end
	return true, nil
end

---------------------------------------------------------------------
-- DYNAMIC PHYSICS MULTI-SPLIT RUN VALIDATION (30ft / 60ft / 100ft / Finish)
---------------------------------------------------------------------
function AntiCheatService.ValidateRun(
	player: Player,
	stats: CarPhysics.CarStats,
	tuning: any?,
	trackMods: CarPhysics.TrackModifiers?,
	distFt: number,
	payload: {
		PlayerET: number,
		ReactionTime: number?,
		ThirtyFt: number?,
		SixtyFt: number?,
		HundredFt: number?,
		TrapMPH: number?,
		PerfectShifts: number?,
		FalseStart: boolean?,
		WallElapsedSec: number?,
		StagingDurationSec: number?,
	}
): RunValidationResult
	local ideal = CarPhysics.SimulateIdealSplits(stats, tuning, distFt, trackMods)
	local reasons: { string } = {}
	local severeViolation = false

	local playerET = tonumber(payload.PlayerET) or 99.999
	local reactionTime = tonumber(payload.ReactionTime) or 0.25
	local thirtyFt = tonumber(payload.ThirtyFt) or 0
	local sixtyFt = tonumber(payload.SixtyFt) or 0
	local hundredFt = tonumber(payload.HundredFt) or 0
	local trapMPH = tonumber(payload.TrapMPH) or 0
	local perfectShifts = math.floor(tonumber(payload.PerfectShifts) or 0)
	local falseStart = payload.FalseStart == true

	if not falseStart then
		-- 1. Finish ET vs dynamic CarPhysics floor (8% tolerance for frame jitter)
		local etFloor = ideal.FinishET * 0.92
		if playerET <= 0 or playerET ~= playerET then
			table.insert(reasons, "Invalid/non-positive ET")
			severeViolation = true
		elseif playerET < etFloor then
			table.insert(reasons, string.format("ET %.3fs below physics floor %.3fs", playerET, etFloor))
			severeViolation = true
		end

		-- 2. Intermediate split physics checks (30ft, 60ft, 100ft)
		if thirtyFt > 0 and distFt >= 30 then
			local floor30 = ideal.ET30 * 0.84
			if thirtyFt < floor30 then
				table.insert(reasons, string.format("30ft %.3fs below floor %.3fs", thirtyFt, floor30))
				severeViolation = true
			end
		end
		if sixtyFt > 0 and distFt >= 60 then
			local floor60 = ideal.ET60 * 0.85
			if sixtyFt < floor60 then
				table.insert(reasons, string.format("60ft %.3fs below floor %.3fs", sixtyFt, floor60))
				severeViolation = true
			end
		end
		if hundredFt > 0 and distFt >= 100 then
			local floor100 = ideal.ET100 * 0.86
			if hundredFt < floor100 then
				table.insert(reasons, string.format("100ft %.3fs below floor %.3fs", hundredFt, floor100))
				severeViolation = true
			end
		end

		-- 3. Trap speed vs dynamic CarPhysics max trap speed (+12% margin)
		local maxTrapAllowed = math.max(85, ideal.MaxTrapMPH * 1.12)
		if trapMPH > maxTrapAllowed then
			table.insert(reasons, string.format("Trap %.1f MPH exceeds physics cap %.1f MPH", trapMPH, maxTrapAllowed))
			severeViolation = true
		end

		-- 4. Wall-clock check (when server tracked race start/green time)
		local wallElapsed = tonumber(payload.WallElapsedSec)
		if wallElapsed and wallElapsed > 0.5 then
			local minWallET = wallElapsed * 0.80
			if playerET < minWallET and (wallElapsed - playerET) > 0.85 then
				table.insert(reasons, string.format("ET %.3fs contradicts server clock %.3fs", playerET, wallElapsed))
				severeViolation = true
			end
		end

		-- 5. Reaction time & staging validation
		local rtOk, rtErr = AntiCheatService.ValidateReactionTime(reactionTime)
		if not rtOk and rtErr then
			table.insert(reasons, rtErr)
			severeViolation = true
		end
		local stagingDur = tonumber(payload.StagingDurationSec)
		if stagingDur and stagingDur >= 0 and reactionTime > stagingDur + 12.0 then
			table.insert(reasons, "Reaction time inconsistent with staging duration")
		end

		-- 6. Perfect shifts & "too perfect" macro/bot pattern detection
		local shiftOk, shiftErr = AntiCheatService.ValidatePerfectShifts(perfectShifts)
		if not shiftOk and shiftErr then
			table.insert(reasons, shiftErr)
			severeViolation = true
		end
		if reactionTime <= 0.002 and perfectShifts >= 5 and playerET < ideal.FinishET * 0.96 then
			table.insert(reasons, "Suspicious robotic perfection (0.001-0.002s RT + max shifts + floor ET)")
			severeViolation = true
		end
	end

	local isAdmin = GameConfig.ADMIN.IsAdmin(player)
	if #reasons > 0 then
		local summary = table.concat(reasons, "; ")
		if isAdmin then
			warn(
				string.format(
					"[AntiCheat][AdminDryRun] %s triggered check (exempt): %s",
					player.Name,
					summary
				)
			)
			return {
				Valid = true,
				Rejected = false,
				AdminDryRun = true,
				Reasons = reasons,
				IdealSplits = ideal,
				SuspicionScore = AntiCheatService.GetSuspicionScore(player),
				IsFlagged = false,
			}
		end

		local weight = if severeViolation then 2 else 1
		local score = AntiCheatService.RecordSuspiciousActivity(player, summary, playerET, weight)
		return {
			Valid = false,
			Rejected = severeViolation,
			AdminDryRun = false,
			Reasons = reasons,
			IdealSplits = ideal,
			SuspicionScore = score,
			IsFlagged = score >= SUSPICION_THRESHOLD,
		}
	end

	local curScore = AntiCheatService.GetSuspicionScore(player)
	return {
		Valid = true,
		Rejected = false,
		AdminDryRun = false,
		Reasons = reasons,
		IdealSplits = ideal,
		SuspicionScore = curScore,
		IsFlagged = curScore >= SUSPICION_THRESHOLD,
	}
end

---------------------------------------------------------------------
-- 20Hz PvP TELEMETRY CURVE & WALL-CLOCK VERIFICATION
---------------------------------------------------------------------
function AntiCheatService.VerifyPvPTelemetrySample(
	player: Player,
	matchId: string,
	distFt: number,
	speedFtSec: number,
	ideal: CarPhysics.IdealSplits?,
	greenTime: number,
	serverNow: number
): (boolean, number, number)
	local safeMaxSpeed = if ideal then math.max(140, ideal.MaxSpeedFtSec * 1.18) else 750
	local safeMaxAccel = if ideal then math.max(60, ideal.MaxAccelFtSec2 * 1.75) else 220

	local key = matchId .. "_" .. tostring(player.UserId)
	local tracker = telemetryTrackers[key]
	if not tracker then
		tracker = {
			lastTime = serverNow,
			lastDistFt = distFt,
			lastSpeedFtSec = speedFtSec,
			violations = 0,
		}
		telemetryTrackers[key] = tracker
	end

	local suspicious = false
	local reason = ""

	if speedFtSec > safeMaxSpeed then
		suspicious = true
		reason = string.format("PvP telemetry speed %.1f ft/s > cap %.1f ft/s", speedFtSec, safeMaxSpeed)
	end

	local dt = serverNow - tracker.lastTime
	if not suspicious and dt >= 0.03 and dt <= 1.5 then
		local accel = (speedFtSec - tracker.lastSpeedFtSec) / dt
		if accel > safeMaxAccel then
			suspicious = true
			reason = string.format("PvP telemetry accel %.1f ft/s2 > cap %.1f ft/s2", accel, safeMaxAccel)
		end
		local maxStepDist = math.max(speedFtSec, tracker.lastSpeedFtSec, 80) * dt * 1.45 + 35
		if (distFt - tracker.lastDistFt) > maxStepDist then
			suspicious = true
			reason = string.format("PvP telemetry teleport jump (+%.1fft in %.2fs)", distFt - tracker.lastDistFt, dt)
		end
	end

	-- Cross-check total distance vs elapsed time since green light
	if not suspicious and greenTime > 0 and serverNow > greenTime + 0.5 then
		local elapsed = serverNow - greenTime + 0.45
		local maxDistByClock = safeMaxSpeed * elapsed
		if distFt > maxDistByClock + 80 then
			suspicious = true
			reason = string.format("PvP telemetry distance %.0fft ahead of clock cap %.0fft", distFt, maxDistByClock)
		end
	end

	tracker.lastTime = serverNow
	tracker.lastDistFt = math.clamp(distFt, -30, 10000)
	tracker.lastSpeedFtSec = math.clamp(speedFtSec, 0, safeMaxSpeed)

	if suspicious then
		tracker.violations += 1
		if tracker.violations == 3 then
			if GameConfig.ADMIN.IsAdmin(player) then
				warn("[AntiCheat][AdminDryRun] " .. player.Name .. " telemetry warning (exempt): " .. reason)
			else
				AntiCheatService.RecordSuspiciousActivity(player, reason, 0, 1)
			end
		end
		return false, math.min(distFt, tracker.lastDistFt), math.min(speedFtSec, safeMaxSpeed)
	end

	return true, distFt, speedFtSec
end

---------------------------------------------------------------------
-- PERIODIC PRUNING
---------------------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(300)
		for uid, entries in pairs(suspicionLog) do
			local pruned = pruneEntries(entries)
			if #pruned == 0 then
				suspicionLog[uid] = nil
			else
				suspicionLog[uid] = pruned
			end
		end
	end
end)

return AntiCheatService
