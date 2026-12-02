--!strict
-- PvPService.luau
-- Server-authoritative Real-Time Online PvP Engine:
--   • Quick Play matchmaking (expanding Car Rating & ELO windows, wager-tier matching)
--   • Roblox Friend List integration (In-Server, In-Other-Server Join, Online Roblox Invite, Offline)
--   • Direct & Friend Challenges with 30s expiration and atomic escrowed cash wagers
--   • Server-synced Burnout -> Christmas Tree -> Drag Race lifecycle (workspace:GetServerTimeNow())
--   • 20Hz validated telemetry relay between racers
--   • Anti-cheat ET validation, ELO calculation with anti-farm guard, and Solo/Studio Practice Rival fallback

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local RetentionService = require(script.Parent:WaitForChild("RetentionService"))
local MonetizationService = require(script.Parent:WaitForChild("MonetizationService"))
local LeaderboardService = require(script.Parent:WaitForChild("LeaderboardService"))

local PvPData = GameConfig.PVP
local CFG = PvPData.CONFIG

local PvPStateEvent = Remotes:WaitForChild("PvPStateEvent") :: RemoteEvent
local PvPTelemetry = Remotes:WaitForChild("PvPTelemetry") :: RemoteEvent
local PvPClientAction = Remotes:WaitForChild("PvPClientAction") :: RemoteEvent
local ProfileUpdated = Remotes:WaitForChild("ProfileUpdated") :: RemoteEvent

local PvPService = {}

---------------------------------------------------------------------
-- TYPES & RUNTIME STATE
---------------------------------------------------------------------
type QueueEntry = {
	UserId: number,
	Player: Player,
	JoinedAt: number,
	TrackId: string, -- "ANY" or specific trackId
	DistanceName: string, -- "ANY" or specific distance
	Wager: number,
	Rating: number,
	ClassLetter: string,
	ELO: number,
}

type ChallengeEntry = {
	Id: string,
	FromUserId: number,
	FromName: string,
	ToUserId: number,
	ToName: string,
	IsFriend: boolean,
	TrackId: string,
	DistanceName: string,
	Wager: number,
	CreatedAt: number,
	ExpiresAt: number,
}

type ParticipantSlot = {
	UserId: number,
	Player: Player?,
	DisplayName: string,
	IsBot: boolean,
	Visual: any,
	Rating: number,
	ClassLetter: string,
	TotalHP: number,
	ELO: number,
	RankName: string,
	Stats: CarPhysics.CarStats?,
	StageReady: boolean,
	Finished: boolean,
	FalseStart: boolean,
	Forfeited: boolean,
	PlayerET: number,
	ReactionTime: number,
	SixtyFt: number,
	TrapMPH: number,
	PerfectShifts: number,
}

type ActiveMatch = {
	Id: string,
	Mode: "QUICK_PLAY" | "FRIEND_CHALLENGE" | "DIRECT_CHALLENGE" | "PRACTICE_BOT",
	TrackId: string,
	DistanceName: string,
	TargetDistFt: number,
	Wager: number,
	CreatedAt: number,
	Phase: "BURNOUT" | "STAGING" | "RACING" | "RESOLVED",
	BurnoutEndTime: number,
	TreeStartTime: number,
	GreenTime: number,
	FirstFinishAt: number,
	Participants: { number },
	Slots: { [number]: ParticipantSlot },
	Escrow: { [number]: number },
	BotPlan: CarPhysics.AIRacePlan?,
}

type FriendCacheEntry = {
	FetchedAt: number,
	OtherServer: { any },
	OnlineRoblox: { any },
	Offline: { any },
}

local queue: { [number]: QueueEntry } = {}
local challenges: { [string]: ChallengeEntry } = {}
local activeMatches: { [string]: ActiveMatch } = {}
local playerMatchId: { [number]: string } = {}
local friendCache: { [number]: FriendCacheEntry } = {}
local serverFriendMatrix: { [number]: { [number]: boolean } } = {}
local pairEloTimestamps: { [string]: { number } } = {}
local lastTelemetryAt: { [number]: number } = {}

---------------------------------------------------------------------
-- HELPERS
---------------------------------------------------------------------
local function getDisplayName(player: Player): string
	return if player.DisplayName ~= "" then player.DisplayName else player.Name
end

local function ensurePvPProfile(profile: any)
	if type(profile.PvP) ~= "table" then
		profile.PvP = {
			ELO = CFG.DefaultELO,
			Wins = 0,
			Losses = 0,
			WinStreak = 0,
			BestELO = CFG.DefaultELO,
		}
	end
	profile.PvP.ELO = math.max(CFG.MinELO, math.floor(tonumber(profile.PvP.ELO) or CFG.DefaultELO))
	profile.PvP.Wins = math.max(0, math.floor(tonumber(profile.PvP.Wins) or 0))
	profile.PvP.Losses = math.max(0, math.floor(tonumber(profile.PvP.Losses) or 0))
	profile.PvP.WinStreak = math.max(0, math.floor(tonumber(profile.PvP.WinStreak) or 0))
	profile.PvP.BestELO = math.max(profile.PvP.ELO, math.floor(tonumber(profile.PvP.BestELO) or CFG.DefaultELO))
end

local function buildPlayerVisualSnapshot(player: Player): (any, CarPhysics.CarStats, any, any)
	local profile, slot, carId = ProfileService.GetActiveSlot(player)
	ensurePvPProfile(profile)
	local stats = CarPhysics.ComputeStats(profile, carId)
	local carDef = GameConfig.GetCarById(carId)
	local cos = slot.Cosmetics or {}

	local visual = {
		CarId = carId,
		CarName = carDef.Name,
		Paint = ProfileService.DeepCopy(cos.Paint or carDef.DefaultColor),
		RimColor = ProfileService.DeepCopy(cos.RimColor or { 205, 210, 218 }),
		Spoiler = cos.Spoiler or "none",
		RideHeight = tonumber(cos.RideHeight) or 0,
		Livery = cos.Livery or "none",
		UnderglowEnabled = cos.UnderglowEnabled == true,
		UnderglowColor = ProfileService.DeepCopy(cos.UnderglowColor or { 45, 225, 255 }),
		TireLettering = cos.TireLettering or "none",
		SmokeColor = cos.SmokeColor or "default",
		FlameColor = cos.FlameColor or "default",
		ExhaustFlameScale = stats.ExhaustFlameScale,
		TurboVisual = stats.TurboVisual,
		TireVisual = stats.TireVisual,
	}
	return visual, stats, profile, carDef
end

local function isInServerFriend(uidA: number, uidB: number): boolean
	return (serverFriendMatrix[uidA] and serverFriendMatrix[uidA][uidB] == true) or false
end

local function refreshServerFriendsFor(player: Player)
	local uid = player.UserId
	serverFriendMatrix[uid] = serverFriendMatrix[uid] or {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other.UserId ~= uid then
			local ok, isFr = pcall(function()
				return player:IsFriendsWith(other.UserId)
			end)
			local val = (ok and isFr == true)
			serverFriendMatrix[uid][other.UserId] = val
			serverFriendMatrix[other.UserId] = serverFriendMatrix[other.UserId] or {}
			serverFriendMatrix[other.UserId][uid] = val
		end
	end
end

local function getPlayerStatus(uid: number): "READY" | "IN_QUEUE" | "RACING"
	if playerMatchId[uid] then
		return "RACING"
	end
	if queue[uid] then
		return "IN_QUEUE"
	end
	return "READY"
end

local function resolveTrackAndDistance(trackA: string, distA: string, trackB: string?, distB: string?): (string, string)
	local chosenTrack = "pro_dragway"
	local validA = (trackA ~= "ANY" and GameConfig.FindTrackById(trackA) ~= nil)
	local validB = (trackB ~= nil and trackB ~= "ANY" and GameConfig.FindTrackById(trackB) ~= nil)

	if validA and validB then
		chosenTrack = if math.random(1, 2) == 1 then trackA else (trackB :: string)
	elseif validA then
		chosenTrack = trackA
	elseif validB then
		chosenTrack = trackB :: string
	else
		local pool = GameConfig.TRACKS
		chosenTrack = pool[math.random(1, #pool)].Id
	end

	local chosenDist = "1/4 Mile"
	local dValidA = (distA ~= "ANY" and GameConfig.TRACK.DISTANCES[distA] ~= nil)
	local dValidB = (distB ~= nil and distB ~= "ANY" and GameConfig.TRACK.DISTANCES[distB] ~= nil)

	if dValidA and dValidB then
		chosenDist = if math.random(1, 2) == 1 then distA else (distB :: string)
	elseif dValidA then
		chosenDist = distA
	elseif dValidB then
		chosenDist = distB :: string
	else
		chosenDist = GameConfig.GetTrackDefaultDistance(chosenTrack)
	end

	if not GameConfig.TrackSupportsDistance(chosenTrack, chosenDist) then
		-- If player specifically picked a distance and track was ANY, try finding a track that supports that distance
		if (not validA) and (not validB) and (dValidA or dValidB) then
			local matchingTracks = {}
			for _, trk in ipairs(GameConfig.TRACKS) do
				if GameConfig.TrackSupportsDistance(trk.Id, chosenDist) then
					table.insert(matchingTracks, trk.Id)
				end
			end
			if #matchingTracks > 0 then
				chosenTrack = matchingTracks[math.random(1, #matchingTracks)]
			else
				chosenDist = GameConfig.GetTrackDefaultDistance(chosenTrack)
			end
		else
			chosenDist = GameConfig.GetTrackDefaultDistance(chosenTrack)
		end
	end

	return chosenTrack, chosenDist
end

local function sendEvent(player: Player?, eventType: string, payload: any)
	if player and player.Parent == Players then
		PvPStateEvent:FireClient(player, eventType, payload)
	end
end

local function broadcastLobbyDirty()
	for _, p in ipairs(Players:GetPlayers()) do
		if not playerMatchId[p.UserId] then
			sendEvent(p, "LOBBY_DIRTY", { ServerTime = os.time() })
		end
	end
end

local function serializeChallenge(c: ChallengeEntry): any
	return {
		Id = c.Id,
		FromUserId = c.FromUserId,
		FromName = c.FromName,
		ToUserId = c.ToUserId,
		ToName = c.ToName,
		IsFriend = c.IsFriend,
		TrackId = c.TrackId,
		TrackName = GameConfig.GetTrackById(c.TrackId).Name,
		DistanceName = c.DistanceName,
		Wager = c.Wager,
		ExpiresIn = math.max(0, math.floor(c.ExpiresAt - os.clock() + 0.5)),
	}
end

local function cancelChallengesInvolving(uid: number, reason: string?)
	local toRemove = {}
	for cid, c in pairs(challenges) do
		if c.FromUserId == uid or c.ToUserId == uid then
			table.insert(toRemove, cid)
		end
	end
	for _, cid in ipairs(toRemove) do
		local c = challenges[cid]
		challenges[cid] = nil
		if c then
			local otherUid = if c.FromUserId == uid then c.ToUserId else c.FromUserId
			local otherP = Players:GetPlayerByUserId(otherUid)
			if otherP then
				sendEvent(otherP, "CHALLENGE_UPDATED", {
					ChallengeId = cid,
					Status = "CANCELLED",
					Message = reason or "Challenge cancelled.",
				})
			end
		end
	end
end

local function buildPairKey(uidA: number, uidB: number): string
	if uidA < uidB then
		return tostring(uidA) .. "_" .. tostring(uidB)
	end
	return tostring(uidB) .. "_" .. tostring(uidA)
end

local function canAwardPairElo(uidA: number, uidB: number): boolean
	local key = buildPairKey(uidA, uidB)
	local now = os.time()
	local list = pairEloTimestamps[key] or {}
	local recent = {}
	for _, ts in ipairs(list) do
		if (now - ts) < 3600 then
			table.insert(recent, ts)
		end
	end
	pairEloTimestamps[key] = recent
	return #recent < CFG.FriendMaxEloMatchesPerHour
end

local function recordPairElo(uidA: number, uidB: number)
	local key = buildPairKey(uidA, uidB)
	pairEloTimestamps[key] = pairEloTimestamps[key] or {}
	table.insert(pairEloTimestamps[key], os.time())
end

---------------------------------------------------------------------
-- MATCH CREATION & LIFECYCLE
---------------------------------------------------------------------
local function createHumanMatch(
	playerA: Player,
	playerB: Player,
	mode: "QUICK_PLAY" | "FRIEND_CHALLENGE" | "DIRECT_CHALLENGE",
	trackId: string,
	distanceName: string,
	wager: number
): (boolean, string?)
	if playerMatchId[playerA.UserId] or playerMatchId[playerB.UserId] then
		return false, "One of the racers is already in a match."
	end

	local visA, statsA, profA, carA = buildPlayerVisualSnapshot(playerA)
	local visB, statsB, profB, carB = buildPlayerVisualSnapshot(playerB)

	local safeWager = math.max(0, math.floor(wager))
	if safeWager > 0 and ((carA and carA.AdminExclusive) or (carB and carB.AdminExclusive)) then
		return false, "Admin Exclusive cars cannot be used in cash wager matches (switch car or race $0 Free)."
	end
	if safeWager > 0 then
		if (profA.Cash or 0) < safeWager then
			return false, getDisplayName(playerA) .. " does not have enough cash for that wager."
		end
		if (profB.Cash or 0) < safeWager then
			return false, getDisplayName(playerB) .. " does not have enough cash for that wager."
		end
		-- Atomically escrow both players' wagers
		profA.Cash -= safeWager
		profB.Cash -= safeWager
		ProfileService.MarkDirty(playerA)
		ProfileService.MarkDirty(playerB)
		ProfileService.UpdateLeaderstats(playerA, profA)
		ProfileService.UpdateLeaderstats(playerB, profB)
	end

	-- Remove both from queue and clear pending challenges
	queue[playerA.UserId] = nil
	queue[playerB.UserId] = nil
	cancelChallengesInvolving(playerA.UserId, getDisplayName(playerA) .. " entered a PvP race.")
	cancelChallengesInvolving(playerB.UserId, getDisplayName(playerB) .. " entered a PvP race.")

	local distFt = GameConfig.TRACK.DISTANCES[distanceName] or 1320
	local serverNow = workspace:GetServerTimeNow()
	local matchId = HttpService:GenerateGUID(false)

	local rankA = PvPData.GetRankForELO(profA.PvP.ELO)
	local rankB = PvPData.GetRankForELO(profB.PvP.ELO)

	local slotA: ParticipantSlot = {
		UserId = playerA.UserId,
		Player = playerA,
		DisplayName = getDisplayName(playerA),
		IsBot = false,
		Visual = visA,
		Rating = statsA.Rating,
		ClassLetter = statsA.ClassLetter,
		TotalHP = statsA.TotalHP,
		ELO = profA.PvP.ELO,
		RankName = rankA.Name,
		Stats = statsA,
		StageReady = false,
		Finished = false,
		FalseStart = false,
		Forfeited = false,
		PlayerET = 99.999,
		ReactionTime = 9.999,
		SixtyFt = 0,
		TrapMPH = 0,
		PerfectShifts = 0,
	}

	local slotB: ParticipantSlot = {
		UserId = playerB.UserId,
		Player = playerB,
		DisplayName = getDisplayName(playerB),
		IsBot = false,
		Visual = visB,
		Rating = statsB.Rating,
		ClassLetter = statsB.ClassLetter,
		TotalHP = statsB.TotalHP,
		ELO = profB.PvP.ELO,
		RankName = rankB.Name,
		Stats = statsB,
		StageReady = false,
		Finished = false,
		FalseStart = false,
		Forfeited = false,
		PlayerET = 99.999,
		ReactionTime = 9.999,
		SixtyFt = 0,
		TrapMPH = 0,
		PerfectShifts = 0,
	}

	local match: ActiveMatch = {
		Id = matchId,
		Mode = mode,
		TrackId = trackId,
		DistanceName = distanceName,
		TargetDistFt = distFt,
		Wager = safeWager,
		CreatedAt = serverNow,
		Phase = "BURNOUT",
		BurnoutEndTime = serverNow + CFG.BurnoutDurationSec,
		TreeStartTime = 0,
		GreenTime = 0,
		FirstFinishAt = 0,
		Participants = { playerA.UserId, playerB.UserId },
		Slots = {
			[playerA.UserId] = slotA,
			[playerB.UserId] = slotB,
		},
		Escrow = {
			[playerA.UserId] = safeWager,
			[playerB.UserId] = safeWager,
		},
		BotPlan = nil,
	}

	activeMatches[matchId] = match
	playerMatchId[playerA.UserId] = matchId
	playerMatchId[playerB.UserId] = matchId

	local function buildMatchPayloadFor(meSlot: ParticipantSlot, oppSlot: ParticipantSlot, myProf: any): any
		return {
			MatchId = matchId,
			Mode = mode,
			IsPracticeBot = false,
			TrackId = trackId,
			DistanceName = distanceName,
			TargetDistFt = distFt,
			Wager = safeWager,
			BurnoutEndTime = match.BurnoutEndTime,
			ServerTime = serverNow,
			Me = {
				UserId = meSlot.UserId,
				DisplayName = meSlot.DisplayName,
				Rating = meSlot.Rating,
				ClassLetter = meSlot.ClassLetter,
				ELO = meSlot.ELO,
				RankName = meSlot.RankName,
			},
			Opponent = {
				UserId = oppSlot.UserId,
				DisplayName = oppSlot.DisplayName,
				IsBot = false,
				Rating = oppSlot.Rating,
				ClassLetter = oppSlot.ClassLetter,
				TotalHP = oppSlot.TotalHP,
				ELO = oppSlot.ELO,
				RankName = oppSlot.RankName,
				Visual = oppSlot.Visual,
			},
			Profile = ProfileService.DeepCopy(myProf),
		}
	end

	sendEvent(playerA, "MATCH_FOUND", buildMatchPayloadFor(slotA, slotB, profA))
	sendEvent(playerB, "MATCH_FOUND", buildMatchPayloadFor(slotB, slotA, profB))
	broadcastLobbyDirty()
	return true, nil
end

local function createPracticeBotMatch(player: Player, trackId: string, distanceName: string): (boolean, string?)
	if playerMatchId[player.UserId] then
		return false, "Already in an active match."
	end

	local visA, statsA, profA = buildPlayerVisualSnapshot(player)
	local matchedOpp = CarPhysics.GenerateQuickRaceOpponent(statsA)
	local resolvedTrack, resolvedDist = resolveTrackAndDistance(trackId, distanceName, "ANY", "ANY")
	local trackObj = GameConfig.GetTrackById(resolvedTrack)
	local distFt = GameConfig.TRACK.DISTANCES[resolvedDist] or 1320
	local botPlan = CarPhysics.CreateAIRacePlan(matchedOpp, resolvedDist, trackObj)

	queue[player.UserId] = nil
	cancelChallengesInvolving(player.UserId, getDisplayName(player) .. " entered a practice match.")

	local serverNow = workspace:GetServerTimeNow()
	local matchId = HttpService:GenerateGUID(false)
	local rankA = PvPData.GetRankForELO(profA.PvP.ELO)
	local botElo = math.max(CFG.MinELO, profA.PvP.ELO + math.random(-35, 35))
	local botRank = PvPData.GetRankForELO(botElo)

	local botCar = GameConfig.GetCarById(matchedOpp.CarId)
	local botVisual = {
		CarId = matchedOpp.CarId,
		CarName = botCar.Name,
		Paint = matchedOpp.Paint or botCar.DefaultColor,
		RimColor = matchedOpp.RimColor or { 205, 210, 218 },
		Spoiler = matchedOpp.Spoiler or "none",
		RideHeight = -0.18,
		Livery = matchedOpp.Livery or "none",
		UnderglowEnabled = matchedOpp.UnderglowEnabled == true,
		UnderglowColor = matchedOpp.UnderglowColor or { 45, 225, 255 },
		TireLettering = matchedOpp.TireLettering or "none",
		SmokeColor = "default",
		FlameColor = "default",
		ExhaustFlameScale = 1.25,
		TurboVisual = matchedOpp.TurboVisual or "Intercooler",
		TireVisual = matchedOpp.TireVisual or "Slick",
	}

	local slotA: ParticipantSlot = {
		UserId = player.UserId,
		Player = player,
		DisplayName = getDisplayName(player),
		IsBot = false,
		Visual = visA,
		Rating = statsA.Rating,
		ClassLetter = statsA.ClassLetter,
		TotalHP = statsA.TotalHP,
		ELO = profA.PvP.ELO,
		RankName = rankA.Name,
		Stats = statsA,
		StageReady = false,
		Finished = false,
		FalseStart = false,
		Forfeited = false,
		PlayerET = 99.999,
		ReactionTime = 9.999,
		SixtyFt = 0,
		TrapMPH = 0,
		PerfectShifts = 0,
	}

	local botUid = -1
	local slotB: ParticipantSlot = {
		UserId = botUid,
		Player = nil,
		DisplayName = tostring(matchedOpp.Name) .. " [RIVAL]",
		IsBot = true,
		Visual = botVisual,
		Rating = matchedOpp.Rating or statsA.Rating,
		ClassLetter = statsA.ClassLetter,
		TotalHP = math.floor(statsA.TotalHP * 0.98),
		ELO = botElo,
		RankName = botRank.Name,
		Stats = nil,
		StageReady = true,
		Finished = false,
		FalseStart = false,
		Forfeited = false,
		PlayerET = botPlan.FinishET,
		ReactionTime = botPlan.ReactionTime,
		SixtyFt = 0,
		TrapMPH = 0,
		PerfectShifts = 0,
	}

	local match: ActiveMatch = {
		Id = matchId,
		Mode = "PRACTICE_BOT",
		TrackId = resolvedTrack,
		DistanceName = resolvedDist,
		TargetDistFt = distFt,
		Wager = 0,
		CreatedAt = serverNow,
		Phase = "BURNOUT",
		BurnoutEndTime = serverNow + CFG.BurnoutDurationSec,
		TreeStartTime = 0,
		GreenTime = 0,
		FirstFinishAt = 0,
		Participants = { player.UserId, botUid },
		Slots = {
			[player.UserId] = slotA,
			[botUid] = slotB,
		},
		Escrow = {},
		BotPlan = botPlan,
	}

	activeMatches[matchId] = match
	playerMatchId[player.UserId] = matchId

	sendEvent(player, "MATCH_FOUND", {
		MatchId = matchId,
		Mode = "PRACTICE_BOT",
		IsPracticeBot = true,
		TrackId = resolvedTrack,
		DistanceName = resolvedDist,
		TargetDistFt = distFt,
		Wager = 0,
		BurnoutEndTime = match.BurnoutEndTime,
		ServerTime = serverNow,
		BotPlan = botPlan,
		Me = {
			UserId = slotA.UserId,
			DisplayName = slotA.DisplayName,
			Rating = slotA.Rating,
			ClassLetter = slotA.ClassLetter,
			ELO = slotA.ELO,
			RankName = slotA.RankName,
		},
		Opponent = {
			UserId = botUid,
			DisplayName = slotB.DisplayName,
			IsBot = true,
			Rating = slotB.Rating,
			ClassLetter = slotB.ClassLetter,
			TotalHP = slotB.TotalHP,
			ELO = slotB.ELO,
			RankName = slotB.RankName,
			Visual = botVisual,
		},
		Profile = ProfileService.DeepCopy(profA),
	})

	broadcastLobbyDirty()
	return true, nil
end

local function refundMatchEscrow(match: ActiveMatch)
	for uid, amt in pairs(match.Escrow) do
		if amt > 0 then
			match.Escrow[uid] = 0
			local p = Players:GetPlayerByUserId(uid)
			if p then
				local prof = ProfileService.GetProfile(p)
				prof.Cash += amt
				ProfileService.MarkDirty(p)
				ProfileService.UpdateLeaderstats(p, prof)
				ProfileUpdated:FireClient(p, {
					Profile = ProfileService.DeepCopy(prof),
					Toast = string.format("Wager refunded: +$%d", amt),
				})
			end
		end
	end
end

local function advanceMatchToStaging(match: ActiveMatch)
	if match.Phase ~= "BURNOUT" then
		return
	end
	local serverNow = workspace:GetServerTimeNow()
	match.Phase = "STAGING"
	match.TreeStartTime = serverNow + CFG.TreeLeadInSec
	match.GreenTime = match.TreeStartTime + CFG.TreeGreenOffsetSec

	for _, uid in ipairs(match.Participants) do
		local slot = match.Slots[uid]
		if slot and not slot.IsBot then
			sendEvent(slot.Player, "STAGING_START", {
				MatchId = match.Id,
				TreeStartTime = match.TreeStartTime,
				GreenTime = match.GreenTime,
				ServerTime = serverNow,
			})
		end
	end
end

local function resolveMatch(match: ActiveMatch)
	if match.Phase == "RESOLVED" then
		return
	end
	match.Phase = "RESOLVED"
	activeMatches[match.Id] = nil

	local uidA = match.Participants[1]
	local uidB = match.Participants[2]
	playerMatchId[uidA] = nil
	if uidB > 0 then
		playerMatchId[uidB] = nil
	end

	local slotA = match.Slots[uidA]
	local slotB = match.Slots[uidB]
	if not slotA or not slotB then
		refundMatchEscrow(match)
		return
	end

	-- Determine authoritative winner (0 = Draw, uidA = A wins, uidB = B wins)
	local winnerUid = 0
	local winReason = "FASTER ET"

	local aClean = (not slotA.FalseStart) and (not slotA.Forfeited) and (slotA.Finished or slotA.IsBot)
	local bClean = (not slotB.FalseStart) and (not slotB.Forfeited) and (slotB.Finished or slotB.IsBot)

	if slotA.Forfeited and not slotB.Forfeited then
		winnerUid = uidB
		winReason = "OPPONENT FORFEIT"
	elseif slotB.Forfeited and not slotA.Forfeited then
		winnerUid = uidA
		winReason = "OPPONENT FORFEIT"
	elseif slotA.FalseStart and slotB.FalseStart then
		winnerUid = 0
		winReason = "DOUBLE RED LIGHT (DRAW)"
	elseif slotA.FalseStart and not slotB.FalseStart then
		winnerUid = uidB
		winReason = "OPPONENT RED LIGHT"
	elseif slotB.FalseStart and not slotA.FalseStart then
		winnerUid = uidA
		winReason = "OPPONENT RED LIGHT"
	elseif aClean and not bClean then
		winnerUid = uidA
		winReason = "OPPONENT DNF"
	elseif bClean and not aClean then
		winnerUid = uidB
		winReason = "OPPONENT DNF"
	elseif aClean and bClean then
		if math.abs(slotA.PlayerET - slotB.PlayerET) <= 0.001 then
			winnerUid = 0
			winReason = "PHOTO FINISH DRAW!"
		elseif slotA.PlayerET < slotB.PlayerET then
			winnerUid = uidA
			winReason = string.format("WON BY %.3fs", slotB.PlayerET - slotA.PlayerET)
		else
			winnerUid = uidB
			winReason = string.format("WON BY %.3fs", slotA.PlayerET - slotB.PlayerET)
		end
	else
		winnerUid = 0
		winReason = "NO CONTEST (DRAW)"
	end

	local isHumanPvP = (match.Mode ~= "PRACTICE_BOT")
	local carDefA = GameConfig.FindCarById(slotA.Visual and slotA.Visual.CarId or "")
	local carDefB = GameConfig.FindCarById(slotB.Visual and slotB.Visual.CarId or "")
	local usesAdminCar = (carDefA and carDefA.AdminExclusive == true) or (carDefB and carDefB.AdminExclusive == true)
	local eloCounted = isHumanPvP and (not usesAdminCar) and canAwardPairElo(uidA, uidB)
	local eloDeltaByUid: { [number]: number } = { [uidA] = 0, [uidB] = 0 }

	if eloCounted then
		recordPairElo(uidA, uidB)
		if winnerUid == 0 then
			local dA, dB = PvPData.ComputeEloDelta(slotA.ELO, slotB.ELO, true)
			eloDeltaByUid[uidA] = dA
			eloDeltaByUid[uidB] = dB
		elseif winnerUid == uidA then
			local dW, dL = PvPData.ComputeEloDelta(slotA.ELO, slotB.ELO, false)
			eloDeltaByUid[uidA] = dW
			eloDeltaByUid[uidB] = dL
		else
			local dW, dL = PvPData.ComputeEloDelta(slotB.ELO, slotA.ELO, false)
			eloDeltaByUid[uidB] = dW
			eloDeltaByUid[uidA] = dL
		end
	end

	local avgRating = math.floor((slotA.Rating + slotB.Rating) * 0.5)
	local distScale = GameConfig.TRACK.DISTANCE_REWARD_SCALE[match.DistanceName] or 1.0
	local rawPurse = math.max(1500, math.floor((avgRating ^ 1.38) * 2.35 / 50 + 0.5) * 50)
	if not isHumanPvP then
		rawPurse = math.floor(rawPurse * 0.85)
	end
	local basePurse = math.floor(rawPurse * distScale)
	local totalEscrowPot = (match.Escrow[uidA] or 0) + (match.Escrow[uidB] or 0)

	-- Pay out / update each real participant
	local function settleParticipant(me: ParticipantSlot, opp: ParticipantSlot)
		if me.IsBot then
			return
		end
		local p = Players:GetPlayerByUserId(me.UserId)
		if not p then
			return
		end

		local prof, carSlot = ProfileService.GetActiveSlot(p)
		ensurePvPProfile(prof)

		local isDraw = (winnerUid == 0)
		local won = (winnerUid == me.UserId)
		local shiftBonus = if me.Forfeited then 0 else (me.PerfectShifts * 120)
		local purseReward = if me.Forfeited
			then 0
			elseif won then (basePurse + shiftBonus)
			elseif isDraw then (math.floor(basePurse * 0.5) + math.floor(shiftBonus * 0.5))
			else (math.floor(basePurse * 0.30) + math.floor(shiftBonus * 0.5))

		-- Retention / Pass multipliers apply to base purse (skip on forfeit so rage-quitting earns nothing!)
		local retProg = if me.Forfeited
			then { SeasonXPGained = 0, WinStreak = 0, OnboardingJustClaimed = false }
			else RetentionService.RecordRaceProgress(
				p,
				won,
				me.FalseStart,
				if isHumanPvP then "PVP" else "QUICK_RACE",
				me.PerfectShifts,
				me.ReactionTime,
				me.TrapMPH
			)

		local winStreakBonus = if won then RetentionService.GetWinStreakBonus(prof) else 0
		local friendBonus = RetentionService.GetFriendBonus(p)
		local vipBonus = if MonetizationService.HasPass(prof, "VIPClub") then 0.25 else 0
		local doubleCashMult = if MonetizationService.HasPass(prof, "DoubleCash") then 2.0 else 1.0
		local timedBoostMult = if MonetizationService.IsCashBoostActive(prof) then 2.0 else 1.0
		local additiveMult = 1.0 + winStreakBonus + friendBonus + vipBonus
		local finalPurse = math.floor(purseReward * additiveMult * doubleCashMult * timedBoostMult + 0.5)

		local wagerPayout = 0
		local wagerNet = 0
		local myStake = match.Escrow[me.UserId] or 0
		if totalEscrowPot > 0 then
			if isDraw then
				wagerPayout = myStake
				wagerNet = 0
			elseif won then
				wagerPayout = totalEscrowPot
				wagerNet = totalEscrowPot - myStake
			else
				wagerPayout = 0
				wagerNet = -myStake
			end
		end

		local totalCashAdded = finalPurse + wagerPayout
		prof.Cash += totalCashAdded

		-- Career stats
		if won then
			prof.Stats.Wins = (prof.Stats.Wins or 0) + 1
		elseif not isDraw then
			prof.Stats.Losses = (prof.Stats.Losses or 0) + 1
		end

		-- PvP ELO & record (human PvP only)
		local eloDelta = eloDeltaByUid[me.UserId] or 0
		if isHumanPvP then
			if won then
				prof.PvP.Wins += 1
				prof.PvP.WinStreak += 1
			elseif not isDraw then
				prof.PvP.Losses += 1
				prof.PvP.WinStreak = 0
			end
			prof.PvP.ELO = math.max(CFG.MinELO, prof.PvP.ELO + eloDelta)
			if prof.PvP.ELO > prof.PvP.BestELO then
				prof.PvP.BestELO = prof.PvP.ELO
			end
		end

		-- Personal Best tracking (clean non-forfeit finishes only)
		local newRecord = false
		if not me.FalseStart and not me.Forfeited and me.Finished and me.PlayerET < 90 then
			local roundedET = math.floor(me.PlayerET * 1000 + 0.5) / 1000
			local roundedMPH = math.floor(me.TrapMPH * 10 + 0.5) / 10
			if match.DistanceName == "1/4 Mile" then
				if roundedET < (prof.Stats.BestQuarterET or 99.999) then
					prof.Stats.BestQuarterET = roundedET
					newRecord = true
				end
				if roundedET < (carSlot.BestQuarterET or 99.999) then
					carSlot.BestQuarterET = roundedET
				end
			elseif match.DistanceName == "1/8 Mile" then
				if roundedET < (prof.Stats.BestEighthET or 99.999) then
					prof.Stats.BestEighthET = roundedET
					newRecord = true
				end
				if roundedET < (carSlot.BestEighthET or 99.999) then
					carSlot.BestEighthET = roundedET
				end
			elseif match.DistanceName == "1/2 Mile" then
				if roundedET < (prof.Stats.BestHalfET or 99.999) then
					prof.Stats.BestHalfET = roundedET
					newRecord = true
				end
				if roundedET < (carSlot.BestHalfET or 99.999) then
					carSlot.BestHalfET = roundedET
				end
			elseif match.DistanceName == "1 Mile" then
				if roundedET < (prof.Stats.BestMileET or 99.999) then
					prof.Stats.BestMileET = roundedET
					newRecord = true
				end
				if roundedET < (carSlot.BestMileET or 99.999) then
					carSlot.BestMileET = roundedET
				end
			end
			if roundedMPH > (prof.Stats.BestTrapMPH or 0) then
				prof.Stats.BestTrapMPH = roundedMPH
			end
			if roundedMPH > (carSlot.BestTrapMPH or 0) then
				carSlot.BestTrapMPH = roundedMPH
			end
		end

		LeaderboardService.SubmitRun(
			p,
			prof.Stats.BestQuarterET or 99.999,
			prof.Stats.BestTrapMPH or 0,
			prof.Stats.Wins or 0,
			newRecord and (match.DistanceName == "1/4 Mile")
		)
		if isHumanPvP then
			LeaderboardService.SubmitPvpElo(p, prof.PvP.ELO)
			if won and match.Wager >= 5000 then
				LeaderboardService.BroadcastFlex(
					"HIGH-STAKES PVP WIN!",
					string.format("%s beat %s for a $%d pot!", me.DisplayName, opp.DisplayName, totalEscrowPot),
					{ 82, 182, 255 }
				)
			elseif won and prof.PvP.WinStreak >= 3 then
				LeaderboardService.BroadcastFlex(
					"PVP WIN STREAK!",
					string.format("%s is on a %d-win Online PvP streak (%d ELO)!", me.DisplayName, prof.PvP.WinStreak, prof.PvP.ELO),
					{ 255, 162, 58 }
				)
			end
		end

		ProfileService.MarkDirty(p)
		ProfileService.UpdateLeaderstats(p, prof)
		ProfileService.SaveProfile(p)

		local newRank = PvPData.GetRankForELO(prof.PvP.ELO)
		sendEvent(p, "MATCH_RESULT", {
			MatchId = match.Id,
			Mode = match.Mode,
			IsPracticeBot = not isHumanPvP,
			Won = won,
			IsDraw = isDraw,
			WinReason = winReason,
			FalseStart = me.FalseStart,
			TrackId = match.TrackId,
			TrackName = GameConfig.GetTrackById(match.TrackId).Name,
			DistanceName = match.DistanceName,
			OpponentUserId = opp.UserId,
			OpponentName = opp.DisplayName,
			OpponentIsBot = opp.IsBot,
			PlayerET = me.PlayerET,
			OpponentET = opp.PlayerET,
			ReactionTime = me.ReactionTime,
			SixtyFt = me.SixtyFt,
			TrapMPH = me.TrapMPH,
			PerfectShifts = me.PerfectShifts,
			ShiftBonus = shiftBonus,
			PurseReward = finalPurse,
			Wager = match.Wager,
			WagerPayout = wagerPayout,
			WagerNet = wagerNet,
			TotalReward = totalCashAdded,
			NewRecord = newRecord,
			EloDelta = eloDelta,
			NewELO = prof.PvP.ELO,
			NewRankName = newRank.Name,
			EloCapped = isHumanPvP and (not eloCounted),
			BonusBreakdown = {
				WinStreak = retProg.WinStreak,
				WinStreakPct = math.floor(winStreakBonus * 100 + 0.5),
				FriendPct = math.floor(friendBonus * 100 + 0.5),
				VipPct = math.floor(vipBonus * 100 + 0.5),
				DoubleCash = doubleCashMult > 1.0,
				TimedBoost = timedBoostMult > 1.0,
				SeasonXP = retProg.SeasonXPGained,
				OnboardingBonus = retProg.OnboardingJustClaimed,
			},
			Profile = ProfileService.DeepCopy(prof),
			RetentionState = RetentionService.GetState(p),
			MonetizationState = MonetizationService.GetState(p),
		})
	end

	settleParticipant(slotA, slotB)
	settleParticipant(slotB, slotA)
	match.Escrow = {}
	broadcastLobbyDirty()
end

---------------------------------------------------------------------
-- QUICK PLAY MATCHMAKING ENGINE
---------------------------------------------------------------------
local function tryMatchQuickPlay()
	local entries: { QueueEntry } = {}
	local now = os.clock()

	-- Prune disconnected / broke / busy entries
	for uid, entry in pairs(queue) do
		if entry.Player.Parent ~= Players or playerMatchId[uid] then
			queue[uid] = nil
		else
			local prof = ProfileService.GetProfile(entry.Player)
			if entry.Wager > 0 and (prof.Cash or 0) < entry.Wager then
				queue[uid] = nil
				sendEvent(entry.Player, "QUEUE_UPDATE", {
					InQueue = false,
					Message = "Removed from queue: insufficient cash for wager.",
				})
			else
				table.insert(entries, entry)
			end
		end
	end

	if #entries < 2 then
		return
	end

	table.sort(entries, function(a, b)
		return a.JoinedAt < b.JoinedAt
	end)

	local matched: { [number]: boolean } = {}
	for i = 1, #entries do
		local a = entries[i]
		if not matched[a.UserId] then
			local bestIdx: number? = nil
			local bestScore = math.huge

			for j = i + 1, #entries do
				local b = entries[j]
				if not matched[b.UserId] and a.Wager == b.Wager then
					local waitSec = math.max(now - a.JoinedAt, now - b.JoinedAt)
					local ratingWindow = if waitSec >= 16 then 99999 else (CFG.InitialRatingWindow + waitSec * CFG.RatingExpandPerSec)
					local eloWindow = if waitSec >= 16 then 99999 else (CFG.InitialEloWindow + waitSec * CFG.EloExpandPerSec)
					local rDiff = math.abs(a.Rating - b.Rating)
					local eDiff = math.abs(a.ELO - b.ELO)

					if rDiff <= ratingWindow and eDiff <= eloWindow then
						local score = rDiff + eDiff * 0.45
						if score < bestScore then
							bestScore = score
							bestIdx = j
						end
					end
				end
			end

			if bestIdx then
				local b = entries[bestIdx]
				matched[a.UserId] = true
				matched[b.UserId] = true
				local trkId, distName = resolveTrackAndDistance(a.TrackId, a.DistanceName, b.TrackId, b.DistanceName)
				createHumanMatch(a.Player, b.Player, "QUICK_PLAY", trkId, distName, a.Wager)
			end
		end
	end
end

---------------------------------------------------------------------
-- ROBLOX FRIEND LIST FETCHER (CACHED PER PLAYER)
---------------------------------------------------------------------
local function getCachedExternalFriends(player: Player, inServerUids: { [number]: boolean }): ({ any }, { any }, { any })
	local uid = player.UserId
	local now = os.clock()
	local cached = friendCache[uid]
	if cached and (now - cached.FetchedAt) < 20 then
		-- Filter out anyone who joined this server since cache time
		local otherSrv, onlineRbx, offline = {}, {}, {}
		for _, f in ipairs(cached.OtherServer) do
			if not inServerUids[f.UserId] then
				table.insert(otherSrv, f)
			end
		end
		for _, f in ipairs(cached.OnlineRoblox) do
			if not inServerUids[f.UserId] then
				table.insert(onlineRbx, f)
			end
		end
		for _, f in ipairs(cached.Offline) do
			if not inServerUids[f.UserId] then
				table.insert(offline, f)
			end
		end
		return otherSrv, onlineRbx, offline
	end

	local otherServer: { any } = {}
	local onlineRoblox: { any } = {}
	local offline: { any } = {}
	local seenOnline: { [number]: boolean } = {}

	local okOnline, onlineList = pcall(function()
		return player:GetFriendsOnline(60)
	end)
	if okOnline and type(onlineList) == "table" then
		for _, info in ipairs(onlineList) do
			local fUid = tonumber(info.VisitorId) or 0
			if fUid > 0 and fUid ~= uid then
				seenOnline[fUid] = true
				local fName = tostring(info.UserName or ("Racer #" .. tostring(fUid)))
				local placeId = tonumber(info.PlaceId) or 0
				local gameId = tostring(info.GameId or "")
				local lastLoc = tostring(info.LastLocation or "Online on Roblox")
				local inThisGame = (placeId > 0 and placeId == game.PlaceId and gameId ~= "")

				if inThisGame then
					table.insert(otherServer, {
						UserId = fUid,
						DisplayName = fName,
						UserName = fName,
						PlaceId = placeId,
						GameId = gameId,
						LastLocation = lastLoc,
						Category = "OTHER_SERVER",
					})
				else
					table.insert(onlineRoblox, {
						UserId = fUid,
						DisplayName = fName,
						UserName = fName,
						LastLocation = lastLoc,
						Category = "ONLINE_ROBLOX",
					})
				end
			end
		end
	end

	-- Fetch first page of all friends so offline friends also populate the Friend List
	local okPages, friendPages = pcall(function()
		return Players:GetFriendsAsync(uid)
	end)
	if okPages and friendPages then
		local okPage, items = pcall(function()
			return friendPages:GetCurrentPage()
		end)
		if okPage and type(items) == "table" then
			for _, item in ipairs(items) do
				local fUid = tonumber(item.Id) or 0
				if fUid > 0 and fUid ~= uid and not seenOnline[fUid] then
					if #offline < 25 then
						table.insert(offline, {
							UserId = fUid,
							DisplayName = tostring(item.Username or ("Racer #" .. tostring(fUid))),
							UserName = tostring(item.Username or ""),
							Category = "OFFLINE",
						})
					end
				end
			end
		end
	end

	friendCache[uid] = {
		FetchedAt = now,
		OtherServer = otherServer,
		OnlineRoblox = onlineRoblox,
		Offline = offline,
	}

	local fOther, fOnline, fOff = {}, {}, {}
	for _, f in ipairs(otherServer) do
		if not inServerUids[f.UserId] then
			table.insert(fOther, f)
		end
	end
	for _, f in ipairs(onlineRoblox) do
		if not inServerUids[f.UserId] then
			table.insert(fOnline, f)
		end
	end
	for _, f in ipairs(offline) do
		if not inServerUids[f.UserId] then
			table.insert(fOff, f)
		end
	end
	return fOther, fOnline, fOff
end

---------------------------------------------------------------------
-- REMOTE FUNCTION API
---------------------------------------------------------------------
function PvPService.GetLobbyState(player: Player): any
	local uid = player.UserId
	local _, myStats, myProf, myCar = buildPlayerVisualSnapshot(player)
	local myRank = PvPData.GetRankForELO(myProf.PvP.ELO)

	local inServerUids: { [number]: boolean } = { [uid] = true }
	local serverPlayers = {}
	local friendsInServer = {}

	for _, other in ipairs(Players:GetPlayers()) do
		if other.UserId ~= uid then
			inServerUids[other.UserId] = true
			local vis, oStats, oProf, oCar = buildPlayerVisualSnapshot(other)
			local oRank = PvPData.GetRankForELO(oProf.PvP.ELO)
			local isFr = isInServerFriend(uid, other.UserId)
			local row = {
				UserId = other.UserId,
				DisplayName = getDisplayName(other),
				UserName = other.Name,
				IsFriend = isFr,
				CarId = vis.CarId,
				CarName = oCar.Name,
				ClassLetter = oStats.ClassLetter,
				Rating = oStats.Rating,
				TotalHP = oStats.TotalHP,
				ELO = oProf.PvP.ELO,
				RankName = oRank.Name,
				RankColor = oRank.Color,
				Status = getPlayerStatus(other.UserId),
				Category = "IN_SERVER",
			}
			table.insert(serverPlayers, row)
			if isFr then
				table.insert(friendsInServer, row)
			end
		end
	end

	table.sort(serverPlayers, function(a, b)
		if a.IsFriend ~= b.IsFriend then
			return a.IsFriend
		end
		return a.ELO > b.ELO
	end)
	table.sort(friendsInServer, function(a, b)
		return a.ELO > b.ELO
	end)

	local friendsOtherServer, friendsOnlineRoblox, friendsOffline = getCachedExternalFriends(player, inServerUids)

	local incoming = {}
	local outgoing = {}
	for _, c in pairs(challenges) do
		if c.ToUserId == uid then
			table.insert(incoming, serializeChallenge(c))
		elseif c.FromUserId == uid then
			table.insert(outgoing, serializeChallenge(c))
		end
	end

	local qCount = 0
	for _ in pairs(queue) do
		qCount += 1
	end

	local myQ = queue[uid]
	local queueState = if myQ
		then {
			InQueue = true,
			ElapsedSec = math.max(0, math.floor(os.clock() - myQ.JoinedAt)),
			TrackId = myQ.TrackId,
			DistanceName = myQ.DistanceName,
			Wager = myQ.Wager,
			RatingWindow = math.floor(CFG.InitialRatingWindow + (os.clock() - myQ.JoinedAt) * CFG.RatingExpandPerSec),
			CanPracticeFallback = ((os.clock() - myQ.JoinedAt) >= CFG.BotOfferDelaySec) or (#Players:GetPlayers() <= 1),
		}
		else {
			InQueue = false,
		}

	return {
		Success = true,
		ServerTime = os.time(),
		OnlineCount = #Players:GetPlayers(),
		QueueCount = qCount,
		MyPvP = {
			ELO = myProf.PvP.ELO,
			BestELO = myProf.PvP.BestELO,
			Wins = myProf.PvP.Wins,
			Losses = myProf.PvP.Losses,
			WinStreak = myProf.PvP.WinStreak,
			RankName = myRank.Name,
			RankColor = myRank.Color,
			NextELO = myRank.NextELO,
			CarName = myCar.Name,
			ClassLetter = myStats.ClassLetter,
			Rating = myStats.Rating,
			TotalHP = myStats.TotalHP,
			Cash = myProf.Cash or 0,
		},
		QueueState = queueState,
		FriendsInServer = friendsInServer,
		FriendsOtherServer = friendsOtherServer,
		FriendsOnlineRoblox = friendsOnlineRoblox,
		FriendsOffline = friendsOffline,
		ServerPlayers = serverPlayers,
		IncomingChallenges = incoming,
		OutgoingChallenges = outgoing,
	}
end

function PvPService.JoinQueue(player: Player, opts: any): any
	local uid = player.UserId
	if playerMatchId[uid] then
		return { Success = false, Message = "You are already in an active PvP race!" }
	end

	local trackId = if type(opts) == "table" and type(opts.TrackId) == "string" then opts.TrackId else "ANY"
	if trackId ~= "ANY" and not GameConfig.FindTrackById(trackId) then
		trackId = "ANY"
	end

	local distName = if type(opts) == "table" and type(opts.DistanceName) == "string" then opts.DistanceName else "ANY"
	if distName ~= "ANY" and not GameConfig.TRACK.DISTANCES[distName] then
		distName = "ANY"
	end

	local wager = if type(opts) == "table" then math.floor(tonumber(opts.Wager) or 0) else 0
	if not PvPData.IsValidWager(wager) then
		return { Success = false, Message = "Invalid wager tier." }
	end

	local _, stats, prof, myCar = buildPlayerVisualSnapshot(player)
	if wager > 0 and myCar and myCar.AdminExclusive then
		return { Success = false, Message = "Admin Exclusive car is limited to FREE ($0) PvP races!" }
	end
	if wager > 0 and (prof.Cash or 0) < wager then
		return { Success = false, Message = "Not enough cash to cover that wager!" }
	end

	queue[uid] = {
		UserId = uid,
		Player = player,
		JoinedAt = os.clock(),
		TrackId = trackId,
		DistanceName = distName,
		Wager = wager,
		Rating = stats.Rating,
		ClassLetter = stats.ClassLetter,
		ELO = prof.PvP.ELO,
	}

	-- Immediately attempt matchmaking
	tryMatchQuickPlay()

	if playerMatchId[uid] then
		return { Success = true, MatchedImmediately = true, Message = "Match found!" }
	end

	broadcastLobbyDirty()
	return {
		Success = true,
		MatchedImmediately = false,
		Message = "Searching for an online opponent...",
		CanPracticeFallback = (#Players:GetPlayers() <= 1),
	}
end

function PvPService.LeaveQueue(player: Player): any
	local uid = player.UserId
	queue[uid] = nil
	sendEvent(player, "QUEUE_UPDATE", { InQueue = false })
	broadcastLobbyDirty()
	return { Success = true, Message = "Left Quick Play queue." }
end

function PvPService.StartPracticeMatch(player: Player, opts: any): any
	local trackId = if type(opts) == "table" and type(opts.TrackId) == "string" then opts.TrackId else "ANY"
	local distName = if type(opts) == "table" and type(opts.DistanceName) == "string" then opts.DistanceName else "ANY"
	local ok, err = createPracticeBotMatch(player, trackId, distName)
	if not ok then
		return { Success = false, Message = err or "Unable to start practice match." }
	end
	return { Success = true, Message = "Practice Rival matched!" }
end

function PvPService.SendChallenge(player: Player, targetUserId: any, opts: any): any
	local fromUid = player.UserId
	local toUid = math.floor(tonumber(targetUserId) or 0)
	if toUid <= 0 or toUid == fromUid then
		return { Success = false, Message = "Invalid opponent." }
	end

	if playerMatchId[fromUid] then
		return { Success = false, Message = "Finish your current race first!" }
	end

	local targetPlayer = Players:GetPlayerByUserId(toUid)
	if not targetPlayer then
		return { Success = false, Message = "That player is not in this server." }
	end

	if playerMatchId[toUid] then
		return { Success = false, Message = getDisplayName(targetPlayer) .. " is currently in a race." }
	end

	local wager = if type(opts) == "table" then math.floor(tonumber(opts.Wager) or 0) else 0
	if not PvPData.IsValidWager(wager) then
		return { Success = false, Message = "Invalid wager tier." }
	end

	local fromProf = ProfileService.GetProfile(player)
	local fromCar = GameConfig.FindCarById(fromProf.SelectedCar)
	if wager > 0 and fromCar and fromCar.AdminExclusive then
		return { Success = false, Message = "Admin Exclusive car is limited to FREE ($0) PvP races!" }
	end
	if wager > 0 and (fromProf.Cash or 0) < wager then
		return { Success = false, Message = "Not enough cash for that wager!" }
	end

	-- Prevent duplicate active challenge between same sender & target
	for _, existing in pairs(challenges) do
		if existing.FromUserId == fromUid and existing.ToUserId == toUid then
			return { Success = false, Message = "You already sent a challenge to " .. getDisplayName(targetPlayer) .. "!" }
		end
	end

	local rawTrack = if type(opts) == "table" and type(opts.TrackId) == "string" then opts.TrackId else "pro_dragway"
	local rawDist = if type(opts) == "table" and type(opts.DistanceName) == "string" then opts.DistanceName else "1/4 Mile"
	local trackId, distName = resolveTrackAndDistance(rawTrack, rawDist, nil, nil)

	local now = os.clock()
	local cid = HttpService:GenerateGUID(false)
	local isFr = isInServerFriend(fromUid, toUid)
	local entry: ChallengeEntry = {
		Id = cid,
		FromUserId = fromUid,
		FromName = getDisplayName(player),
		ToUserId = toUid,
		ToName = getDisplayName(targetPlayer),
		IsFriend = isFr,
		TrackId = trackId,
		DistanceName = distName,
		Wager = wager,
		CreatedAt = now,
		ExpiresAt = now + CFG.ChallengeExpireSec,
	}
	challenges[cid] = entry

	local view = serializeChallenge(entry)
	sendEvent(targetPlayer, "CHALLENGE_RECEIVED", view)
	sendEvent(player, "CHALLENGE_UPDATED", {
		ChallengeId = cid,
		Status = "SENT",
		Challenge = view,
		Message = "Challenge sent to " .. entry.ToName .. "!",
	})

	return {
		Success = true,
		Challenge = view,
		Message = "Challenge sent to " .. entry.ToName .. "!",
	}
end

function PvPService.RespondChallenge(player: Player, challengeId: any, accept: any): any
	if type(challengeId) ~= "string" then
		return { Success = false, Message = "Invalid challenge." }
	end
	local c = challenges[challengeId]
	if not c or c.ToUserId ~= player.UserId then
		return { Success = false, Message = "Challenge expired or no longer available." }
	end

	challenges[challengeId] = nil
	local sender = Players:GetPlayerByUserId(c.FromUserId)

	if accept ~= true then
		if sender then
			sendEvent(sender, "CHALLENGE_UPDATED", {
				ChallengeId = challengeId,
				Status = "DECLINED",
				Message = getDisplayName(player) .. " declined your challenge.",
			})
		end
		return { Success = true, Message = "Challenge declined." }
	end

	if not sender then
		return { Success = false, Message = "Challenger left the server." }
	end

	local mode: "FRIEND_CHALLENGE" | "DIRECT_CHALLENGE" = if c.IsFriend then "FRIEND_CHALLENGE" else "DIRECT_CHALLENGE"
	local ok, err = createHumanMatch(sender, player, mode, c.TrackId, c.DistanceName, c.Wager)
	if not ok then
		sendEvent(sender, "CHALLENGE_UPDATED", {
			ChallengeId = challengeId,
			Status = "FAILED",
			Message = err or "Could not start match.",
		})
		return { Success = false, Message = err or "Could not start match." }
	end

	return { Success = true, Message = "Challenge accepted — heading to the strip!" }
end

function PvPService.CancelChallenge(player: Player, challengeId: any): any
	if type(challengeId) ~= "string" then
		return { Success = false, Message = "Invalid challenge." }
	end
	local c = challenges[challengeId]
	if not c or c.FromUserId ~= player.UserId then
		return { Success = false, Message = "Challenge not found." }
	end
	challenges[challengeId] = nil
	local target = Players:GetPlayerByUserId(c.ToUserId)
	if target then
		sendEvent(target, "CHALLENGE_UPDATED", {
			ChallengeId = challengeId,
			Status = "CANCELLED",
			Message = c.FromName .. " cancelled the challenge.",
		})
	end
	return { Success = true, Message = "Challenge cancelled." }
end

function PvPService.JoinFriendServer(player: Player, placeId: any, gameId: any): any
	local pid = math.floor(tonumber(placeId) or 0)
	if pid <= 0 or pid ~= game.PlaceId or type(gameId) ~= "string" or gameId == "" then
		return { Success = false, Message = "Friend's server is unavailable." }
	end
	if playerMatchId[player.UserId] then
		return { Success = false, Message = "Finish your current race before switching servers!" }
	end

	queue[player.UserId] = nil
	local ok, err = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, gameId, player)
	end)
	if not ok then
		return { Success = false, Message = "Could not join friend's server: " .. tostring(err) }
	end
	return { Success = true, Message = "Teleporting to friend's server..." }
end

---------------------------------------------------------------------
-- REMOTE EVENT HANDLERS (CLIENT ACTIONS + 20HZ TELEMETRY)
---------------------------------------------------------------------
PvPClientAction.OnServerEvent:Connect(function(player: Player, action: any, payload: any)
	if type(action) ~= "string" then
		return
	end
	local uid = player.UserId
	local matchId = playerMatchId[uid]
	if not matchId then
		return
	end
	local match = activeMatches[matchId]
	if not match or match.Phase == "RESOLVED" then
		return
	end
	local mySlot = match.Slots[uid]
	if not mySlot then
		return
	end

	local oppUid = if match.Participants[1] == uid then match.Participants[2] else match.Participants[1]
	local oppSlot = match.Slots[oppUid]

	if action == "STAGE_READY" then
		if match.Phase == "BURNOUT" then
			mySlot.StageReady = true
			if oppSlot and oppSlot.StageReady then
				advanceMatchToStaging(match)
			elseif oppSlot and not oppSlot.IsBot then
				sendEvent(oppSlot.Player, "OPPONENT_STAGED", {
					MatchId = match.Id,
					OpponentName = mySlot.DisplayName,
				})
			end
		end
	elseif action == "FALSE_START" then
		if match.Phase == "STAGING" or match.Phase == "RACING" then
			mySlot.FalseStart = true
			mySlot.Finished = true
			mySlot.PlayerET = 99.999
			if match.FirstFinishAt == 0 then
				match.FirstFinishAt = workspace:GetServerTimeNow()
			end
			if match.Mode == "PRACTICE_BOT" then
				resolveMatch(match)
				return
			end
			if oppSlot and oppSlot.Finished then
				resolveMatch(match)
			elseif oppSlot and not oppSlot.IsBot then
				sendEvent(oppSlot.Player, "OPPONENT_FINISHED", {
					MatchId = match.Id,
					FalseStart = true,
					OpponentName = mySlot.DisplayName,
					OpponentET = 99.999,
				})
			end
		end
	elseif action == "FINISH" then
		if mySlot.Finished then
			return
		end
		if type(payload) ~= "table" then
			return
		end

		local serverNow = workspace:GetServerTimeNow()
		local track = GameConfig.GetTrackById(match.TrackId)
		local rawET = tonumber(payload.PlayerET) or 99.999
		local rt = math.clamp(tonumber(payload.ReactionTime) or 9.999, 0.001, 9.999)
		local sixtyFt = math.clamp(tonumber(payload.SixtyFt) or 0, 0, 20)
		local trapMPH = math.clamp(tonumber(payload.TrapMPH) or 0, 0, 480)
		local perfectShifts = math.clamp(math.floor(tonumber(payload.PerfectShifts) or 0), 0, 14)

		-- Anti-cheat: validate ET against active car's physical floor AND server wall-clock elapsed time
		local minValidET = if mySlot.Stats
			then CarPhysics.EstimateMinValidET(mySlot.Stats, match.TargetDistFt, track)
			else 3.5
		if rawET < minValidET * 0.78 then
			rawET = minValidET
		end
		if match.GreenTime > 0 then
			local wallElapsed = math.max(0.5, serverNow - match.GreenTime + 0.35)
			if rawET < wallElapsed * 0.72 then
				rawET = math.max(minValidET, serverNow - match.GreenTime)
			end
		end

		mySlot.Finished = true
		mySlot.FalseStart = false
		mySlot.PlayerET = math.floor(rawET * 1000 + 0.5) / 1000
		mySlot.ReactionTime = rt
		mySlot.SixtyFt = sixtyFt
		mySlot.TrapMPH = trapMPH
		mySlot.PerfectShifts = perfectShifts

		if match.FirstFinishAt == 0 then
			match.FirstFinishAt = serverNow
		end

		if match.Mode == "PRACTICE_BOT" then
			resolveMatch(match)
			return
		end

		if oppSlot and oppSlot.Finished then
			resolveMatch(match)
		elseif oppSlot and not oppSlot.IsBot then
			sendEvent(oppSlot.Player, "OPPONENT_FINISHED", {
				MatchId = match.Id,
				FalseStart = false,
				OpponentName = mySlot.DisplayName,
				OpponentET = mySlot.PlayerET,
			})
		end
	elseif action == "FORFEIT" then
		if match.Phase == "BURNOUT" then
			-- Clean early cancel before staging: refund escrow!
			match.Phase = "RESOLVED"
			activeMatches[match.Id] = nil
			playerMatchId[match.Participants[1]] = nil
			if match.Participants[2] > 0 then
				playerMatchId[match.Participants[2]] = nil
			end
			refundMatchEscrow(match)
			if oppSlot and not oppSlot.IsBot then
				sendEvent(oppSlot.Player, "MATCH_CANCELLED", {
					MatchId = match.Id,
					Message = mySlot.DisplayName .. " left before staging. Wager refunded.",
				})
			end
			broadcastLobbyDirty()
		else
			mySlot.Forfeited = true
			mySlot.Finished = true
			resolveMatch(match)
		end
	end
end)

-- 20Hz Telemetry Relay (validated & clamped)
PvPTelemetry.OnServerEvent:Connect(function(player: Player, packet: any)
	if type(packet) ~= "table" then
		return
	end
	local uid = player.UserId
	local now = os.clock()
	if lastTelemetryAt[uid] and (now - lastTelemetryAt[uid]) < 0.038 then
		return -- Rate-limit above ~26Hz
	end
	lastTelemetryAt[uid] = now

	local matchId = playerMatchId[uid]
	if not matchId then
		return
	end
	local match = activeMatches[matchId]
	if not match or match.Phase == "RESOLVED" or match.Mode == "PRACTICE_BOT" then
		return
	end

	local oppUid = if match.Participants[1] == uid then match.Participants[2] else match.Participants[1]
	local oppSlot = match.Slots[oppUid]
	if not oppSlot or oppSlot.IsBot or not oppSlot.Player then
		return
	end

	PvPTelemetry:FireClient(oppSlot.Player, {
		MatchId = matchId,
		DistFt = math.clamp(tonumber(packet.DistFt) or 0, -30, match.TargetDistFt + 600),
		SpeedFtSec = math.clamp(tonumber(packet.SpeedFtSec) or 0, 0, 750),
		PitchDeg = math.clamp(tonumber(packet.PitchDeg) or 0, -5, 10),
		Wheelspin = math.clamp(tonumber(packet.Wheelspin) or 0, 0, 1),
		NosActive = packet.NosActive == true,
		Backfire = packet.Backfire == true,
		Braking = packet.Braking == true,
		TireTemp = math.clamp(tonumber(packet.TireTemp) or 22, 0, 100),
		SentAt = workspace:GetServerTimeNow(),
	})
end)

---------------------------------------------------------------------
-- PLAYER LIFECYCLE HOOKS
---------------------------------------------------------------------
function PvPService.OnPlayerAdded(player: Player)
	local prof = ProfileService.GetProfile(player)
	ensurePvPProfile(prof)
	LeaderboardService.SubmitPvpElo(player, prof.PvP.ELO)
	task.spawn(function()
		refreshServerFriendsFor(player)
		broadcastLobbyDirty()
	end)
end

function PvPService.OnPlayerRemoving(player: Player)
	local uid = player.UserId
	queue[uid] = nil
	friendCache[uid] = nil
	lastTelemetryAt[uid] = nil
	serverFriendMatrix[uid] = nil
	for _, m in pairs(serverFriendMatrix) do
		m[uid] = nil
	end

	cancelChallengesInvolving(uid, getDisplayName(player) .. " left the server.")

	local matchId = playerMatchId[uid]
	if matchId then
		local match = activeMatches[matchId]
		if match and match.Phase ~= "RESOLVED" then
			local mySlot = match.Slots[uid]
			local oppUid = if match.Participants[1] == uid then match.Participants[2] else match.Participants[1]
			local oppSlot = match.Slots[oppUid]

			if match.Phase == "BURNOUT" then
				match.Phase = "RESOLVED"
				activeMatches[match.Id] = nil
				playerMatchId[match.Participants[1]] = nil
				if match.Participants[2] > 0 then
					playerMatchId[match.Participants[2]] = nil
				end
				refundMatchEscrow(match)
				if oppSlot and not oppSlot.IsBot then
					sendEvent(oppSlot.Player, "MATCH_CANCELLED", {
						MatchId = match.Id,
						Message = getDisplayName(player) .. " disconnected before staging. Wager refunded.",
					})
				end
			else
				if mySlot then
					mySlot.Forfeited = true
					mySlot.Finished = true
				end
				resolveMatch(match)
			end
		end
		playerMatchId[uid] = nil
	end

	broadcastLobbyDirty()
end

---------------------------------------------------------------------
-- BACKGROUND HEARTBEATS (MATCH LIFECYCLE + MATCHMAKING + EXPIRATION)
---------------------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(0.2)
		local serverNow = workspace:GetServerTimeNow()
		for _, match in pairs(activeMatches) do
			if match.Phase == "BURNOUT" then
				if serverNow >= match.BurnoutEndTime then
					advanceMatchToStaging(match)
				end
			elseif match.Phase == "STAGING" then
				if match.GreenTime > 0 and serverNow >= match.GreenTime then
					match.Phase = "RACING"
				end
			elseif match.Phase == "RACING" then
				if match.FirstFinishAt > 0 and (serverNow - match.FirstFinishAt) >= CFG.PostFirstFinishTimeoutSec then
					resolveMatch(match)
				elseif match.GreenTime > 0 and (serverNow - match.GreenTime) >= CFG.MaxMatchDurationSec then
					resolveMatch(match)
				end
			end
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(1.0)
		local now = os.clock()

		-- Expire stale challenges
		local expired = {}
		for cid, c in pairs(challenges) do
			if now >= c.ExpiresAt then
				table.insert(expired, cid)
			end
		end
		for _, cid in ipairs(expired) do
			local c = challenges[cid]
			challenges[cid] = nil
			if c then
				local pFrom = Players:GetPlayerByUserId(c.FromUserId)
				local pTo = Players:GetPlayerByUserId(c.ToUserId)
				sendEvent(pFrom, "CHALLENGE_UPDATED", {
					ChallengeId = cid,
					Status = "EXPIRED",
					Message = "Challenge to " .. c.ToName .. " expired.",
				})
				sendEvent(pTo, "CHALLENGE_UPDATED", {
					ChallengeId = cid,
					Status = "EXPIRED",
					Message = "Challenge from " .. c.FromName .. " expired.",
				})
			end
		end

		-- Run Quick Play matchmaking & send live queue status pulses
		tryMatchQuickPlay()
		local qCount = 0
		for _ in pairs(queue) do
			qCount += 1
		end
		local onlineCount = #Players:GetPlayers()
		for _, entry in pairs(queue) do
			local elapsed = math.max(0, math.floor(now - entry.JoinedAt))
			sendEvent(entry.Player, "QUEUE_UPDATE", {
				InQueue = true,
				ElapsedSec = elapsed,
				QueueCount = qCount,
				OnlineCount = onlineCount,
				RatingWindow = if elapsed >= 16 then 9999 else math.floor(CFG.InitialRatingWindow + elapsed * CFG.RatingExpandPerSec),
				CanPracticeFallback = (elapsed >= CFG.BotOfferDelaySec) or (onlineCount <= 1),
			})
		end
	end
end)

return PvPService
