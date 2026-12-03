--!strict
-- GhostService.luau
-- Community Ghost Replays backed by DataStore ("PDR_Ghosts_v1") with in-memory fallback.
-- Stores validated compact 10Hz telemetry (< 4KB each) per (TrackId, DistanceName)
-- for "Race Against Ghost" mode, fetched on-demand via GetGhostPayload.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local AntiCheatService = require(script.Parent:WaitForChild("AntiCheatService"))

local GhostService = {}

local DATASTORE_NAME = "PDR_Ghosts_v1"
local MAX_GHOSTS_PER_BOARD = 12
local MAX_SAMPLES = 140
local MAX_PAYLOAD_BYTES = 3800
local BOARD_CACHE_TTL = 45

local ghostStore: DataStore? = nil
do
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and ds then
		ghostStore = ds
	end
end

-- In-memory caches (also act as Studio / offline backing store!)
local boardCache: { [string]: { Entries: { any }, FetchedAt: number } } = {}
local payloadCache: { [string]: any } = {}
local lastSubmitClock: { [number]: number } = {}

local function round2(v: number): number
	return math.floor(v * 100 + 0.5) / 100
end

local function round3(v: number): number
	return math.floor(v * 1000 + 0.5) / 1000
end

local function makeBoardKey(trackId: string, distanceName: string): string
	local dClean = string.gsub(distanceName, "[^%w]", "")
	return string.format("board_%s_%s", trackId, dClean)
end

local function makePayloadKey(ghostId: string): string
	return "gp_" .. ghostId
end

local function sanitizeCompactSamples(rawSamples: any, targetDistFt: number, finishET: number): { { number } }
	local tuples: { { number } } = {}
	if type(rawSamples) ~= "table" then
		return tuples
	end
	local count = math.min(#rawSamples, MAX_SAMPLES)
	local lastT = -0.01
	local lastD = -5
	for i = 1, count do
		local s = rawSamples[i]
		if type(s) == "table" then
			local t = tonumber(s.t or s[1]) or 0
			local d = tonumber(s.pd or s.d or s[2]) or 0
			local m = tonumber(s.pm or s.m or s[3]) or 0
			local g = math.clamp(math.floor(tonumber(s.pg or s.g or s[4]) or 1), 1, 6)
			local n = if (s.pn == 1 or s.pn == true or s.n == 1 or s[5] == 1) then 1 else 0
			t = round2(math.clamp(t, 0, 60))
			d = round2(math.clamp(d, 0, targetDistFt + 200))
			m = math.floor(math.clamp(m, 0, 480) + 0.5)
			if t > lastT and d >= lastD - 2 then
				lastT = t
				lastD = d
				table.insert(tuples, { t, d, m, g, n })
			end
		end
	end
	-- Ensure final finish-line point is anchored cleanly
	if #tuples >= 1 and lastD < targetDistFt and finishET > lastT then
		table.insert(tuples, { round2(finishET), round2(targetDistFt), tuples[#tuples][3] or 120, tuples[#tuples][4] or 5, 0 })
	end
	return tuples
end

local function expandTuples(tuples: any): { any }
	local out: { any } = {}
	if type(tuples) ~= "table" then
		return out
	end
	for _, s in ipairs(tuples) do
		if type(s) == "table" then
			if s[1] ~= nil then
				table.insert(out, {
					t = tonumber(s[1]) or 0,
					d = tonumber(s[2]) or 0,
					m = tonumber(s[3]) or 0,
					g = tonumber(s[4]) or 1,
					n = tonumber(s[5]) or 0,
				})
			elseif s.t ~= nil then
				table.insert(out, s)
			end
		end
	end
	return out
end

local function buildCompactVisual(profile: any): any
	local slot = GameConfig.GetCarSlot(profile)
	local cos = slot.Cosmetics or {}
	return {
		CarId = profile.SelectedCar,
		Paint = cos.Paint or "factory",
		RimColor = cos.RimColor or "alloy",
		RimStyle = cos.RimStyle or "stock",
		Spoiler = cos.Spoiler or "none",
		Livery = cos.Livery or "none",
		Stance = cos.Stance or "stock",
		Underglow = cos.Underglow or "none",
		TireSmoke = cos.TireSmoke or "default",
		FlameColor = cos.FlameColor or "default",
		PlateText = cos.PlateText or "",
	}
end

local function fetchBoardEntries(trackId: string, distanceName: string): { any }
	local key = makeBoardKey(trackId, distanceName)
	local now = os.clock()
	local cached = boardCache[key]
	if cached and (now - cached.FetchedAt) < BOARD_CACHE_TTL then
		return cached.Entries
	end

	local entries: { any } = if cached then cached.Entries else {}
	if ghostStore then
		local ok, data = pcall(function()
			return (ghostStore :: DataStore):GetAsync(key)
		end)
		if ok and type(data) == "table" then
			entries = data
		end
	end
	boardCache[key] = { Entries = entries, FetchedAt = now }
	return entries
end

function GhostService.GetTopGhosts(trackId: any, distanceName: any): { any }
	local trk = GameConfig.GetTrackById(tostring(trackId or "alpine_highway"))
	local rawDist = tostring(distanceName or "1/4 Mile")
	local distName = if GameConfig.TRACK.DISTANCES[rawDist] then rawDist else GameConfig.GetTrackDefaultDistance(trk.Id)
	local entries = fetchBoardEntries(trk.Id, distName)
	return ProfileService.DeepCopy(entries)
end

function GhostService.GetGhostPayload(ghostId: any): any
	if type(ghostId) ~= "string" or #ghostId == 0 or #ghostId > 64 then
		return { Success = false, Message = "Invalid ghost ID." }
	end
	local cached = payloadCache[ghostId]
	if not cached and ghostStore then
		local ok, data = pcall(function()
			return (ghostStore :: DataStore):GetAsync(makePayloadKey(ghostId))
		end)
		if ok and type(data) == "table" then
			cached = data
			payloadCache[ghostId] = data
		end
	end
	if type(cached) ~= "table" then
		return { Success = false, Message = "Ghost telemetry not found." }
	end
	local copy = ProfileService.DeepCopy(cached)
	copy.Samples = expandTuples(copy.Samples)
	return {
		Success = true,
		Ghost = copy,
	}
end

function GhostService.SubmitGhostReplay(player: Player, payload: any): any
	if type(payload) ~= "table" then
		return { Success = false, Message = "Invalid ghost payload." }
	end
	local now = os.clock()
	if lastSubmitClock[player.UserId] and (now - lastSubmitClock[player.UserId]) < 4.0 then
		return { Success = false, Message = "Ghost submission cooldown." }
	end
	lastSubmitClock[player.UserId] = now

	local trk = GameConfig.GetTrackById(tostring(payload.TrackId or "alpine_highway"))
	local rawDist = tostring(payload.DistanceName or "1/4 Mile")
	local distName = if GameConfig.TRACK.DISTANCES[rawDist] then rawDist else GameConfig.GetTrackDefaultDistance(trk.Id)
	local distFt = GameConfig.TRACK.DISTANCES[distName] or 1320

	local playerET = tonumber(payload.PlayerET) or 99.999
	local trapMPH = math.clamp(tonumber(payload.TrapMPH) or 0, 0, 480)
	local reactionTime = math.clamp(tonumber(payload.ReactionTime) or 0.5, 0.001, 9.999)
	local sixtyFt = math.clamp(tonumber(payload.SixtyFt) or 0, 0, 20)
	if playerET <= 2.0 or playerET >= 45.0 or payload.FalseStart == true then
		return { Success = false, Message = "Only clean completed runs can be saved as ghosts." }
	end

	local profile = ProfileService.GetProfile(player)
	local slot = GameConfig.GetCarSlot(profile)
	local stats = CarPhysics.ComputeStats(profile)
	local effTrack = GameConfig.ResolveTrackWithWeather(trk, payload.WeatherOverride)

	-- Validate against AntiCheatService v2 so spoofed ghosts can NEVER pollute Community Ghosts!
	local ac = AntiCheatService.ValidateRun(player, stats, slot.Tuning, effTrack, distFt, {
		PlayerET = playerET,
		ReactionTime = reactionTime,
		SixtyFt = sixtyFt,
		TrapMPH = trapMPH,
		FalseStart = false,
	})
	if ac.Rejected then
		return { Success = false, Message = "Ghost run rejected by telemetry verification." }
	end

	local tuples = sanitizeCompactSamples(payload.Samples, distFt, playerET)
	if #tuples < 4 then
		return { Success = false, Message = "Insufficient ghost telemetry samples." }
	end

	local roundedET = round3(playerET)
	local roundedMPH = math.floor(trapMPH * 10 + 0.5) / 10
	local carDef = GameConfig.GetCarById(profile.SelectedCar)
	local displayName = if player.DisplayName ~= "" then player.DisplayName else player.Name
	local ghostId = string.format("%s_%s_%d", trk.Id, string.gsub(distName, "[^%w]", ""), player.UserId)

	local visual = buildCompactVisual(profile)
	local metaEntry = {
		Id = ghostId,
		UserId = player.UserId,
		DisplayName = displayName,
		CarId = profile.SelectedCar,
		CarName = carDef.Name,
		ClassLetter = stats.ClassLetter,
		Rating = stats.Rating,
		TrackId = trk.Id,
		DistanceName = distName,
		ET = roundedET,
		TrapMPH = roundedMPH,
		SavedAt = os.time(),
		Visual = visual,
	}

	local fullBlob = {
		Id = ghostId,
		UserId = player.UserId,
		DisplayName = displayName,
		CarId = profile.SelectedCar,
		CarName = carDef.Name,
		ClassLetter = stats.ClassLetter,
		Rating = stats.Rating,
		TrackId = trk.Id,
		DistanceName = distName,
		ET = roundedET,
		TrapMPH = roundedMPH,
		SavedAt = os.time(),
		Visual = visual,
		Samples = tuples,
	}

	-- Enforce < 4KB compact payload budget!
	local okEnc, encoded = pcall(function()
		return HttpService:JSONEncode(fullBlob)
	end)
	if okEnc and type(encoded) == "string" and #encoded > MAX_PAYLOAD_BYTES then
		-- Downsample every 2nd point to stay strictly under 4KB
		local slim: { { number } } = {}
		for i = 1, #tuples, 2 do
			table.insert(slim, tuples[i])
		end
		if slim[#slim] ~= tuples[#tuples] then
			table.insert(slim, tuples[#tuples])
		end
		fullBlob.Samples = slim
	end

	-- Merge into top-12 leaderboard for (TrackId, DistanceName) — keep player's fastest run
	local bKey = makeBoardKey(trk.Id, distName)
	local entries = fetchBoardEntries(trk.Id, distName)
	local existingIdx: number? = nil
	for i, e in ipairs(entries) do
		if e.UserId == player.UserId or e.Id == ghostId then
			existingIdx = i
			break
		end
	end
	if existingIdx then
		if roundedET >= (entries[existingIdx].ET or 99.999) then
			return { Success = true, Saved = false, Message = "Existing personal ghost is already faster." }
		end
		entries[existingIdx] = metaEntry
	else
		table.insert(entries, metaEntry)
	end

	table.sort(entries, function(a, b)
		return (a.ET or 99.999) < (b.ET or 99.999)
	end)
	local qualifies = false
	local rank = 0
	for i, e in ipairs(entries) do
		if i <= MAX_GHOSTS_PER_BOARD and e.Id == ghostId then
			qualifies = true
			rank = i
			break
		end
	end
	while #entries > MAX_GHOSTS_PER_BOARD do
		table.remove(entries)
	end

	if not qualifies then
		return { Success = true, Saved = false, Message = "Run did not make the Top 12 Ghost board." }
	end

	boardCache[bKey] = { Entries = entries, FetchedAt = os.clock() }
	payloadCache[ghostId] = fullBlob

	if ghostStore then
		task.spawn(function()
			pcall(function()
				(ghostStore :: DataStore):SetAsync(makePayloadKey(ghostId), fullBlob)
			end)
			pcall(function()
				(ghostStore :: DataStore):UpdateAsync(bKey, function(oldBoard: any)
					local list: { any } = if type(oldBoard) == "table" then oldBoard else {}
					local replaced = false
					for i, e in ipairs(list) do
						if e.UserId == player.UserId or e.Id == ghostId then
							if roundedET < (e.ET or 99.999) then
								list[i] = metaEntry
							end
							replaced = true
							break
						end
					end
					if not replaced then
						table.insert(list, metaEntry)
					end
					table.sort(list, function(a, b)
						return (a.ET or 99.999) < (b.ET or 99.999)
					end)
					while #list > MAX_GHOSTS_PER_BOARD do
						table.remove(list)
					end
					return list
				end)
			end)
		end)
	end

	return {
		Success = true,
		Saved = true,
		GhostId = ghostId,
		Rank = rank,
		Message = string.format("Community Ghost saved! (#%d on %s %s)", rank, trk.ShortName or trk.Name, distName),
	}
end

return GhostService
