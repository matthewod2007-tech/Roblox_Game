--!strict
-- GameServer.luau
-- Server-side world dressing, DataStore persistence, economy, shop validation, and race payouts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local ShopService = require(script.Parent:WaitForChild("ShopService"))
local TournamentService = require(script.Parent:WaitForChild("TournamentService"))
local StoryService = require(script.Parent:WaitForChild("StoryService"))
local RetentionService = require(script.Parent:WaitForChild("RetentionService"))
local MonetizationService = require(script.Parent:WaitForChild("MonetizationService"))
local LeaderboardService = require(script.Parent:WaitForChild("LeaderboardService"))
local PvPService = require(script.Parent:WaitForChild("PvPService"))
local GhostService = require(script.Parent:WaitForChild("GhostService"))
local AntiCheatService = require(script.Parent:WaitForChild("AntiCheatService"))

local lastRaceTime: { [number]: number } = {}
local sessionOpponentWins: { [number]: { [string]: number } } = {}

---------------------------------------------------------------------
-- SERVER PLAYER HOLDING PAD (Client PixelWorld2D renders the entire 2D pixel world!)
---------------------------------------------------------------------
local function ensureHoldingPad()
	if workspace:FindFirstChild("PlayerHoldingPad") then
		return
	end
	local lobbyPad = Instance.new("Part")
	lobbyPad.Name = "PlayerHoldingPad"
	lobbyPad.Size = Vector3.new(30, 1, 30)
	lobbyPad.CFrame = CFrame.new(0, 200, 0)
	lobbyPad.Color = Color3.fromRGB(30, 30, 30)
	lobbyPad.Anchored = true
	lobbyPad.CanCollide = true
	lobbyPad.Transparency = 1
	lobbyPad.Parent = workspace
end

ensureHoldingPad()

---------------------------------------------------------------------
-- PLAYER LIFECYCLE
---------------------------------------------------------------------
Players.PlayerAdded:Connect(function(player)
	ProfileService.LoadProfile(player)
	AntiCheatService.OnPlayerAdded(player)
	RetentionService.OnPlayerAdded(player)
	MonetizationService.OnPlayerAdded(player)
	PvPService.OnPlayerAdded(player)

	player.CharacterAdded:Connect(function(char)
		task.defer(function()
			local hrp = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
			if hrp then
				hrp.CFrame = CFrame.new(0, 204, 0)
				hrp.Anchored = true
			end
		end)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	PvPService.OnPlayerRemoving(player)
	TournamentService.ClearPlayer(player)
	StoryService.ClearPlayer(player)
	RetentionService.OnPlayerRemoving(player)
	MonetizationService.OnPlayerRemoving(player)
	AntiCheatService.OnPlayerRemoving(player)
	ProfileService.ReleaseProfile(player)
	lastRaceTime[player.UserId] = nil
	sessionOpponentWins[player.UserId] = nil
end)

game:BindToClose(function()
	if RunService:IsStudio() then
		return
	end
	ProfileService.SaveAll()
end)

-- Handle players who joined before script connected
for _, player in ipairs(Players:GetPlayers()) do
	ProfileService.GetProfile(player)
	AntiCheatService.OnPlayerAdded(player)
	RetentionService.OnPlayerAdded(player)
	MonetizationService.OnPlayerAdded(player)
	PvPService.OnPlayerAdded(player)
end

---------------------------------------------------------------------
-- REMOTE HANDLERS
---------------------------------------------------------------------
local GetPlayerData = Remotes:WaitForChild("GetPlayerData") :: RemoteFunction
GetPlayerData.OnServerInvoke = function(player)
	return ProfileService.GetSnapshot(player)
end

local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade") :: RemoteFunction
BuyUpgrade.OnServerInvoke = function(player, category, upgradeId, carId)
	return ShopService.BuyUpgrade(player, category, upgradeId, carId)
end

local EquipUpgrade = Remotes:WaitForChild("EquipUpgrade") :: RemoteFunction
EquipUpgrade.OnServerInvoke = function(player, category, upgradeId, carId)
	return ShopService.EquipUpgrade(player, category, upgradeId, carId)
end

local BuyCar = Remotes:WaitForChild("BuyCar") :: RemoteFunction
BuyCar.OnServerInvoke = function(player, carId)
	return ShopService.BuyCar(player, carId)
end

local SelectCar = Remotes:WaitForChild("SelectCar") :: RemoteFunction
SelectCar.OnServerInvoke = function(player, carId)
	return ShopService.SelectCar(player, carId)
end

local SellCar = Remotes:WaitForChild("SellCar") :: RemoteFunction
SellCar.OnServerInvoke = function(player, carId)
	return ShopService.SellCar(player, carId)
end

local UpdateCosmetics = Remotes:WaitForChild("UpdateCosmetics") :: RemoteFunction
UpdateCosmetics.OnServerInvoke = function(player, cosmetics)
	return ShopService.UpdateCosmetics(player, cosmetics)
end

local UpdateTuning = Remotes:WaitForChild("UpdateTuning") :: RemoteFunction
UpdateTuning.OnServerInvoke = function(player, tuning)
	return ShopService.UpdateTuning(player, tuning)
end

local function isValidKeyCodeName(v: any): boolean
	if type(v) ~= "string" or #v == 0 or #v > 24 then
		return false
	end
	local ok, item = pcall(function()
		return (Enum.KeyCode :: any)[v]
	end)
	return ok and typeof(item) == "EnumItem"
end

local UpdateSettings = Remotes:WaitForChild("UpdateSettings") :: RemoteFunction
UpdateSettings.OnServerInvoke = function(player, payload)
	if type(payload) ~= "table" then
		return { Success = false, Message = "Invalid settings payload." }
	end
	local profile = ProfileService.GetProfile(player)
	if type(profile.Settings) ~= "table" then
		profile.Settings = GameConfig.SCHEMA.CreateDefaultProfile().Settings
	end
	if type(payload.HapticsEnabled) == "boolean" then
		profile.Settings.HapticsEnabled = payload.HapticsEnabled
	end
	local bindKeys = { "Throttle", "ShiftUp", "ShiftDown", "NOS" }
	if type(payload.Keybinds) == "table" then
		if type(profile.Settings.Keybinds) ~= "table" then
			profile.Settings.Keybinds = {}
		end
		for _, k in ipairs(bindKeys) do
			local v = payload.Keybinds[k]
			if isValidKeyCodeName(v) then
				profile.Settings.Keybinds[k] = v
			end
		end
	end
	if type(payload.GamepadBinds) == "table" then
		if type(profile.Settings.GamepadBinds) ~= "table" then
			profile.Settings.GamepadBinds = {}
		end
		for _, k in ipairs(bindKeys) do
			local v = payload.GamepadBinds[k]
			if isValidKeyCodeName(v) then
				profile.Settings.GamepadBinds[k] = v
			end
		end
	end
	ProfileService.MarkDirty(player)
	ProfileService.SaveProfile(player)
	return {
		Success = true,
		Message = "Controls & haptics saved!",
		Settings = ProfileService.DeepCopy(profile.Settings),
		Profile = ProfileService.DeepCopy(profile),
	}
end

local StartTournament = Remotes:WaitForChild("StartTournament") :: RemoteFunction
StartTournament.OnServerInvoke = function(player, tournamentId)
	return TournamentService.StartTournament(player, tournamentId)
end

local GetTournamentState = Remotes:WaitForChild("GetTournamentState") :: RemoteFunction
GetTournamentState.OnServerInvoke = function(player)
	return TournamentService.GetState(player)
end

local AbandonTournament = Remotes:WaitForChild("AbandonTournament") :: RemoteFunction
AbandonTournament.OnServerInvoke = function(player)
	return TournamentService.AbandonTournament(player)
end

local GetTournamentReplays = Remotes:WaitForChild("GetTournamentReplays") :: RemoteFunction
GetTournamentReplays.OnServerInvoke = function(player)
	return TournamentService.GetReplays(player)
end

local StartStoryEvent = Remotes:WaitForChild("StartStoryEvent") :: RemoteFunction
StartStoryEvent.OnServerInvoke = function(player, eventId)
	return StoryService.StartEvent(player, eventId)
end

local GetStorySeriesState = Remotes:WaitForChild("GetStorySeriesState") :: RemoteFunction
GetStorySeriesState.OnServerInvoke = function(player)
	return StoryService.GetSeriesState(player)
end

local SubmitStoryChoice = Remotes:WaitForChild("SubmitStoryChoice") :: RemoteFunction
SubmitStoryChoice.OnServerInvoke = function(player, choiceId, optionId)
	return StoryService.SubmitChoice(player, choiceId, optionId)
end

-- LiveOps, Retention, Monetization & Leaderboard Remotes
local GetLiveOpsState = Remotes:WaitForChild("GetLiveOpsState") :: RemoteFunction
GetLiveOpsState.OnServerInvoke = function(player)
	return {
		Success = true,
		Retention = RetentionService.GetState(player),
		Monetization = MonetizationService.GetState(player),
	}
end

local ClaimOnboarding = Remotes:WaitForChild("ClaimOnboarding") :: RemoteFunction
ClaimOnboarding.OnServerInvoke = function(player)
	return RetentionService.ClaimOnboarding(player)
end

local ClaimDailyStreak = Remotes:WaitForChild("ClaimDailyStreak") :: RemoteFunction
ClaimDailyStreak.OnServerInvoke = function(player)
	return RetentionService.ClaimDailyStreak(player)
end

local ClaimPlaytimeGift = Remotes:WaitForChild("ClaimPlaytimeGift") :: RemoteFunction
ClaimPlaytimeGift.OnServerInvoke = function(player, giftId)
	return RetentionService.ClaimPlaytimeGift(player, giftId)
end

local ClaimContract = Remotes:WaitForChild("ClaimContract") :: RemoteFunction
ClaimContract.OnServerInvoke = function(player, contractId)
	return RetentionService.ClaimContract(player, contractId)
end

local RedeemCode = Remotes:WaitForChild("RedeemCode") :: RemoteFunction
RedeemCode.OnServerInvoke = function(player, rawCode)
	return RetentionService.RedeemCode(player, rawCode)
end

local ClaimGroupReward = Remotes:WaitForChild("ClaimGroupReward") :: RemoteFunction
ClaimGroupReward.OnServerInvoke = function(player)
	return RetentionService.ClaimGroupReward(player)
end

local ClaimSeasonTier = Remotes:WaitForChild("ClaimSeasonTier") :: RemoteFunction
ClaimSeasonTier.OnServerInvoke = function(player, tierNum, track)
	return RetentionService.ClaimSeasonTier(player, tierNum, track)
end

local OpenCrate = Remotes:WaitForChild("OpenCrate") :: RemoteFunction
OpenCrate.OnServerInvoke = function(player)
	return MonetizationService.OpenCrate(player)
end

local RequestStudioTestPurchase = Remotes:WaitForChild("RequestStudioTestPurchase") :: RemoteFunction
RequestStudioTestPurchase.OnServerInvoke = function(player, kind, key)
	return MonetizationService.ProcessStudioTestPurchase(player, kind, key)
end

local GetLeaderboards = Remotes:WaitForChild("GetLeaderboards") :: RemoteFunction
GetLeaderboards.OnServerInvoke = function(player)
	return LeaderboardService.GetBoards(player)
end

local StartTestDrive = Remotes:WaitForChild("StartTestDrive") :: RemoteFunction
StartTestDrive.OnServerInvoke = function(player, carId)
	return RetentionService.StartTestDrive(player, carId)
end

-- Online PvP (Quick Play, Friend List, Direct Challenges & Escrowed Wagers)
local PvPGetLobbyState = Remotes:WaitForChild("PvPGetLobbyState") :: RemoteFunction
PvPGetLobbyState.OnServerInvoke = function(player)
	return PvPService.GetLobbyState(player)
end

local PvPJoinQueue = Remotes:WaitForChild("PvPJoinQueue") :: RemoteFunction
PvPJoinQueue.OnServerInvoke = function(player, opts)
	return PvPService.JoinQueue(player, opts)
end

local PvPLeaveQueue = Remotes:WaitForChild("PvPLeaveQueue") :: RemoteFunction
PvPLeaveQueue.OnServerInvoke = function(player)
	return PvPService.LeaveQueue(player)
end

local PvPSendChallenge = Remotes:WaitForChild("PvPSendChallenge") :: RemoteFunction
PvPSendChallenge.OnServerInvoke = function(player, targetUserId, opts)
	return PvPService.SendChallenge(player, targetUserId, opts)
end

local PvPRespondChallenge = Remotes:WaitForChild("PvPRespondChallenge") :: RemoteFunction
PvPRespondChallenge.OnServerInvoke = function(player, challengeId, accept)
	return PvPService.RespondChallenge(player, challengeId, accept)
end

local PvPCancelChallenge = Remotes:WaitForChild("PvPCancelChallenge") :: RemoteFunction
PvPCancelChallenge.OnServerInvoke = function(player, challengeId)
	return PvPService.CancelChallenge(player, challengeId)
end

local PvPJoinFriendServer = Remotes:WaitForChild("PvPJoinFriendServer") :: RemoteFunction
PvPJoinFriendServer.OnServerInvoke = function(player, placeId, gameId)
	return PvPService.JoinFriendServer(player, placeId, gameId)
end

local PvPStartPracticeMatch = Remotes:WaitForChild("PvPStartPracticeMatch") :: RemoteFunction
PvPStartPracticeMatch.OnServerInvoke = function(player, opts)
	return PvPService.StartPracticeMatch(player, opts)
end

local PvPRequestRematch = Remotes:WaitForChild("PvPRequestRematch") :: RemoteFunction
PvPRequestRematch.OnServerInvoke = function(player, matchId)
	return PvPService.RequestRematch(player, matchId)
end

-- Phase 11: Community Ghost Replays, Live Spectate & Multiplayer PvP Tournament Lobby
local SubmitGhostReplay = Remotes:WaitForChild("SubmitGhostReplay") :: RemoteFunction
SubmitGhostReplay.OnServerInvoke = function(player, payload)
	return GhostService.SubmitGhostReplay(player, payload)
end

local GetTopGhosts = Remotes:WaitForChild("GetTopGhosts") :: RemoteFunction
GetTopGhosts.OnServerInvoke = function(player, trackId, distanceName)
	return GhostService.GetTopGhosts(trackId, distanceName)
end

local GetGhostPayload = Remotes:WaitForChild("GetGhostPayload") :: RemoteFunction
GetGhostPayload.OnServerInvoke = function(player, ghostId)
	return GhostService.GetGhostPayload(ghostId)
end

local PvPGetActiveMatches = Remotes:WaitForChild("PvPGetActiveMatches") :: RemoteFunction
PvPGetActiveMatches.OnServerInvoke = function(player)
	return PvPService.GetActiveMatches(player)
end

local PvPJoinSpectate = Remotes:WaitForChild("PvPJoinSpectate") :: RemoteFunction
PvPJoinSpectate.OnServerInvoke = function(player, matchId)
	return PvPService.JoinSpectate(player, matchId)
end

local PvPLeaveSpectate = Remotes:WaitForChild("PvPLeaveSpectate") :: RemoteFunction
PvPLeaveSpectate.OnServerInvoke = function(player)
	return PvPService.LeaveSpectate(player)
end

local PvPTourneyAction = Remotes:WaitForChild("PvPTourneyAction") :: RemoteFunction
PvPTourneyAction.OnServerInvoke = function(player, action, opts)
	return PvPService.HandleTourneyAction(player, action, opts)
end

local SubmitRaceResult = Remotes:WaitForChild("SubmitRaceResult") :: RemoteFunction
SubmitRaceResult.OnServerInvoke = function(player, payload: any)
	local now = os.clock()
	if lastRaceTime[player.UserId] and (now - lastRaceTime[player.UserId]) < 2.5 then
		return { Success = false, Message = "Race cooldown." }
	end
	lastRaceTime[player.UserId] = now

	if type(payload) ~= "table" then
		return { Success = false }
	end

	local profile, slot = ProfileService.GetActiveSlot(player)
	local raceMode = tostring(payload.RaceMode or "STANDARD")
	local isTestDrive = (raceMode == "TEST_DRIVE")
	local isTournament = (raceMode == "TOURNAMENT")
	local isQuickRace = (raceMode == "QUICK_RACE")
	local isStory = (raceMode == "STORY")

	-- Free 1-Run Dealership Test Drive: clean run with no career record pollution!
	if isTestDrive then
		local tdCarId = RetentionService.ConsumeActiveTestDrive(player) or tostring(payload.TestDriveCarId or "")
		local tipCash = 350
		profile.Cash += tipCash
		ProfileService.MarkDirty(player)
		ProfileService.UpdateLeaderstats(player, profile)
		return {
			Success = true,
			Won = true,
			Reward = tipCash,
			ShiftBonus = 0,
			NewRecord = false,
			IsTestDrive = true,
			TestDriveCarId = tdCarId,
			Profile = ProfileService.DeepCopy(profile),
			RetentionState = RetentionService.GetState(player),
			MonetizationState = MonetizationService.GetState(player),
		}
	end

	local opp = GameConfig.GetOpponentById(tostring(payload.OpponentId or "rookie"))
	local track = GameConfig.GetTrackById(tostring(payload.TrackId or "alpine_highway"))
	local rawDist = tostring(payload.DistanceName or "1/4 Mile")
	local distName = if GameConfig.TRACK.DISTANCES[rawDist] then rawDist else GameConfig.GetTrackDefaultDistance(track.Id)
	local storyEventId = tostring(payload.StoryEventId or "")

	-- Enforce server-authoritative track, distance, and opponent for Tournament & Story races!
	if isTournament then
		local heat, bracket, oppEntrant = TournamentService.GetCurrentPlayerHeat(player)
		if not heat or not bracket or not oppEntrant then
			return { Success = false, Message = "No active tournament heat." }
		end
		track = GameConfig.GetTrackById(bracket.TrackId)
		distName = bracket.DistanceName
		opp = GameConfig.GetOpponentById(tostring(oppEntrant.OpponentId or "rookie"))
	elseif isStory then
		local ev = StoryService.GetActiveEvent(player)
		if not ev or ev.Id ~= storyEventId then
			return { Success = false, Message = "No active story event." }
		end
		track = GameConfig.GetTrackById(ev.TrackId)
		distName = ev.DistanceName
		opp = GameConfig.GetOpponentById(ev.OpponentId)
	else
		-- Apply optional solo weather override (e.g. Rain -15% grip) server-authoritatively before AntiCheat!
		if type(payload.WeatherOverride) == "string" then
			track = GameConfig.ResolveTrackWithWeather(track, payload.WeatherOverride)
		end
	end

	local distFt = GameConfig.TRACK.DISTANCES[distName] or 1320
	local playerET = tonumber(payload.PlayerET) or 99
	local oppET = tonumber(payload.OpponentET) or CarPhysics.ComputeOpponentTargetET(opp.TargetQuarterET, distName, track)
	local reactionTime = math.clamp(tonumber(payload.ReactionTime) or 9.999, 0.001, 9.999)
	local sixtyFt = math.clamp(tonumber(payload.SixtyFt) or 0, 0, 20)
	local trapMPH = math.clamp(tonumber(payload.TrapMPH) or 0, 0, 480)
	local perfectShifts = math.clamp(math.floor(tonumber(payload.PerfectShifts) or 0), 0, 14)
	local falseStart = payload.FalseStart == true

	-- Anti-Cheat v2: Dynamic CarPhysics multi-split validation (30ft / 60ft / 100ft / FinishET / TrapMPH)
	local stats = CarPhysics.ComputeStats(profile)
	local acResult = AntiCheatService.ValidateRun(player, stats, slot.Tuning, track, distFt, {
		PlayerET = playerET,
		ReactionTime = reactionTime,
		ThirtyFt = tonumber(payload.ThirtyFt),
		SixtyFt = sixtyFt,
		HundredFt = tonumber(payload.HundredFt),
		TrapMPH = trapMPH,
		PerfectShifts = perfectShifts,
		FalseStart = falseStart,
		StagingDurationSec = tonumber(payload.StagingDurationSec),
	})

	if acResult.Rejected then
		warn(
			string.format(
				"[AntiCheat] Rejected solo run from %s (score=%d): %s",
				player.Name,
				acResult.SuspicionScore,
				table.concat(acResult.Reasons, "; ")
			)
		)
		return {
			Success = true,
			Won = false,
			Reward = 0,
			BaseReward = 0,
			ShiftBonus = 0,
			NewRecord = false,
			AntiCheatRejected = true,
			Message = "Run rejected by telemetry verification.",
			Profile = ProfileService.DeepCopy(profile),
			RetentionState = RetentionService.GetState(player),
			MonetizationState = MonetizationService.GetState(player),
		}
	end

	local won = (not falseStart) and (playerET <= oppET)
	local distScale = GameConfig.TRACK.DISTANCE_REWARD_SCALE[distName] or 1.0
	local shiftBonus = if won then (perfectShifts * 120) else 0
	local totalReward = 0
	local farmScale = 1.0
	local tournamentOutcome: any = nil
	local storyOutcome: any = nil

	if isTournament then
		tournamentOutcome = TournamentService.RecordHeatResult(player, won, playerET, oppET, payload.ReplaySamples)
		if tournamentOutcome and won then
			totalReward = (tournamentOutcome.TournamentPayout or 0) + shiftBonus
		end
	elseif isStory then
		storyOutcome = StoryService.RecordResult(player, storyEventId, won, playerET, reactionTime, sixtyFt, trapMPH, falseStart, perfectShifts)
		if storyOutcome then
			won = storyOutcome.HeatPassed == true
			shiftBonus = if won then (perfectShifts * 120) else 0
			if won then
				totalReward = (storyOutcome.CashPayout or 0) + shiftBonus
			end
		end
	else
		if won then
			local rawBase = if isQuickRace
				then GameConfig.ComputeQuickRaceBaseReward(stats.Rating)
				else opp.Reward
			if not isQuickRace then
				local oppMap = sessionOpponentWins[player.UserId]
				if not oppMap then
					oppMap = {}
					sessionOpponentWins[player.UserId] = oppMap
				end
				local priorWins = oppMap[opp.Id] or 0
				farmScale = GameConfig.ComputeFarmScale(priorWins, stats.Rating, opp.Rating or 150)
				oppMap[opp.Id] = priorWins + 1
			end
			local baseReward = math.floor(rawBase * distScale * farmScale)
			totalReward = baseReward + shiftBonus
		else
			-- Losses earn $0 cash
			totalReward = 0
			shiftBonus = 0
		end
	end

	-- Apply per-race base cash cap BEFORE Gamepass & Boost multipliers (skip capping big tournament prize pools)
	if not isTournament and totalReward > GameConfig.ECONOMY.MAX_BASE_RACE_REWARD then
		totalReward = GameConfig.ECONOMY.MAX_BASE_RACE_REWARD
	end

	if won then
		profile.Stats.Wins = (profile.Stats.Wins or 0) + 1
	else
		profile.Stats.Losses = (profile.Stats.Losses or 0) + 1
	end

	-- Advance Win Streak, Daily Contracts, Season Pass XP & First-Race Onboarding Bonus!
	local retProg = RetentionService.RecordRaceProgress(
		player,
		won,
		falseStart,
		raceMode,
		perfectShifts,
		reactionTime,
		trapMPH
	)

	-- Unified non-P2W Reward Stacking Formula:
	-- FinalCash = floor(Base * (1 + WinStreak + FriendBonus + VIP) * DoubleCash * Timed2xBoost)
	local winStreakBonus = if won then RetentionService.GetWinStreakBonus(profile) else 0
	local friendBonus = RetentionService.GetFriendBonus(player)
	local vipBonus = if MonetizationService.HasPass(profile, "VIPClub") then 0.25 else 0
	local doubleCashMult = if MonetizationService.HasPass(profile, "DoubleCash") then 2.0 else 1.0
	local timedBoostMult = if MonetizationService.IsCashBoostActive(profile) then 2.0 else 1.0
	local additiveMult = 1.0 + winStreakBonus + friendBonus + vipBonus
	local finalReward = if won then math.floor(totalReward * additiveMult * doubleCashMult * timedBoostMult + 0.5) else 0

	-- Jump-Start Fine ($200 deducted on false start, clamped so Cash never goes negative)
	local jumpStartFine = 0
	if falseStart then
		jumpStartFine = math.min(math.max(0, profile.Cash or 0), GameConfig.ECONOMY.JUMP_START_FINE)
		profile.Cash = math.max(0, (profile.Cash or 0) - jumpStartFine)
	end

	profile.Cash += finalReward

	if tournamentOutcome and tournamentOutcome.Bracket and tournamentOutcome.Bracket.Status == "WON" then
		local dName = if player.DisplayName ~= "" then player.DisplayName else player.Name
		LeaderboardService.BroadcastFlex(
			"TOURNAMENT CHAMPION!",
			string.format("%s just won the %s!", dName, tostring(tournamentOutcome.Bracket.Name or "Cup")),
			{ 255, 205, 55 }
		)
	end

	local newRecord = false
	if not falseStart then
		local roundedET = math.floor(playerET * 1000 + 0.5) / 1000
		local roundedMPH = math.floor(trapMPH * 10 + 0.5) / 10

		if distName == "1/4 Mile" then
			if roundedET < (profile.Stats.BestQuarterET or 99.999) then
				profile.Stats.BestQuarterET = roundedET
				newRecord = true
			end
			if roundedET < (slot.BestQuarterET or 99.999) then
				slot.BestQuarterET = roundedET
			end
		elseif distName == "1/8 Mile" then
			if roundedET < (profile.Stats.BestEighthET or 99.999) then
				profile.Stats.BestEighthET = roundedET
				newRecord = true
			end
			if roundedET < (slot.BestEighthET or 99.999) then
				slot.BestEighthET = roundedET
			end
		elseif distName == "1/2 Mile" then
			if roundedET < (profile.Stats.BestHalfET or 99.999) then
				profile.Stats.BestHalfET = roundedET
				newRecord = true
			end
			if roundedET < (slot.BestHalfET or 99.999) then
				slot.BestHalfET = roundedET
			end
		elseif distName == "1 Mile" then
			if roundedET < (profile.Stats.BestMileET or 99.999) then
				profile.Stats.BestMileET = roundedET
				newRecord = true
			end
			if roundedET < (slot.BestMileET or 99.999) then
				slot.BestMileET = roundedET
			end
		end

		if roundedMPH > (profile.Stats.BestTrapMPH or 0) then
			profile.Stats.BestTrapMPH = roundedMPH
		end
		if roundedMPH > (slot.BestTrapMPH or 0) then
			slot.BestTrapMPH = roundedMPH
		end
	end

	local activeCarDef = GameConfig.FindCarById(profile.SelectedCar)
	if not (activeCarDef and activeCarDef.AdminExclusive) then
		LeaderboardService.SubmitRun(
			player,
			profile.Stats.BestQuarterET or 99.999,
			profile.Stats.BestTrapMPH or 0,
			profile.Stats.Wins or 0,
			newRecord and (distName == "1/4 Mile")
		)
	end

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Won = won,
		Reward = finalReward,
		BaseReward = totalReward,
		ShiftBonus = shiftBonus,
		JumpStartFine = jumpStartFine,
		NewRecord = newRecord,
		TournamentOutcome = tournamentOutcome,
		StoryOutcome = storyOutcome,
		BonusBreakdown = {
			WinStreak = retProg.WinStreak,
			WinStreakPct = math.floor(winStreakBonus * 100 + 0.5),
			FriendPct = math.floor(friendBonus * 100 + 0.5),
			VipPct = math.floor(vipBonus * 100 + 0.5),
			FarmScalePct = math.floor(farmScale * 100 + 0.5),
			DoubleCash = doubleCashMult > 1.0,
			TimedBoost = timedBoostMult > 1.0,
			SeasonXP = retProg.SeasonXPGained,
			OnboardingBonus = retProg.OnboardingJustClaimed,
		},
		RetentionState = RetentionService.GetState(player),
		MonetizationState = MonetizationService.GetState(player),
		Profile = ProfileService.DeepCopy(profile),
	}
end

return true
