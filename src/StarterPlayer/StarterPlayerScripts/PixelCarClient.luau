--!strict
-- PixelCarClient.luau
-- Main client controller for Pixel Drag Racer (100% Pure 2D Pixel Art):
-- 2D Pixel World Engine (Garage/Dyno + 6 Biome Drag Strips), 60fps drag racing physics loop,
-- keyboard/touch/gamepad input handling, audio, and UI coordination.

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local PixelCar2D = require(Modules:WaitForChild("PixelCar2D"))

local InputResponsive = require(script.Parent:WaitForChild("InputResponsive"))
local PixelWorld2D = require(script.Parent:WaitForChild("PixelWorld2D"))
local RaceHUD = require(script.Parent:WaitForChild("RaceHUD"))
local GarageUI = require(script.Parent:WaitForChild("GarageUI"))
local MainMenuUI = require(script.Parent:WaitForChild("MainMenuUI"))
local TopBarUI = require(script.Parent:WaitForChild("TopBarUI"))
local DialogueUI = require(script.Parent:WaitForChild("DialogueUI"))
local LiveOpsUI = require(script.Parent:WaitForChild("LiveOpsUI"))
local PvPUI = require(script.Parent:WaitForChild("PvPUI"))
local DevProfilerUI = require(script.Parent:WaitForChild("DevProfilerUI"))
local SoundController = require(script.Parent:WaitForChild("SoundController"))

---------------------------------------------------------------------
-- MOBILE & CONTROLLER ENVIRONMENT SETUP
---------------------------------------------------------------------
-- Hide default Roblox mobile thumbstick / jump button so phone HUD stays 100% unobstructed
UserInputService.ModalEnabled = true
GuiService.AutoSelectGuiEnabled = true

task.spawn(function()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)
	-- Disable PlayerModule character controls & hide TouchGui if present
	pcall(function()
		local playerScripts = localPlayer:WaitForChild("PlayerScripts", 5)
		if playerScripts then
			local pm = playerScripts:FindFirstChild("PlayerModule")
			if pm and pm:IsA("ModuleScript") then
				local controls = (require(pm) :: any):GetControls()
				if controls and controls.Disable then
					controls:Disable()
				end
			end
		end
	end)
	local existingTouchGui = playerGui:FindFirstChild("TouchGui")
	if existingTouchGui and existingTouchGui:IsA("ScreenGui") then
		existingTouchGui.Enabled = false
	end
end)

playerGui.ChildAdded:Connect(function(child)
	if child.Name == "TouchGui" and child:IsA("ScreenGui") then
		child.Enabled = false
	end
end)

-- RemoteFunctions
local GetPlayerData = Remotes:WaitForChild("GetPlayerData") :: RemoteFunction
local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade") :: RemoteFunction
local EquipUpgrade = Remotes:WaitForChild("EquipUpgrade") :: RemoteFunction
local BuyCar = Remotes:WaitForChild("BuyCar") :: RemoteFunction
local SelectCar = Remotes:WaitForChild("SelectCar") :: RemoteFunction
local SellCar = Remotes:WaitForChild("SellCar") :: RemoteFunction
local UpdateCosmetics = Remotes:WaitForChild("UpdateCosmetics") :: RemoteFunction
local UpdateTuning = Remotes:WaitForChild("UpdateTuning") :: RemoteFunction
local UpdateSettings = Remotes:WaitForChild("UpdateSettings") :: RemoteFunction
local SubmitRaceResult = Remotes:WaitForChild("SubmitRaceResult") :: RemoteFunction
local StartTournament = Remotes:WaitForChild("StartTournament") :: RemoteFunction
local GetTournamentState = Remotes:WaitForChild("GetTournamentState") :: RemoteFunction
local AbandonTournament = Remotes:WaitForChild("AbandonTournament") :: RemoteFunction
local GetTournamentReplays = Remotes:WaitForChild("GetTournamentReplays") :: RemoteFunction
local StartStoryEvent = Remotes:WaitForChild("StartStoryEvent") :: RemoteFunction
local GetStorySeriesState = Remotes:WaitForChild("GetStorySeriesState") :: RemoteFunction
local SubmitStoryChoice = Remotes:WaitForChild("SubmitStoryChoice") :: RemoteFunction
local GetLiveOpsState = Remotes:WaitForChild("GetLiveOpsState") :: RemoteFunction
local ClaimOnboarding = Remotes:WaitForChild("ClaimOnboarding") :: RemoteFunction
local ClaimDailyStreak = Remotes:WaitForChild("ClaimDailyStreak") :: RemoteFunction
local ClaimPlaytimeGift = Remotes:WaitForChild("ClaimPlaytimeGift") :: RemoteFunction
local ClaimContract = Remotes:WaitForChild("ClaimContract") :: RemoteFunction
local RedeemCode = Remotes:WaitForChild("RedeemCode") :: RemoteFunction
local ClaimGroupReward = Remotes:WaitForChild("ClaimGroupReward") :: RemoteFunction
local ClaimSeasonTier = Remotes:WaitForChild("ClaimSeasonTier") :: RemoteFunction
local OpenCrate = Remotes:WaitForChild("OpenCrate") :: RemoteFunction
local RequestStudioTestPurchase = Remotes:WaitForChild("RequestStudioTestPurchase") :: RemoteFunction
local GetLeaderboards = Remotes:WaitForChild("GetLeaderboards") :: RemoteFunction
local StartTestDrive = Remotes:WaitForChild("StartTestDrive") :: RemoteFunction
local PvPGetLobbyState = Remotes:WaitForChild("PvPGetLobbyState") :: RemoteFunction
local PvPJoinQueue = Remotes:WaitForChild("PvPJoinQueue") :: RemoteFunction
local PvPLeaveQueue = Remotes:WaitForChild("PvPLeaveQueue") :: RemoteFunction
local PvPSendChallenge = Remotes:WaitForChild("PvPSendChallenge") :: RemoteFunction
local PvPRespondChallenge = Remotes:WaitForChild("PvPRespondChallenge") :: RemoteFunction
local PvPCancelChallenge = Remotes:WaitForChild("PvPCancelChallenge") :: RemoteFunction
local PvPJoinFriendServer = Remotes:WaitForChild("PvPJoinFriendServer") :: RemoteFunction
local PvPStartPracticeMatch = Remotes:WaitForChild("PvPStartPracticeMatch") :: RemoteFunction
local PvPRequestRematch = Remotes:WaitForChild("PvPRequestRematch") :: RemoteFunction
local SubmitGhostReplay = Remotes:WaitForChild("SubmitGhostReplay") :: RemoteFunction
local GetTopGhosts = Remotes:WaitForChild("GetTopGhosts") :: RemoteFunction
local GetGhostPayload = Remotes:WaitForChild("GetGhostPayload") :: RemoteFunction
local PvPGetActiveMatches = Remotes:WaitForChild("PvPGetActiveMatches") :: RemoteFunction
local PvPJoinSpectate = Remotes:WaitForChild("PvPJoinSpectate") :: RemoteFunction
local PvPLeaveSpectate = Remotes:WaitForChild("PvPLeaveSpectate") :: RemoteFunction
local PvPTourneyAction = Remotes:WaitForChild("PvPTourneyAction") :: RemoteFunction
local PvPClientAction = Remotes:WaitForChild("PvPClientAction") :: RemoteEvent
local PvPStateEvent = Remotes:WaitForChild("PvPStateEvent") :: RemoteEvent
local PvPTelemetry = Remotes:WaitForChild("PvPTelemetry") :: RemoteEvent
local ServerAnnouncement = Remotes:WaitForChild("ServerAnnouncement") :: RemoteEvent
local ProfileUpdated = Remotes:WaitForChild("ProfileUpdated") :: RemoteEvent

---------------------------------------------------------------------
-- CLIENT STATE (PURE 2D PIXEL WORLD)
---------------------------------------------------------------------
local BURNOUT_X = -17
local BURNOUT_MAX_TIME = 5.5

type AppScreen = "MAIN_MENU" | "PLAY_MENU" | "STORY" | "RACEHUB" | "PVP" | "GARAGE" | "SHOP"

local screen: AppScreen = "MAIN_MENU"
local raceLaunchScreen: AppScreen = "RACEHUB"
local mode: "MENU" | "GARAGE" | "SHOP" | "DYNO" | "BURNOUT" | "STAGING" | "RACING" | "FINISHED" | "REPLAY" | "SPECTATE" = "MENU"
local profile: any = GameConfig.CreateDefaultProfile()
local stats = CarPhysics.ComputeStats(profile)
local activeTrack: any = GameConfig.GetTrackById("alpine_highway")
local activeTournament: any = nil
local activeStorySeries: any = nil
local pendingPostDialogue: { lines: any, subtitle: string }? = nil
local pendingTestDriveOfferCarId: string? = nil
local liveRetState: any = nil
local liveMonState: any = nil

-- Pure 2D Pixel World Renderer (DisplayOrder = 0)
local world2D = PixelWorld2D.Create(playerGui)
local playerSprite: PixelCar2D.CarSprite2D? = nil
local aiSprite: PixelCar2D.CarSprite2D? = nil

-- Input state
local keyGas = false
local uiGas = false
local padGas = 0.0
local keyNos = false
local uiNos = false
local padNosL2 = false
local padNosBtn = false
local lastGarageTriggerTime = 0

-- 2D Side-Scrolling Camera State (in feet along the drag strip)
local camWorldX = 0.0
local camShake = 0.0

-- Race runtime state
local raceSession = {
	RaceMode = "STANDARD" :: "STANDARD" | "QUICK_RACE" | "TOURNAMENT" | "STORY" | "TEST_DRIVE" | "PVP" | "GHOST",
	GhostData = nil :: any,
	TestDriveCarId = nil :: string?,
	StoryEvent = nil :: any,
	StorySeries = nil :: any,
	LastStoryCompleted = false,
	Track = GameConfig.GetTrackById("alpine_highway"),
	Opponent = GameConfig.OPPONENTS[1],
	AIPlan = nil :: CarPhysics.AIRacePlan?,
	DistanceName = "1/4 Mile",
	TargetDistFt = 1320,
	IsAuto = false,
	BurnoutTimer = 0,
	BurnoutCarX = BURNOUT_X,
	StageTimer = 0,
	GreenTime = 0,
	ElapsedTime = 0,
	Launched = false,
	ReactionTime = 0,
	SixtyFtTime = 0,
	TrapMPH = 0,
	PerfectShifts = 0,
	FalseStart = false,
	OpponentET = 13.6,
	PlayerFinishET = 0,
	PlayerWheelAngle = 0,
	AIWheelAngle = 0,
	AIDistFt = 0,
	AISpeedFtSec = 0,
	AINosActive = false,
	AIWheelspin = 0,
	BackfireTimer = 0,
	ShiftFlashTimer = 0,
	WeatherOverride = "Default" :: string?,
	PitchDeg = 0,
	LastTreeStage = 0,
	ReplaySamples = {} :: { any },
	LastReplaySampleT = -1,
	Sim = CarPhysics.CreateSimState(stats),
}

local savedTournamentReplays: { any } = {}
local replayState = {
	Active = false,
	Replay = nil :: any,
	Time = 0,
	Duration = 10,
	TargetDistFt = 1320,
	PlayerWheelAngle = 0,
	AIWheelAngle = 0,
	Gui = nil :: ScreenGui?,
	TitleLbl = nil :: TextLabel?,
	MetaLbl = nil :: TextLabel?,
}

local spectateState = {
	Active = false,
	MatchId = "",
	TargetDistFt = 1320,
	Focus = "LEADER" :: "LEADER" | "A" | "B",
	TreeStartTime = 0,
	GreenTime = 0,
	A = { Dist = -17, TargetDist = -17, Speed = 0, Pitch = 0, Spin = 0, Nos = false, Backfire = false, Braking = false, Wheel = 0, Name = "Lane A", LastAt = 0 },
	B = { Dist = -17, TargetDist = -17, Speed = 0, Pitch = 0, Spin = 0, Nos = false, Backfire = false, Braking = false, Wheel = 0, Name = "Lane B", LastAt = 0 },
	Gui = nil :: ScreenGui?,
	TitleLbl = nil :: TextLabel?,
	MetaLbl = nil :: TextLabel?,
	FocusBtn = nil :: TextButton?,
}

-- Dyno runtime state
local dynoTimer = 0
local dynoWheelAngle = 0
local dynoPeaked = false

local raceHud: any = nil
local garageUi: any = nil
local mainMenuUi: any = nil
local topBarUi: any = nil
local dialogueUi: any = nil
local liveOpsUi: any = nil
local pvpUi: any = nil
local devProfilerUi: any = nil

-- Active Online PvP Match Runtime State
local pvpMatch = {
	Active = false,
	MatchId = "",
	Mode = "QUICK_PLAY",
	IsPracticeBot = false,
	Wager = 0,
	OpponentUserId = 0,
	OpponentName = "",
	OpponentELO = 1000,
	OpponentRankName = "",
	BurnoutEndTime = 0,
	TreeStartTime = 0,
	GreenTime = 0,
	LocalStagedSent = false,
	LocalFinishSent = false,
	RemoteTargetDist = BURNOUT_X,
	RemoteSpeed = 0,
	RemotePitch = 0,
	RemoteSpin = 0,
	RemoteNos = false,
	RemoteBackfire = false,
	RemoteBraking = true,
	LastTelemetrySent = 0,
	LastPacketAt = 0,
}

local lastPvPResult: any = nil
local inPvPQueue = false

---------------------------------------------------------------------
-- CAR SPAWNING / VISUAL REFRESH (PURE 2D PIXEL SPRITES)
---------------------------------------------------------------------
local function rebuildPlayerCar(overrideCarId: string?)
	if overrideCarId then
		local carDef = GameConfig.GetCarById(overrideCarId)
		local defSlot = GameConfig.CreateDefaultCarSlot(overrideCarId)
		local tempProfile = {
			SelectedCar = overrideCarId,
			GarageSlots = { [overrideCarId] = defSlot },
		}
		stats = CarPhysics.ComputeStats(tempProfile, overrideCarId)
		SoundController.SetCarProfile(carDef.Style, "eng_0", stats.MaxPSI, carDef.SoundProfile, stats.ExhaustPitchMod)
		world2D.SetPlayerSmokeColor(defSlot.Cosmetics.SmokeColor)
		playerSprite = world2D.SetPlayerCar({
			CarId = overrideCarId,
			Paint = defSlot.Cosmetics.Paint,
			RimColor = defSlot.Cosmetics.RimColor,
			Spoiler = defSlot.Cosmetics.Spoiler,
			RideHeight = defSlot.Cosmetics.RideHeight,
			Livery = defSlot.Cosmetics.Livery,
			UnderglowEnabled = defSlot.Cosmetics.UnderglowEnabled,
			UnderglowColor = defSlot.Cosmetics.UnderglowColor,
			TireLettering = defSlot.Cosmetics.TireLettering,
			FlameColor = defSlot.Cosmetics.FlameColor,
			ExhaustFlameScale = stats.ExhaustFlameScale,
			TurboVisual = stats.TurboVisual,
			TireVisual = stats.TireVisual,
		})
		return
	end

	stats = CarPhysics.ComputeStats(profile)
	local carDef = GameConfig.GetCarById(profile.SelectedCar)
	local slot = GameConfig.GetCarSlot(profile)
	SoundController.SetCarProfile(carDef.Style, slot.Equipped.Engine, stats.MaxPSI, carDef.SoundProfile, stats.ExhaustPitchMod)
	world2D.SetPlayerSmokeColor(slot.Cosmetics.SmokeColor)
	playerSprite = world2D.SetPlayerCar({
		CarId = profile.SelectedCar,
		Paint = slot.Cosmetics.Paint,
		RimColor = slot.Cosmetics.RimColor,
		Spoiler = slot.Cosmetics.Spoiler,
		RideHeight = slot.Cosmetics.RideHeight,
		Livery = slot.Cosmetics.Livery,
		UnderglowEnabled = slot.Cosmetics.UnderglowEnabled,
		UnderglowColor = slot.Cosmetics.UnderglowColor,
		TireLettering = slot.Cosmetics.TireLettering,
		FlameColor = slot.Cosmetics.FlameColor,
		ExhaustFlameScale = stats.ExhaustFlameScale,
		TurboVisual = stats.TurboVisual,
		TireVisual = stats.TireVisual,
	})
end

local function spawnAICar(opp: any)
	aiSprite = world2D.SetAICar({
		CarId = opp.CarId,
		Paint = opp.Paint,
		RimColor = opp.RimColor,
		Spoiler = opp.Spoiler,
		RideHeight = -0.18,
		Livery = opp.Livery or "none",
		UnderglowEnabled = opp.UnderglowEnabled == true,
		UnderglowColor = opp.UnderglowColor,
		TireLettering = opp.TireLettering or "none",
		TurboVisual = opp.TurboVisual or (if opp.Id == "boss" or opp.Id == "dragking" then "Blower" else "Intercooler"),
		TireVisual = opp.TireVisual or (if opp.Id == "boss" then "ProSlick" else "Slick"),
		ExhaustFlameScale = if (opp.Rating or 150) >= 600 then 1.65 elseif (opp.Rating or 150) >= 300 then 1.35 else 1.1,
	})
end

---------------------------------------------------------------------
-- SCREEN & MODE TRANSITIONS
---------------------------------------------------------------------
local function syncProfileToUI()
	if profile and profile.Settings then
		InputResponsive.ApplySettings(profile.Settings)
	end
	if devProfilerUi and profile then
		devProfilerUi.SetAuthorized(profile.IsAdmin == true)
	end
	if garageUi then
		garageUi.UpdateProfile(profile)
	end
	if topBarUi then
		topBarUi.UpdateProfile(profile)
	end
	if liveOpsUi then
		liveOpsUi.UpdateState(profile, liveRetState, liveMonState)
	end
	if mainMenuUi and liveRetState then
		local starterAvail = if liveMonState then (liveMonState.StarterPackAvailable == true) else false
		mainMenuUi.SetLiveOpsBadges(
			liveRetState.ReadyRewardsCount or 0,
			liveRetState.ReadySeasonCount or 0,
			starterAvail
		)
	end
end

local function refreshLiveOpsState()
	task.spawn(function()
		local ok, res = pcall(function()
			return GetLiveOpsState:InvokeServer()
		end)
		if ok and res and res.Success then
			liveRetState = res.Retention
			liveMonState = res.Monetization
			syncProfileToUI()
		end
	end)
end

local function enterScreen(target: AppScreen, initialTab: string?)
	screen = target
	keyGas = false
	uiGas = false
	padGas = 0.0
	keyNos = false
	uiNos = false
	padNosL2 = false
	padNosBtn = false
	dynoTimer = 0
	InputResponsive.StopHaptics()

	raceHud.SetVisible(false)
	if pvpUi then
		pvpUi.SetVisible(target == "PVP", if target == "PVP" then (initialTab :: any) else nil)
		pvpUi.SetBannerAllowed(true)
	end
	if liveOpsUi then
		liveOpsUi.SetHudVisible(target == "MAIN_MENU" or target == "GARAGE" or target == "SHOP")
	end
	if topBarUi then
		topBarUi.SetVisible(true)
		topBarUi.UpdateProfile(profile)
		topBarUi.Reveal()
	end

	if target == "MAIN_MENU" or target == "PLAY_MENU" or target == "STORY" or target == "RACEHUB" or target == "PVP" then
		mode = "MENU"
		if world2D.GetMode() ~= "MENU" then
			world2D.StartMenuAttract()
		end
		if target == "MAIN_MENU" then
			garageUi.SetVisible(false)
			mainMenuUi.SetView("MAIN")
		elseif target == "PLAY_MENU" then
			garageUi.SetVisible(false)
			mainMenuUi.SetView("PLAY")
		elseif target == "PVP" then
			garageUi.SetVisible(false)
			mainMenuUi.SetView("HIDDEN")
		else
			mainMenuUi.SetView("HIDDEN")
			garageUi.ShowScene(target :: any, initialTab)
		end
	elseif target == "GARAGE" then
		mode = "GARAGE"
		world2D.StopMenuAttract()
		mainMenuUi.SetView("HIDDEN")
		aiSprite = world2D.SetAICar(nil)
		world2D.SetMode("GARAGE")
		rebuildPlayerCar()
		if playerSprite then
			playerSprite:SetEffects(0, false, false, false, false)
			playerSprite:SetPose(0, 0, 0)
		end
		garageUi.ShowScene("GARAGE", initialTab)
		garageUi.SetDynoDisplay(false)
		garageUi.UpdateProfile(profile)
	elseif target == "SHOP" then
		mode = "SHOP"
		world2D.StopMenuAttract()
		mainMenuUi.SetView("HIDDEN")
		aiSprite = world2D.SetAICar(nil)
		world2D.SetMode("SHOP")
		rebuildPlayerCar()
		if playerSprite then
			playerSprite:SetEffects(0, false, false, false, false)
			playerSprite:SetPose(0, 0, 0)
		end
		garageUi.ShowScene("SHOP", initialTab or "DEALERSHIP")
		garageUi.UpdateProfile(profile)
	end
end

local function startDynoRun()
	if mode ~= "GARAGE" then
		return
	end
	mode = "DYNO"
	dynoTimer = 0
	dynoWheelAngle = 0
	dynoPeaked = false
	garageUi.SetDynoDisplay(true, "DYNO PULL IN PROGRESS...", "SPOOLING ROLLERS...")
end

local function stageFromBurnout()
	if mode ~= "BURNOUT" then
		return
	end
	local sim = raceSession.Sim
	sim.LaunchGripBonus = CarPhysics.ComputeBurnoutGripBonus(sim.TireTemp)
	sim.Gear = 0
	sim.DistanceFt = 0
	sim.SpeedFtSec = 0
	raceSession.StageTimer = 0
	raceSession.LastTreeStage = 0
	mode = "STAGING"

	raceHud.SetBurnoutVisible(false)
	raceHud.SetTreeVisible(true)
	raceHud.SetTreeState(0, false, false)
	world2D.SetTreeState(0, false, false)

	local bonusPct = math.floor((sim.LaunchGripBonus - 1) * 100 + 0.5)
	if raceSession.RaceMode == "PVP" and pvpMatch.Active then
		if not pvpMatch.LocalStagedSent then
			pvpMatch.LocalStagedSent = true
			PvPClientAction:FireServer("STAGE_READY", { MatchId = pvpMatch.MatchId })
		end
		if pvpMatch.TreeStartTime <= 0 then
			raceHud.ShowCallout(
				string.format("STAGED (+%d%% GRIP) — WAITING FOR OPPONENT TO STAGE...", bonusPct),
				Color3.fromRGB(115, 220, 255)
			)
		else
			raceHud.ShowCallout(
				string.format("STAGED (+%d%% GRIP) — WATCH THE SYNCED TREE!", bonusPct),
				Color3.fromRGB(255, 230, 105)
			)
		end
	else
		local st = InputResponsive.GetState()
		local gasHint = if st.InputMode == "Touch" then "HOLD GAS" else ("HOLD [" .. InputResponsive.GetGlyph("GAS", st) .. "]")
		local shiftHint = if st.InputMode == "Touch" then "TAP SHIFT+" else ("TAP [" .. InputResponsive.GetGlyph("SHIFT_UP", st) .. "]")
		if raceSession.IsAuto then
			raceHud.ShowCallout(
				string.format("STAGED (+%d%% GRIP) — %s, AUTO LAUNCH ON GREEN!", bonusPct, gasHint),
				Color3.fromRGB(255, 230, 105)
			)
		else
			raceHud.ShowCallout(
				string.format("STAGED (+%d%% GRIP) — %s, %s ON GREEN!", bonusPct, gasHint, shiftHint),
				Color3.fromRGB(255, 230, 105)
			)
		end
	end

	if playerSprite then
		playerSprite:SetEffects(0, false, false, true, world2D.IsNightBiome())
		playerSprite:SetPose(0, 0, 0)
	end
end

local function loadTrackBiome(trackId: string, weatherOverride: string?)
	local ov = weatherOverride or "Default"
	activeTrack = world2D.LoadTrack(trackId, ov)
end

local function buildStoryObjectiveText(ev: any, series: any?): string?
	if not ev then
		return nil
	end
	if ev.Type == "BOSS_BO3" then
		local pw = if series then (series.PlayerWins or 0) else 0
		local bw = if series then (series.BossWins or 0) else 0
		return string.format("BOSS BO3 SERIES: YOU %d - %d BOSS (FIRST TO 2)", pw, bw)
	elseif ev.Challenge and ev.Challenge.Label then
		return "OBJECTIVE: " .. ev.Challenge.Label
	end
	return "STORY SHOWDOWN: BEAT " .. string.upper(GameConfig.GetOpponentById(ev.OpponentId).Name)
end

local function startRaceWithOpponent(
	opp: any,
	trackId: string,
	distanceName: string,
	isAuto: boolean,
	raceMode: ("STANDARD" | "QUICK_RACE" | "TOURNAMENT" | "STORY" | "TEST_DRIVE" | "GHOST"),
	storyEvent: any?,
	storySeries: any?,
	testDriveCarId: string?,
	weatherOverride: string?,
	ghostData: any?
)
	local effWeather = if (raceMode == "STANDARD" or raceMode == "QUICK_RACE") then (weatherOverride or "Default") else "Default"
	loadTrackBiome(trackId, effWeather)
	local validDist = if GameConfig.TrackSupportsDistance(activeTrack.Id, distanceName)
		then distanceName
		else GameConfig.GetTrackDefaultDistance(activeTrack.Id)
	local distFt = GameConfig.TRACK.DISTANCES[validDist] or 1320

	if raceMode == "TEST_DRIVE" and testDriveCarId then
		local defSlot = GameConfig.CreateDefaultCarSlot(testDriveCarId)
		stats = CarPhysics.ComputeStats({ SelectedCar = testDriveCarId, GarageSlots = { [testDriveCarId] = defSlot } }, testDriveCarId)
	else
		stats = CarPhysics.ComputeStats(profile)
	end
	local aiPlan = CarPhysics.CreateAIRacePlan(opp, validDist, activeTrack)

	raceSession.RaceMode = raceMode
	raceSession.GhostData = ghostData
	raceSession.TestDriveCarId = testDriveCarId
	raceSession.StoryEvent = storyEvent
	raceSession.StorySeries = storySeries
	raceSession.LastStoryCompleted = false
	raceSession.Track = activeTrack
	raceSession.Opponent = opp
	raceSession.AIPlan = aiPlan
	raceSession.DistanceName = validDist
	raceSession.TargetDistFt = distFt
	raceSession.IsAuto = isAuto
	raceSession.BurnoutTimer = 0
	raceSession.BurnoutCarX = BURNOUT_X
	raceSession.StageTimer = 0
	raceSession.GreenTime = 0
	raceSession.ElapsedTime = 0
	raceSession.Launched = false
	raceSession.ReactionTime = 0
	raceSession.SixtyFtTime = 0
	raceSession.TrapMPH = 0
	raceSession.PerfectShifts = 0
	raceSession.FalseStart = false
	raceSession.PlayerFinishET = 0
	raceSession.PlayerWheelAngle = 0
	raceSession.AIWheelAngle = 0
	raceSession.AIDistFt = 0
	raceSession.AISpeedFtSec = 0
	raceSession.AINosActive = false
	raceSession.AIWheelspin = 0
	raceSession.BackfireTimer = 0
	raceSession.ShiftFlashTimer = 0
	raceSession.WeatherOverride = effWeather
	raceSession.PitchDeg = 0
	raceSession.LastTreeStage = 0
	raceSession.ReplaySamples = {}
	raceSession.LastReplaySampleT = -1
	raceSession.OpponentET = if ghostData and tonumber(ghostData.ET) then tonumber(ghostData.ET) else aiPlan.FinishET
	raceSession.Sim = CarPhysics.CreateSimState(stats)

	mode = "BURNOUT"
	raceLaunchScreen = if raceMode == "STORY" then "STORY" elseif raceMode == "TEST_DRIVE" then "SHOP" else "RACEHUB"
	keyGas = false
	uiGas = false
	padGas = 0.0
	keyNos = false
	uiNos = false
	padNosL2 = false
	padNosBtn = false
	GuiService.SelectedObject = nil

	world2D.StopMenuAttract()
	mainMenuUi.SetView("HIDDEN")
	garageUi.SetVisible(false)
	if inPvPQueue then
		inPvPQueue = false
		task.spawn(function()
			pcall(function()
				PvPLeaveQueue:InvokeServer()
			end)
		end)
	end
	if pvpUi then
		pvpUi.SetVisible(false)
		pvpUi.SetBannerAllowed(false)
	end
	if liveOpsUi then
		liveOpsUi.SetHudVisible(false)
		liveOpsUi.CloseModal()
	end
	if topBarUi then
		topBarUi.SetVisible(false)
	end
	raceHud.SetVisible(true)
	local headerTag = activeTrack.ShortName or activeTrack.Name
	if raceMode == "TEST_DRIVE" and testDriveCarId then
		local tdCar = GameConfig.GetCarById(testDriveCarId)
		headerTag = "TEST DRIVE • " .. string.upper(tdCar.Name)
	elseif raceMode == "TOURNAMENT" and activeTournament then
		local stageLbl = activeTournament.ActiveStageLabel or "CUP"
		headerTag = stageLbl .. " • " .. headerTag
	elseif raceMode == "QUICK_RACE" then
		headerTag = "MATCH • " .. headerTag
	elseif raceMode == "GHOST" and ghostData then
		headerTag = "VS GHOST (" .. string.format("%.2fs", tonumber(ghostData.ET) or 0) .. ") • " .. headerTag
	elseif raceMode == "STORY" and storyEvent then
		headerTag = "STORY • " .. headerTag
	end
	raceHud.ConfigureRace(validDist, isAuto, stats.NosDuration > 0, headerTag)
	if raceMode == "STORY" and storyEvent then
		raceHud.SetObjective(buildStoryObjectiveText(storyEvent, storySeries), Color3.fromRGB(255, 225, 90))
	elseif raceMode == "TEST_DRIVE" and testDriveCarId then
		raceHud.SetObjective("FREE 1-RUN TEST DRIVE — FEEL THE POWER!", Color3.fromRGB(115, 230, 255))
	end
	raceHud.SetBurnoutVisible(true)
	raceHud.UpdateBurnout(raceSession.Sim.TireTemp, BURNOUT_MAX_TIME)
	local st = InputResponsive.GetState()
	local burnHint = if st.InputMode == "Touch"
		then "HOLD GAS FOR BURNOUT, TAP STAGE!"
		else string.format("HOLD [%s] FOR BURNOUT, [%s] TO STAGE!", InputResponsive.GetGlyph("GAS", st), InputResponsive.GetGlyph("STAGE", st))
	raceHud.ShowCallout(
		string.format("VS %s — %s", string.upper(opp.Name), burnHint),
		Color3.fromRGB(255, 200, 75)
	)

	world2D.SetMode("RACE")
	world2D.SetTreeState(0, false, false)

	-- Rebuild player car (using Test Drive car override when in TEST_DRIVE mode!)
	rebuildPlayerCar(if raceMode == "TEST_DRIVE" then testDriveCarId else nil)
	if playerSprite then
		playerSprite:SetEffects(0, false, false, true, world2D.IsNightBiome())
		playerSprite:SetPose(0, 0, 0)
	end
	spawnAICar(opp)
	if raceMode == "GHOST" then
		if ghostData and type(ghostData.Visual) == "table" then
			aiSprite = world2D.SetAICar(ghostData.Visual)
		end
		world2D.SetAICarGhostMode(true)
	end

	camWorldX = BURNOUT_X
end

local function leaveSpectateAndReturn()
	if not spectateState.Active then
		return
	end
	spectateState.Active = false
	spectateState.MatchId = ""
	if spectateState.Gui then
		spectateState.Gui.Enabled = false
	end
	task.spawn(function()
		pcall(function()
			PvPLeaveSpectate:InvokeServer()
		end)
	end)
	SoundController.UpdatePlayerEngine(900, 900, 7000, 0, "GARAGE", false, 0, false, 0.016)
	SoundController.UpdateAIEngine(false, 0, 999, 0.016)
	mode = "MENU"
	rebuildPlayerCar(nil)
	world2D.SetMode("MENU")
	if topBarUi then
		topBarUi.SetVisible(true)
	end
	if pvpUi then
		pvpUi.SetVisible(true, "SPECTATE")
	end
end

local function ensureSpectateOverlay()
	if spectateState.Gui then
		return
	end
	local sGui = Instance.new("ScreenGui")
	sGui.Name = "LiveSpectateOverlay"
	sGui.ResetOnSpawn = false
	sGui.DisplayOrder = 23
	sGui.Enabled = false
	sGui.Parent = playerGui

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Size = UDim2.new(0, 560, 0, 62)
	bar.Position = UDim2.new(0.5, 0, 0, 12)
	bar.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
	bar.BackgroundTransparency = 0.08
	bar.Parent = sGui
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(92, 188, 255)
	st.Thickness = 2
	st.Parent = bar

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -240, 0, 24)
	title.Position = UDim2.fromOffset(12, 6)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.TextColor3 = Color3.fromRGB(125, 225, 255)
	title.TextSize = 14
	title.Parent = bar

	local meta = Instance.new("TextLabel")
	meta.Size = UDim2.new(1, -240, 0, 22)
	meta.Position = UDim2.fromOffset(12, 32)
	meta.BackgroundTransparency = 1
	meta.Font = Enum.Font.Code
	meta.TextXAlignment = Enum.TextXAlignment.Left
	meta.TextTruncate = Enum.TextTruncate.AtEnd
	meta.TextColor3 = Color3.fromRGB(220, 232, 250)
	meta.TextSize = 11
	meta.Parent = bar

	local focusBtn = Instance.new("TextButton")
	focusBtn.AnchorPoint = Vector2.new(1, 0.5)
	focusBtn.Size = UDim2.fromOffset(108, 44)
	focusBtn.Position = UDim2.new(1, -124, 0.5, 0)
	focusBtn.BackgroundColor3 = Color3.fromRGB(42, 68, 118)
	focusBtn.Font = Enum.Font.GothamBlack
	focusBtn.Text = "CAM: LEADER"
	focusBtn.TextColor3 = Color3.fromRGB(255, 230, 110)
	focusBtn.TextSize = 11
	focusBtn.Parent = bar
	focusBtn.Activated:Connect(function()
		if spectateState.Focus == "LEADER" then
			spectateState.Focus = "A"
		elseif spectateState.Focus == "A" then
			spectateState.Focus = "B"
		else
			spectateState.Focus = "LEADER"
		end
		focusBtn.Text = "CAM: " .. spectateState.Focus
	end)

	local leaveBtn = Instance.new("TextButton")
	leaveBtn.AnchorPoint = Vector2.new(1, 0.5)
	leaveBtn.Size = UDim2.fromOffset(108, 44)
	leaveBtn.Position = UDim2.new(1, -8, 0.5, 0)
	leaveBtn.BackgroundColor3 = Color3.fromRGB(190, 54, 64)
	leaveBtn.Font = Enum.Font.GothamBlack
	leaveBtn.Text = "LEAVE"
	leaveBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	leaveBtn.TextSize = 12
	leaveBtn.Parent = bar
	leaveBtn.Activated:Connect(leaveSpectateAndReturn)

	spectateState.Gui = sGui
	spectateState.TitleLbl = title
	spectateState.MetaLbl = meta
	spectateState.FocusBtn = focusBtn
end

local function enterSpectateMode(matchData: any)
	if type(matchData) ~= "table" then
		return
	end
	ensureSpectateOverlay()
	loadTrackBiome(tostring(matchData.TrackId or "pro_dragway"), "Default")

	spectateState.Active = true
	spectateState.MatchId = tostring(matchData.MatchId or "")
	spectateState.TargetDistFt = tonumber(matchData.TargetDistFt) or 1320
	spectateState.Focus = "LEADER"
	spectateState.TreeStartTime = tonumber(matchData.TreeStartTime) or 0
	spectateState.GreenTime = tonumber(matchData.GreenTime) or 0
	local nowClk = os.clock()
	spectateState.A = { Dist = 0, TargetDist = 0, Speed = 0, Pitch = 0, Spin = 0, Nos = false, Backfire = false, Braking = false, Wheel = 0, Name = tostring(matchData.SlotA and matchData.SlotA.DisplayName or "Lane A"), LastAt = nowClk }
	spectateState.B = { Dist = 0, TargetDist = 0, Speed = 0, Pitch = 0, Spin = 0, Nos = false, Backfire = false, Braking = false, Wheel = 0, Name = tostring(matchData.SlotB and matchData.SlotB.DisplayName or "Lane B"), LastAt = nowClk }

	mode = "SPECTATE"
	world2D.StopMenuAttract()
	mainMenuUi.SetView("HIDDEN")
	garageUi.SetVisible(false)
	raceHud.SetVisible(false)
	if topBarUi then topBarUi.SetVisible(false) end
	if pvpUi then pvpUi.SetVisible(false) end
	if liveOpsUi then
		liveOpsUi.SetHudVisible(false)
		liveOpsUi.CloseModal()
	end

	world2D.SetMode("RACE")
	world2D.SetTreeState(0, false, false)
	if matchData.SlotA and type(matchData.SlotA.Visual) == "table" then
		playerSprite = world2D.SetPlayerCar(matchData.SlotA.Visual)
	end
	if matchData.SlotB and type(matchData.SlotB.Visual) == "table" then
		aiSprite = world2D.SetAICar(matchData.SlotB.Visual)
	end
	if spectateState.TitleLbl then
		spectateState.TitleLbl.Text = string.format("LIVE SPECTATE • %s vs %s", spectateState.A.Name, spectateState.B.Name)
	end
	if spectateState.MetaLbl then
		spectateState.MetaLbl.Text = string.format("%s • %s", tostring(matchData.DistanceName or "1/4 Mile"), tostring(matchData.Phase or "LIVE"))
	end
	if spectateState.FocusBtn then
		spectateState.FocusBtn.Text = "CAM: LEADER"
	end
	if spectateState.Gui then
		spectateState.Gui.Enabled = true
	end
	camWorldX = 0
end

local function startGhostRace(ghostId: string, isAuto: boolean)
	task.spawn(function()
		local ok, res = pcall(function()
			return GetGhostPayload:InvokeServer(ghostId)
		end)
		if not ok or not res or not res.Success or not res.Ghost then
			garageUi.ShowToast((res and res.Message) or "Ghost data unavailable.", true)
			return
		end
		local g = res.Ghost
		local ghostOpp = {
			Id = "rookie",
			Name = "[GHOST] " .. tostring(g.DisplayName or "Racer"),
			CarId = tostring(g.CarId or "civic_eg"),
			Rating = tonumber(g.Rating) or 150,
			TargetQuarterET = tonumber(g.ET) or 12.0,
			Reward = 1500,
			Color = { 85, 220, 255 },
		}
		startRaceWithOpponent(ghostOpp, tostring(g.TrackId or "alpine_highway"), tostring(g.DistanceName or "1/4 Mile"), isAuto, "GHOST", nil, nil, nil, "Default", g)
	end)
end

local function startRace(opponentId: string, trackId: string, distanceName: string, isAuto: boolean, weatherOverride: string?)
	local opp = GameConfig.GetOpponentById(opponentId)
	startRaceWithOpponent(opp, trackId, distanceName, isAuto, "STANDARD", nil, nil, nil, weatherOverride)
end

local function startQuickRace(trackId: string, distanceName: string, isAuto: boolean, weatherOverride: string?)
	stats = CarPhysics.ComputeStats(profile)
	local matchedOpp = CarPhysics.GenerateQuickRaceOpponent(stats)
	startRaceWithOpponent(matchedOpp, trackId, distanceName, isAuto, "QUICK_RACE", nil, nil, nil, weatherOverride)
end

local function startStoryEvent(eventId: string, isAuto: boolean, skipPreDialogue: boolean?)
	if inPvPQueue then
		inPvPQueue = false
		task.spawn(function()
			pcall(function()
				PvPLeaveQueue:InvokeServer()
			end)
		end)
	end
	task.spawn(function()
		local ok, res = pcall(function()
			return StartStoryEvent:InvokeServer(eventId)
		end)
		if not ok or not res or not res.Success then
			garageUi.ShowToast((res and res.Message) or "Cannot start story event.", true)
			return
		end

		local ev = GameConfig.FindStoryEventById(eventId)
		if not ev then
			return
		end
		activeStorySeries = res.Series
		garageUi.SetStorySeriesState(activeStorySeries)
		loadTrackBiome(ev.TrackId)
		local opp = GameConfig.GetOpponentById(ev.OpponentId)

		local shouldShowPre = (not skipPreDialogue)
			and ((ev.PreDialogue and #ev.PreDialogue > 0) or res.PendingChoice ~= nil)
			and (not res.Series or (res.Series.GameNum or 1) <= 1)

		if shouldShowPre then
			mainMenuUi.SetView("HIDDEN")
			garageUi.SetVisible(false)
			if topBarUi then
				topBarUi.SetVisible(false)
			end
			dialogueUi.Show(ev.PreDialogue, ev.Name, function()
				startRaceWithOpponent(opp, ev.TrackId, ev.DistanceName, isAuto, "STORY", ev, res.Series)
			end, {
				AllowSkip = res.AlreadySeenCutscene == true,
				AlreadySeen = res.AlreadySeenCutscene == true,
				Choice = res.PendingChoice,
				OnSelectChoice = function(choiceId: string, optionId: string, done: (string?) -> ())
					task.spawn(function()
						local cOk, cRes = pcall(function()
							return SubmitStoryChoice:InvokeServer(choiceId, optionId)
						end)
						if cOk and cRes and cRes.Success then
							if cRes.Profile then
								profile = cRes.Profile
								syncProfileToUI()
							end
							if cRes.UnlockedCollectible then
								SoundController.PlayCashRegister()
							end
							done(cRes.FollowUpLine)
						else
							done(nil)
						end
					end)
				end,
			})
		else
			startRaceWithOpponent(opp, ev.TrackId, ev.DistanceName, isAuto, "STORY", ev, res.Series)
		end
	end)
end

local function stopReplayAndReturn()
	if not replayState.Active then
		return
	end
	replayState.Active = false
	replayState.Replay = nil
	if replayState.Gui then
		replayState.Gui.Enabled = false
	end
	SoundController.UpdatePlayerEngine(900, 900, 7000, 0, "GARAGE", false, 0, false, 0.016)
	SoundController.UpdateAIEngine(false, 0, 999, 0.016)
	mode = "GARAGE"
	rebuildPlayerCar(nil)
	world2D.SetMode("GARAGE")
	if topBarUi then
		topBarUi.SetVisible(true)
	end
	garageUi.SetVisible(true)
	garageUi.OpenTab("RACE")
end

local function ensureReplayOverlay()
	if replayState.Gui then
		return
	end
	local rGui = Instance.new("ScreenGui")
	rGui.Name = "FinalsReplayOverlay"
	rGui.ResetOnSpawn = false
	rGui.DisplayOrder = 22
	rGui.Enabled = false
	rGui.Parent = playerGui

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Size = UDim2.new(0, 520, 0, 56)
	bar.Position = UDim2.new(0.5, 0, 0, 12)
	bar.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	bar.BackgroundTransparency = 0.08
	bar.Parent = rGui
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(245, 195, 55)
	st.Thickness = 2
	st.Parent = bar

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -130, 0, 24)
	title.Position = UDim2.new(0, 12, 0, 6)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.TextColor3 = Color3.fromRGB(255, 224, 85)
	title.TextSize = 14
	title.Parent = bar

	local meta = Instance.new("TextLabel")
	meta.Size = UDim2.new(1, -130, 0, 20)
	meta.Position = UDim2.new(0, 12, 0, 30)
	meta.BackgroundTransparency = 1
	meta.Font = Enum.Font.Code
	meta.TextXAlignment = Enum.TextXAlignment.Left
	meta.TextTruncate = Enum.TextTruncate.AtEnd
	meta.TextColor3 = Color3.fromRGB(165, 215, 255)
	meta.TextSize = 11
	meta.Parent = bar

	local exitBtn = Instance.new("TextButton")
	exitBtn.AnchorPoint = Vector2.new(1, 0.5)
	exitBtn.Size = UDim2.new(0, 110, 0, 44)
	exitBtn.Position = UDim2.new(1, -8, 0.5, 0)
	exitBtn.BackgroundColor3 = Color3.fromRGB(195, 55, 65)
	exitBtn.Font = Enum.Font.GothamBlack
	exitBtn.Text = "EXIT REPLAY"
	exitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	exitBtn.TextSize = 12
	exitBtn.Parent = bar
	exitBtn.Activated:Connect(stopReplayAndReturn)

	replayState.Gui = rGui
	replayState.TitleLbl = title
	replayState.MetaLbl = meta
end

local function playTournamentReplay(replay: any)
	if type(replay) ~= "table" or type(replay.Samples) ~= "table" or #replay.Samples < 2 then
		garageUi.ShowToast("Replay data unavailable.", true)
		return
	end
	ensureReplayOverlay()
	local trkId = tostring(replay.TrackId or "pro_dragway")
	loadTrackBiome(trkId)
	local distName = tostring(replay.DistanceName or "1/4 Mile")
	local distFt = GameConfig.TRACK.DISTANCES[distName] or 1320

	replayState.Active = true
	replayState.Replay = replay
	replayState.Time = 0
	replayState.TargetDistFt = distFt
	replayState.Duration = math.max(2.0, tonumber(replay.Samples[#replay.Samples].t) or 10)
	replayState.PlayerWheelAngle = 0
	replayState.AIWheelAngle = 0

	mode = "REPLAY"
	world2D.StopMenuAttract()
	mainMenuUi.SetView("HIDDEN")
	garageUi.SetVisible(false)
	raceHud.SetVisible(false)
	if topBarUi then
		topBarUi.SetVisible(false)
	end
	if pvpUi then
		pvpUi.SetVisible(false)
	end
	if liveOpsUi then
		liveOpsUi.SetHudVisible(false)
		liveOpsUi.CloseModal()
	end

	world2D.SetMode("RACE")
	world2D.SetTreeState(4, true, false)
	rebuildPlayerCar(tostring(replay.PlayerCarId or profile.SelectedCar))
	spawnAICar({
		Id = "replay_opp",
		Name = tostring(replay.OpponentName or "Rival"),
		CarId = tostring(replay.OpponentCarId or "civic_eg"),
		Color = { 235, 90, 85 },
	})

	if replayState.TitleLbl then
		replayState.TitleLbl.Text = string.format(
			"REPLAY • %s (%s)",
			string.upper(tostring(replay.TournamentName or "FINALS")),
			if replay.Won then "WIN" else "LOSS"
		)
	end
	if replayState.MetaLbl then
		replayState.MetaLbl.Text = string.format(
			"YOU %.3fs vs %s %.3fs • %s",
			tonumber(replay.PlayerET) or 0,
			tostring(replay.OpponentName or "Rival"),
			tonumber(replay.OpponentET) or 0,
			distName
		)
	end
	if replayState.Gui then
		replayState.Gui.Enabled = true
	end
	camWorldX = 0
end

local function startTournamentHeat(isAuto: boolean)
	if not activeTournament or activeTournament.Status ~= "ACTIVE" then
		garageUi.ShowToast("No active tournament heat!", true)
		return
	end
	local oppData = activeTournament.ActivePlayerHeat and activeTournament.ActivePlayerHeat.Opponent
	if not oppData then
		-- Legacy fallback scan
		local roundList = activeTournament.Rounds and activeTournament.Rounds[activeTournament.CurrentRound]
		if roundList then
			for _, h in ipairs(roundList) do
				if h.IsPlayerHeat then
					oppData = if h.A and h.A.IsPlayer then h.B else h.A
					break
				end
			end
		end
	end
	if not oppData then
		garageUi.ShowToast("Bracket matchup not ready.", true)
		return
	end
	local opp = GameConfig.GetOpponentById(tostring(oppData.OpponentId or "rookie"))
	startRaceWithOpponent(opp, activeTournament.TrackId, activeTournament.DistanceName, isAuto, "TOURNAMENT")
end

local function startPvPMatch(payload: any)
	if type(payload) ~= "table" then
		return
	end
	if payload.Profile then
		profile = payload.Profile
		syncProfileToUI()
	end

	local trackId = tostring(payload.TrackId or "pro_dragway")
	loadTrackBiome(trackId)
	local distName = tostring(payload.DistanceName or "1/4 Mile")
	local distFt = tonumber(payload.TargetDistFt) or (GameConfig.TRACK.DISTANCES[distName] or 1320)
	local oppData = payload.Opponent or {}
	local isAuto = if pvpUi then pvpUi.GetTransmissionAuto() else false

	stats = CarPhysics.ComputeStats(profile)

	pvpMatch.Active = true
	pvpMatch.MatchId = tostring(payload.MatchId or "")
	pvpMatch.Mode = tostring(payload.Mode or "QUICK_PLAY")
	pvpMatch.IsPracticeBot = payload.IsPracticeBot == true
	pvpMatch.Wager = tonumber(payload.Wager) or 0
	pvpMatch.OpponentUserId = tonumber(oppData.UserId) or 0
	pvpMatch.OpponentName = tostring(oppData.DisplayName or "Online Rival")
	pvpMatch.OpponentELO = tonumber(oppData.ELO) or 1000
	pvpMatch.OpponentRankName = tostring(oppData.RankName or "RACER")
	pvpMatch.BurnoutEndTime = tonumber(payload.BurnoutEndTime) or (workspace:GetServerTimeNow() + 6.0)
	pvpMatch.TreeStartTime = 0
	pvpMatch.GreenTime = 0
	pvpMatch.LocalStagedSent = false
	pvpMatch.LocalFinishSent = false
	pvpMatch.RemoteTargetDist = BURNOUT_X
	pvpMatch.RemoteSpeed = 0
	pvpMatch.RemotePitch = 0
	pvpMatch.RemoteSpin = 0
	pvpMatch.RemoteNos = false
	pvpMatch.RemoteBackfire = false
	pvpMatch.RemoteBraking = true
	pvpMatch.LastTelemetrySent = 0
	pvpMatch.LastPacketAt = os.clock()

	raceSession.RaceMode = "PVP"
	raceSession.TestDriveCarId = nil
	raceSession.StoryEvent = nil
	raceSession.StorySeries = nil
	raceSession.LastStoryCompleted = false
	raceSession.Track = activeTrack
	raceSession.Opponent = {
		Id = "pvp_" .. tostring(pvpMatch.OpponentUserId),
		Name = pvpMatch.OpponentName,
	}
	raceSession.AIPlan = if pvpMatch.IsPracticeBot then payload.BotPlan else nil
	raceSession.DistanceName = distName
	raceSession.TargetDistFt = distFt
	raceSession.IsAuto = isAuto
	raceSession.BurnoutTimer = 0
	raceSession.BurnoutCarX = BURNOUT_X
	raceSession.StageTimer = 0
	raceSession.GreenTime = 0
	raceSession.ElapsedTime = 0
	raceSession.Launched = false
	raceSession.ReactionTime = 0
	raceSession.SixtyFtTime = 0
	raceSession.TrapMPH = 0
	raceSession.PerfectShifts = 0
	raceSession.FalseStart = false
	raceSession.PlayerFinishET = 0
	raceSession.PlayerWheelAngle = 0
	raceSession.AIWheelAngle = 0
	raceSession.AIDistFt = if pvpMatch.IsPracticeBot then 0 else BURNOUT_X
	raceSession.AISpeedFtSec = 0
	raceSession.AINosActive = false
	raceSession.AIWheelspin = 0
	raceSession.BackfireTimer = 0
	raceSession.ShiftFlashTimer = 0
	raceSession.WeatherOverride = effWeather
	raceSession.PitchDeg = 0
	raceSession.LastTreeStage = 0
	raceSession.OpponentET = if payload.BotPlan then payload.BotPlan.FinishET else 99.999
	raceSession.Sim = CarPhysics.CreateSimState(stats)

	mode = "BURNOUT"
	raceLaunchScreen = "PVP"
	keyGas = false
	uiGas = false
	padGas = 0.0
	keyNos = false
	uiNos = false
	padNosL2 = false
	padNosBtn = false
	GuiService.SelectedObject = nil

	world2D.StopMenuAttract()
	mainMenuUi.SetView("HIDDEN")
	garageUi.SetVisible(false)
	if pvpUi then
		pvpUi.ClearChallengeBanner(nil)
		pvpUi.SetVisible(false)
		pvpUi.SetBannerAllowed(false)
	end
	if liveOpsUi then
		liveOpsUi.SetHudVisible(false)
		liveOpsUi.CloseModal()
	end
	if topBarUi then
		topBarUi.SetVisible(false)
	end
	raceHud.SetVisible(true)

	local tagPrefix = if pvpMatch.IsPracticeBot
		then "PRACTICE PVP"
		elseif pvpMatch.Mode == "FRIEND_CHALLENGE" then "FRIEND PVP"
		else "ONLINE PVP"
	local headerTag = tagPrefix .. " • " .. (activeTrack.ShortName or activeTrack.Name)
	raceHud.ConfigureRace(distName, isAuto, stats.NosDuration > 0, headerTag)

	if pvpMatch.Wager > 0 then
		raceHud.SetObjective(
			string.format("VS %s (%d ELO) • WAGER POT: $%d!", string.upper(pvpMatch.OpponentName), pvpMatch.OpponentELO, pvpMatch.Wager * 2),
			Color3.fromRGB(108, 245, 162)
		)
	elseif pvpMatch.IsPracticeBot then
		raceHud.SetObjective(
			string.format("SOLO PRACTICE VS %s (NO ELO CHANGE)", string.upper(pvpMatch.OpponentName)),
			Color3.fromRGB(145, 210, 255)
		)
	else
		raceHud.SetObjective(
			string.format("VS %s (%d ELO • CLASS %s)", string.upper(pvpMatch.OpponentName), pvpMatch.OpponentELO, tostring(oppData.ClassLetter or "?")),
			Color3.fromRGB(115, 222, 255)
		)
	end

	raceHud.SetBurnoutVisible(true)
	local timeLeft = math.max(0, pvpMatch.BurnoutEndTime - workspace:GetServerTimeNow())
	raceHud.UpdateBurnout(raceSession.Sim.TireTemp, timeLeft)
	raceHud.ShowCallout(
		string.format("MATCH FOUND! VS %s — HEAT TIRES & STAGE!", string.upper(pvpMatch.OpponentName)),
		Color3.fromRGB(96, 220, 255)
	)

	world2D.SetMode("RACE")
	world2D.SetTreeState(0, false, false)

	rebuildPlayerCar(nil)
	if playerSprite then
		playerSprite:SetEffects(0, false, false, true, world2D.IsNightBiome())
		playerSprite:SetPose(0, 0, 0)
	end

	-- Spawn the real opponent's custom 2D pixel car in the top lane!
	local oppVis = oppData.Visual
	if type(oppVis) == "table" then
		aiSprite = world2D.SetAICar(oppVis)
	end

	camWorldX = BURNOUT_X
	SoundController.PlayMenuClick(false)
end

local function finishRace(falseStart: boolean)
	if mode == "REPLAY" then
		stopReplayAndReturn()
		return
	end
	if mode == "SPECTATE" then
		leaveSpectateAndReturn()
		return
	end
	if mode == "FINISHED" then
		return
	end
	mode = "FINISHED"
	raceSession.FalseStart = falseStart
	keyNos = false
	uiNos = false
	padNosL2 = false
	padNosBtn = false
	padGas = 0.0
	if falseStart then
		InputResponsive.PulseHaptic(0.85, 0.85, 0.28)
	else
		InputResponsive.StopHaptics()
	end

	local playerET = if falseStart then 99.999 else raceSession.PlayerFinishET
	if playerET <= 0 then
		playerET = raceSession.ElapsedTime
	end

	-- Online PvP: report finish / false start to PvPService and await authoritative MATCH_RESULT
	if raceSession.RaceMode == "PVP" and pvpMatch.Active then
		if not pvpMatch.LocalFinishSent then
			pvpMatch.LocalFinishSent = true
			if falseStart then
				raceHud.ShowCallout("FALSE START! WAITING FOR OFFICIAL RESULT...", Color3.fromRGB(255, 70, 80))
				PvPClientAction:FireServer("FALSE_START", { MatchId = pvpMatch.MatchId })
			else
				raceHud.ShowCallout(
					string.format("FINISH: %.3fs! WAITING FOR OPPONENT...", playerET),
					Color3.fromRGB(85, 250, 145)
				)
				PvPClientAction:FireServer("FINISH", {
					MatchId = pvpMatch.MatchId,
					PlayerET = playerET,
					ReactionTime = raceSession.ReactionTime,
					SixtyFt = raceSession.SixtyFtTime,
					TrapMPH = raceSession.TrapMPH,
					PerfectShifts = raceSession.PerfectShifts,
				})
			end
		end
		return
	end

	raceHud.ShowCallout(
		if falseStart then "FALSE START! JUMPED THE LIGHT!" else "FINISH!",
		if falseStart then Color3.fromRGB(255, 70, 80) else Color3.fromRGB(85, 250, 145)
	)

	-- Submit race result to server asynchronously and show time slip
	task.spawn(function()
		local ok, res = pcall(function()
			return SubmitRaceResult:InvokeServer({
				RaceMode = raceSession.RaceMode,
				TestDriveCarId = raceSession.TestDriveCarId,
				StoryEventId = if raceSession.StoryEvent then raceSession.StoryEvent.Id else nil,
				TrackId = raceSession.Track.Id,
				OpponentId = raceSession.Opponent.Id,
				DistanceName = raceSession.DistanceName,
				PlayerET = playerET,
				OpponentET = raceSession.OpponentET,
				ReactionTime = raceSession.ReactionTime,
				SixtyFt = raceSession.SixtyFtTime,
				TrapMPH = raceSession.TrapMPH,
				PerfectShifts = raceSession.PerfectShifts,
				FalseStart = falseStart,
				WeatherOverride = raceSession.WeatherOverride,
				ReplaySamples = if (raceSession.RaceMode == "TOURNAMENT" and activeTournament and activeTournament.ActiveBracketSide == "GRAND_FINALS")
					then raceSession.ReplaySamples
					else nil,
			})
		end)

		if ok and res and res.Success then
			-- Auto-submit clean solo runs to Community Ghosts (fire-and-forget; server validates via AntiCheat v2!)
			if not falseStart and not res.AntiCheatRejected and #raceSession.ReplaySamples >= 4
				and (raceSession.RaceMode == "STANDARD" or raceSession.RaceMode == "QUICK_RACE" or raceSession.RaceMode == "GHOST")
			then
				local ghostSamples = raceSession.ReplaySamples
				local gTrack = raceSession.Track.Id
				local gDist = raceSession.DistanceName
				local gWeather = raceSession.WeatherOverride
				local gET = playerET
				local gMPH = raceSession.TrapMPH
				local gRT = raceSession.ReactionTime
				local g60 = raceSession.SixtyFtTime
				task.spawn(function()
					pcall(function()
						SubmitGhostReplay:InvokeServer({
							TrackId = gTrack,
							DistanceName = gDist,
							WeatherOverride = gWeather,
							PlayerET = gET,
							TrapMPH = gMPH,
							ReactionTime = gRT,
							SixtyFt = g60,
							FalseStart = false,
							Samples = ghostSamples,
						})
					end)
				end)
			end
			profile = res.Profile
			if res.RetentionState then
				liveRetState = res.RetentionState
			end
			if res.MonetizationState then
				liveMonState = res.MonetizationState
			end
			syncProfileToUI()

			local tBanner: string? = nil
			local crateLabel: string? = nil
			local storyBonusLines: { string }? = nil
			local bonusLines: { string } = {}
			local primaryText = "RACE AGAIN"

			if res.IsTestDrive then
				tBanner = "TEST DRIVE COMPLETE!"
				primaryText = "BACK TO SHOP"
				pendingTestDriveOfferCarId = res.TestDriveCarId or raceSession.TestDriveCarId
			end

			if res.BonusBreakdown then
				local bb = res.BonusBreakdown
				local multTags = {}
				if (bb.WinStreakPct or 0) > 0 then
					table.insert(multTags, string.format("STREAK +%d%%", bb.WinStreakPct))
				end
				if (bb.FriendPct or 0) > 0 then
					table.insert(multTags, string.format("FRIEND +%d%%", bb.FriendPct))
				end
				if (bb.VipPct or 0) > 0 then
					table.insert(multTags, string.format("VIP +%d%%", bb.VipPct))
				end
				if bb.DoubleCash then
					table.insert(multTags, "2x PASS")
				end
				if bb.TimedBoost then
					table.insert(multTags, "2x BOOST")
				end
				if #multTags > 0 then
					table.insert(bonusLines, "MULTIPLIERS:    " .. table.concat(multTags, " • "))
				end
				if (bb.SeasonXP or 0) > 0 then
					table.insert(bonusLines, string.format("SEASON PASS:    +%d XP", bb.SeasonXP))
				end
				if bb.OnboardingBonus then
					table.insert(bonusLines, "ROOKIE BONUS:   +$2,500 + 1x FREE CRATE KEY!")
					SoundController.PlayCashRegister()
				end
			end

			if res.TournamentOutcome then
				local tout = res.TournamentOutcome
				activeTournament = tout.Tournament
				if tout.SavedReplay then
					table.insert(savedTournamentReplays, 1, tout.SavedReplay)
					while #savedTournamentReplays > 3 do
						table.remove(savedTournamentReplays)
					end
					garageUi.SetTournamentReplays(savedTournamentReplays)
				end
				garageUi.SetTournamentState(activeTournament, false)
				tBanner = tout.StatusMessage
				if tout.CrateReward then
					crateLabel = tout.CrateReward.Label
					SoundController.PlayCashRegister()
				end
				if activeTournament and activeTournament.Status == "ACTIVE" then
					primaryText = "VIEW BRACKET"
				else
					primaryText = "BRACKET RESULTS"
				end
			elseif res.StoryOutcome then
				local sout = res.StoryOutcome
				tBanner = sout.StatusBanner
				raceSession.LastStoryCompleted = sout.EventCompleted == true
				if sout.Series and not sout.Series.SeriesOver then
					activeStorySeries = sout.Series
					primaryText = "NEXT BO3 HEAT"
				else
					activeStorySeries = nil
					primaryText = if sout.EventCompleted then "STORY MAP" else "RETRY EVENT"
				end
				garageUi.SetStorySeriesState(activeStorySeries)

				local bLines: { string } = {}
				if sout.IsReplay and sout.EventCompleted then
					table.insert(bLines, "REPLAY CLEAR:   25% CASH (1-TIME LOOT CLAIMED)")
				end
				if (sout.RepGain or 0) > 0 then
					table.insert(bLines, string.format("REPUTATION:     +%d REP", sout.RepGain))
				end
				if type(sout.NewCollectibles) == "table" then
					for _, colName in ipairs(sout.NewCollectibles) do
						table.insert(bLines, "COLLECTIBLE:    ★ " .. string.upper(tostring(colName)))
						SoundController.PlayCashRegister()
					end
				end
				if sout.UnlockedTrackName then
					table.insert(bLines, "TRACK UNLOCKED: " .. string.upper(sout.UnlockedTrackName))
				end
				if sout.UnlockedChapterNum then
					table.insert(bLines, string.format("CHAPTER %d UNLOCKED!", sout.UnlockedChapterNum))
				end
				if sout.AwardedBossCarName then
					table.insert(bLines, "PINK-SLIP WON:  " .. string.upper(sout.AwardedBossCarName))
					SoundController.PlayCashRegister()
				end
				if #bLines > 0 then
					storyBonusLines = bLines
				end

				-- Queue post-race story dialogue on first completion!
				if sout.EventCompleted and sout.FirstClear and raceSession.StoryEvent and raceSession.StoryEvent.PostDialogue then
					pendingPostDialogue = {
						lines = raceSession.StoryEvent.PostDialogue,
						subtitle = raceSession.StoryEvent.Name,
					}
				end
			elseif raceSession.RaceMode == "QUICK_RACE" then
				primaryText = "NEXT MATCH"
			end

			if res.BonusBreakdown and (res.BonusBreakdown.FarmScalePct or 100) < 100 then
				table.insert(bonusLines, string.format("FARM TAPER:     %d%% (WEAKER RIVAL)", res.BonusBreakdown.FarmScalePct))
			end

			raceHud.ShowResults({
				Won = res.Won,
				FalseStart = falseStart,
				TrackName = raceSession.Track.Name,
				OpponentName = raceSession.Opponent.Name,
				DistanceName = raceSession.DistanceName,
				PlayerET = playerET,
				OpponentET = raceSession.OpponentET,
				ReactionTime = raceSession.ReactionTime,
				SixtyFt = raceSession.SixtyFtTime,
				TrapMPH = raceSession.TrapMPH,
				PerfectShifts = raceSession.PerfectShifts,
				Reward = res.Reward,
				ShiftBonus = res.ShiftBonus,
				JumpStartFine = res.JumpStartFine,
				AntiCheatRejected = res.AntiCheatRejected == true,
				NewRecord = res.NewRecord,
				TournamentBanner = tBanner,
				CrateLabel = crateLabel,
				StoryBonusLines = storyBonusLines,
				BonusLines = if #bonusLines > 0 then bonusLines else nil,
				PrimaryButtonText = primaryText,
			})
		else
			-- Fallback local slip if remote timed out
			local won = (not falseStart) and (playerET <= raceSession.OpponentET)
			raceHud.ShowResults({
				Won = won,
				FalseStart = falseStart,
				TrackName = raceSession.Track.Name,
				OpponentName = raceSession.Opponent.Name,
				DistanceName = raceSession.DistanceName,
				PlayerET = playerET,
				OpponentET = raceSession.OpponentET,
				ReactionTime = raceSession.ReactionTime,
				SixtyFt = raceSession.SixtyFtTime,
				TrapMPH = raceSession.TrapMPH,
				PerfectShifts = raceSession.PerfectShifts,
				Reward = 0,
				ShiftBonus = 0,
				NewRecord = false,
			})
		end
	end)
end

---------------------------------------------------------------------
-- SHIFTING ACTIONS
---------------------------------------------------------------------
local function doShiftUp()
	if mode == "BURNOUT" then
		stageFromBurnout()
		return
	end
	if mode == "STAGING" then
		-- In PvP, wait until the server-synced Christmas tree has actually started before penalizing a jump!
		if raceSession.RaceMode == "PVP" and pvpMatch.Active then
			if pvpMatch.TreeStartTime <= 0 or workspace:GetServerTimeNow() < pvpMatch.TreeStartTime then
				return
			end
		end
		-- Shifting out of Neutral before Green = False Start!
		if not raceSession.IsAuto then
			raceHud.SetTreeState(3, false, true)
			world2D.SetTreeState(3, false, true)
			SoundController.PlayTreeRed()
			finishRace(true)
		end
		return
	end

	if mode ~= "RACING" then
		return
	end

	local sim = raceSession.Sim
	if sim.Gear == 0 then
		-- Launch from Neutral -> 1st Gear!
		sim.Gear = 1
		raceSession.Launched = true
		raceSession.ReactionTime = math.max(0.001, raceSession.ElapsedTime)
		camShake = 0.65
		raceSession.BackfireTimer = 0.16
		SoundController.PlayLaunch()
		InputResponsive.TriggerHapticPreset("Launch")

		-- Launch RPM / 2-Step Launch Control bonus!
		local activeTuning = GameConfig.GetCarSlot(profile).Tuning
		local twoStepRPM = if stats.HasTwoStep then (tonumber(activeTuning.TwoStepRPM) or 0) else 0
		local rpmRatio = sim.RPM / stats.Redline
		if twoStepRPM >= 2500 and math.abs(sim.RPM - twoStepRPM) <= 450 then
			sim.ShiftBoostTimer = 0.55
			raceHud.ShowCallout(string.format("2-STEP PERFECT LAUNCH! (R/T %.3fs)", raceSession.ReactionTime), Color3.fromRGB(75, 255, 190))
		elseif rpmRatio >= 0.55 and rpmRatio <= 0.88 then
			sim.ShiftBoostTimer = 0.42
			raceHud.ShowCallout(string.format("GREAT LAUNCH! (R/T %.3fs)", raceSession.ReactionTime), Color3.fromRGB(75, 250, 140))
		else
			raceHud.ShowCallout(string.format("LAUNCHED! (R/T %.3fs)", raceSession.ReactionTime), Color3.fromRGB(255, 225, 105))
		end

		if raceSession.RaceMode == "STORY" and raceSession.StoryEvent and raceSession.StoryEvent.Type == "REACTION_TRIAL" then
			local maxRT = (raceSession.StoryEvent.Challenge and raceSession.StoryEvent.Challenge.MaxRT) or 0.25
			local hit = raceSession.ReactionTime <= maxRT
			raceHud.SetObjective(
				string.format("REACTION: %.3fs / %.3fs %s", raceSession.ReactionTime, maxRT, if hit then "[PASS!]" else "[TOO SLOW]"),
				if hit then Color3.fromRGB(75, 250, 140) else Color3.fromRGB(255, 95, 100)
			)
		end
		return
	end

	if sim.Gear < 6 then
		local quality = CarPhysics.EvaluateShift(sim.RPM, stats.Redline)
		local preShiftBoost = sim.BoostPSI
		sim.Gear += 1
		-- Blow-off valve drops boost briefly & pops exhaust flame
		sim.BoostPSI *= 0.62
		raceSession.BackfireTimer = 0.18
		raceSession.ShiftFlashTimer = 0.14
		SoundController.PlayShift(preShiftBoost, quality == "PERFECT")

		if quality == "PERFECT" then
			raceSession.PerfectShifts += 1
			sim.ShiftBoostTimer = 0.45
			camShake = 0.5
			InputResponsive.TriggerHapticPreset("ShiftPerfect")
			raceHud.ShowCallout("PERFECT SHIFT! +$120", Color3.fromRGB(75, 255, 135))
		elseif quality == "GOOD" then
			sim.ShiftBoostTimer = 0.2
			camShake = 0.25
			InputResponsive.TriggerHapticPreset("ShiftMiss")
			raceHud.ShowCallout("GOOD SHIFT", Color3.fromRGB(145, 220, 255))
		elseif quality == "OVERREV" then
			InputResponsive.TriggerHapticPreset("Redline")
			raceHud.ShowCallout("OVER-REV!", Color3.fromRGB(255, 90, 95))
		else
			InputResponsive.TriggerHapticPreset("ShiftMiss")
			raceHud.ShowCallout("EARLY SHIFT", Color3.fromRGB(255, 200, 95))
		end
	end
end

local function doShiftDown()
	if mode ~= "RACING" then
		return
	end
	if raceSession.Sim.Gear > 1 then
		raceSession.Sim.Gear -= 1
		raceSession.BackfireTimer = 0.12
		SoundController.PlayShift(0, false)
	end
end

---------------------------------------------------------------------
-- CREATE UIs
---------------------------------------------------------------------
local function exitRace(overrideScreen: AppScreen?)
	if raceSession.RaceMode == "PVP" and pvpMatch.Active then
		pvpMatch.Active = false
		PvPClientAction:FireServer("FORFEIT", { MatchId = pvpMatch.MatchId })
	end
	local dest = overrideScreen or raceLaunchScreen
	enterScreen(dest)
	if pendingTestDriveOfferCarId then
		local tdId = pendingTestDriveOfferCarId
		pendingTestDriveOfferCarId = nil
		if liveOpsUi then
			liveOpsUi.ShowTestDriveOffer(tdId)
		end
		return
	end
	if pendingPostDialogue then
		local pd = pendingPostDialogue
		pendingPostDialogue = nil
		if topBarUi then
			topBarUi.SetVisible(false)
		end
		garageUi.SetVisible(false)
		mainMenuUi.SetView("HIDDEN")
		dialogueUi.Show(pd.lines, pd.subtitle, function()
			enterScreen(dest)
		end)
	end
end

local function toggleMute(): boolean
	local isMuted = SoundController.ToggleMute()
	if topBarUi then
		topBarUi.SetMutedVisual(isMuted)
	end
	if garageUi then
		garageUi.SetMutedVisual(isMuted)
	end
	if raceHud then
		raceHud.SetMutedVisual(isMuted)
	end
	local msg = if isMuted then "Audio Muted" else "Audio Unmuted"
	if screen == "PVP" and pvpUi then
		pvpUi.ShowToast(msg, false)
	elseif mode == "GARAGE" or mode == "SHOP" or mode == "DYNO" or screen == "STORY" or screen == "RACEHUB" then
		garageUi.ShowToast(msg, false)
	elseif screen == "MAIN_MENU" or screen == "PLAY_MENU" then
		mainMenuUi.ShowToast(msg, false)
	end
	return isMuted
end

local function showLiveToast(msg: string, isError: boolean?)
	if screen == "PVP" and pvpUi then
		pvpUi.ShowToast(msg, isError)
	elseif screen == "MAIN_MENU" or screen == "PLAY_MENU" then
		mainMenuUi.ShowToast(msg, isError)
	else
		garageUi.ShowToast(msg, isError)
	end
end

local function handlePurchase(kind: "GAMEPASS" | "PRODUCT", key: string)
	local mon = GameConfig.MONETIZATION
	local def = if kind == "GAMEPASS" then mon.FindGamepassByKey(key) else mon.FindProductByKey(key)
	if not def then
		return
	end
	local assetId = tonumber(def.Id) or 0
	if profile.IsAdmin == true or (assetId <= 0 and RunService:IsStudio() and mon.ALLOW_STUDIO_TEST_PURCHASES) then
		task.spawn(function()
			local ok, res = pcall(function()
				return RequestStudioTestPurchase:InvokeServer(kind, key)
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					if res.MonetizationState then
						liveMonState = res.MonetizationState
					end
					if mode == "GARAGE" or mode == "SHOP" then
						rebuildPlayerCar()
					end
					syncProfileToUI()
					SoundController.PlayCashRegister()
					showLiveToast(res.Message or "Free claim complete!", false)
				else
					showLiveToast(res.Message or "Purchase unavailable.", true)
				end
			end
		end)
	elseif assetId > 0 then
		if kind == "GAMEPASS" then
			MarketplaceService:PromptGamePassPurchase(localPlayer, assetId)
		else
			MarketplaceService:PromptProductPurchase(localPlayer, assetId)
		end
	else
		showLiveToast("Creator Hub Asset ID not configured yet!", true)
	end
end

liveOpsUi = LiveOpsUI.Create(playerGui, {
	OnQuickStartOnboarding = function()
		local ob = GameConfig.RETENTION.ONBOARDING
		startRace(ob.StarterOpponentId, ob.StarterTrackId, ob.StarterDistance, false)
	end,
	OnClaimDailyStreak = function()
		task.spawn(function()
			local ok, res = pcall(function()
				return ClaimDailyStreak:InvokeServer()
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					liveRetState = res.RetentionState or liveRetState
					syncProfileToUI()
					showLiveToast(res.Message or "Daily streak claimed!", false)
				else
					showLiveToast(res.Message or "Already claimed today!", true)
				end
			end
		end)
	end,
	OnClaimPlaytimeGift = function(giftId)
		task.spawn(function()
			local ok, res = pcall(function()
				return ClaimPlaytimeGift:InvokeServer(giftId)
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					liveRetState = res.RetentionState or liveRetState
					syncProfileToUI()
					showLiveToast(res.Message or "Playtime gift claimed!", false)
				else
					showLiveToast(res.Message or "Gift not ready yet.", true)
				end
			end
		end)
	end,
	OnClaimContract = function(contractId)
		task.spawn(function()
			local ok, res = pcall(function()
				return ClaimContract:InvokeServer(contractId)
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					liveRetState = res.RetentionState or liveRetState
					syncProfileToUI()
					showLiveToast(res.Message or "Contract claimed!", false)
				else
					showLiveToast(res.Message or "Contract incomplete.", true)
				end
			end
		end)
	end,
	OnRedeemCode = function(code)
		task.spawn(function()
			local ok, res = pcall(function()
				return RedeemCode:InvokeServer(code)
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					liveRetState = res.RetentionState or liveRetState
					syncProfileToUI()
					SoundController.PlayCashRegister()
					showLiveToast(res.Message or "Code redeemed!", false)
				else
					showLiveToast(res.Message or "Invalid code.", true)
				end
			end
		end)
	end,
	OnClaimGroupReward = function()
		task.spawn(function()
			local ok, res = pcall(function()
				return ClaimGroupReward:InvokeServer()
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					liveRetState = res.RetentionState or liveRetState
					syncProfileToUI()
					showLiveToast(res.Message or "Club chest unlocked!", false)
				else
					showLiveToast(res.Message or "Cannot claim chest.", true)
				end
			end
		end)
	end,
	OnClaimSeasonTier = function(tierNum, track)
		task.spawn(function()
			local ok, res = pcall(function()
				return ClaimSeasonTier:InvokeServer(tierNum, track)
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					liveRetState = res.RetentionState or liveRetState
					syncProfileToUI()
					showLiveToast(res.Message or "Season tier claimed!", false)
				else
					showLiveToast(res.Message or "Tier locked.", true)
				end
			end
		end)
	end,
	OnOpenCrate = function()
		task.spawn(function()
			local ok, res = pcall(function()
				return OpenCrate:InvokeServer()
			end)
			if ok and res and res.Success and res.Item then
				profile = res.Profile
				liveMonState = res.MonetizationState or liveMonState
				syncProfileToUI()
				SoundController.PlayCashRegister()
				liveOpsUi.ShowCrateResult(res.Item)
			else
				showLiveToast((res and res.Message) or "No Crate Keys!", true)
				liveOpsUi.OpenModal("STORE", "CRATES")
			end
		end)
	end,
	OnPurchaseGamepass = function(passKey)
		handlePurchase("GAMEPASS", passKey)
	end,
	OnPurchaseProduct = function(productKey)
		handlePurchase("PRODUCT", productKey)
	end,
	OnRequestLeaderboards = function()
		task.spawn(function()
			local ok, res = pcall(function()
				return GetLeaderboards:InvokeServer()
			end)
			if ok and res and res.Success then
				liveOpsUi.SetLeaderboards(res)
			end
		end)
	end,
	OnBuyCarFromOffer = function(carId)
		task.spawn(function()
			local ok, res = pcall(function()
				return BuyCar:InvokeServer(carId)
			end)
			if ok and res and res.Success and res.Profile then
				profile = res.Profile
				if mode == "GARAGE" or mode == "SHOP" then
					rebuildPlayerCar()
				end
				syncProfileToUI()
				SoundController.PlayCashRegister()
				showLiveToast(res.Message or "Car purchased!", false)
			else
				local car = GameConfig.FindCarById(carId)
				if car and (profile.Cash or 0) < (car.Price or 0) then
					liveOpsUi.ShowShortOnCash(car.Name, car.Price, profile.Cash or 0)
				else
					showLiveToast((res and res.Message) or "Cannot buy car.", true)
				end
			end
		end)
	end,
})

ServerAnnouncement.OnClientEvent:Connect(function(payload)
	if liveOpsUi then
		liveOpsUi.ShowAnnouncement(payload)
	end
end)

ProfileUpdated.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	if payload.Profile then
		profile = payload.Profile
		if mode == "GARAGE" or mode == "SHOP" then
			rebuildPlayerCar()
		end
		syncProfileToUI()
		refreshLiveOpsState()
	end
	if payload.Toast and payload.Toast ~= "" then
		SoundController.PlayCashRegister()
		showLiveToast(payload.Toast, payload.IsError == true)
	end
end)

local function refreshPvPLobby()
	task.spawn(function()
		local ok, res = pcall(function()
			return PvPGetLobbyState:InvokeServer()
		end)
		if ok and type(res) == "table" and res.Success and pvpUi then
			pvpUi.SetLobbyState(res)
		end
	end)
end

pvpUi = PvPUI.Create(playerGui, {
	OnBack = function()
		enterScreen("PLAY_MENU")
	end,
	OnRefreshLobby = function()
		refreshPvPLobby()
	end,
	OnJoinQueue = function(opts)
		task.spawn(function()
			local ok, res = pcall(function()
				return PvPJoinQueue:InvokeServer(opts)
			end)
			if ok and res then
				if res.Success then
					if not res.MatchedImmediately then
						inPvPQueue = true
						pvpUi.SetQueueUpdate({
							InQueue = true,
							ElapsedSec = 0,
							CanPracticeFallback = res.CanPracticeFallback == true,
							Message = res.Message,
						})
						refreshPvPLobby()
					else
						inPvPQueue = false
					end
				else
					pvpUi.ShowToast(res.Message or "Cannot join Quick Play.", true)
				end
			end
		end)
	end,
	OnLeaveQueue = function()
		task.spawn(function()
			local ok, res = pcall(function()
				return PvPLeaveQueue:InvokeServer()
			end)
			if ok and res and res.Success then
				pvpUi.SetQueueUpdate({ InQueue = false, Message = res.Message })
				refreshPvPLobby()
			end
		end)
	end,
	OnStartPracticeMatch = function(opts)
		task.spawn(function()
			local ok, res = pcall(function()
				return PvPStartPracticeMatch:InvokeServer(opts)
			end)
			if ok and res and not res.Success then
				pvpUi.ShowToast(res.Message or "Unable to launch practice match.", true)
			end
		end)
	end,
	OnSendChallenge = function(targetUserId, opts)
		task.spawn(function()
			local ok, res = pcall(function()
				return PvPSendChallenge:InvokeServer(targetUserId, opts)
			end)
			if ok and res then
				pvpUi.ShowToast(res.Message or (if res.Success then "Challenge sent!" else "Cannot send challenge."), not res.Success)
				refreshPvPLobby()
			end
		end)
	end,
	OnRespondChallenge = function(challengeId, accept, _isAuto)
		task.spawn(function()
			local ok, res = pcall(function()
				return PvPRespondChallenge:InvokeServer(challengeId, accept)
			end)
			if ok and res then
				if not res.Success then
					showLiveToast(res.Message or "Challenge failed.", true)
				elseif not accept then
					showLiveToast(res.Message or "Challenge declined.", false)
				end
				refreshPvPLobby()
			end
		end)
	end,
	OnCancelChallenge = function(challengeId)
		task.spawn(function()
			local ok, res = pcall(function()
				return PvPCancelChallenge:InvokeServer(challengeId)
			end)
			if ok and res then
				pvpUi.ShowToast(res.Message or "Challenge cancelled.", not res.Success)
				refreshPvPLobby()
			end
		end)
	end,
	OnJoinFriendServer = function(placeId, gameId)
		task.spawn(function()
			pvpUi.ShowToast("Joining friend's server...", false)
			local ok, res = pcall(function()
				return PvPJoinFriendServer:InvokeServer(placeId, gameId)
			end)
			if ok and res and not res.Success then
				pvpUi.ShowToast(res.Message or "Could not join friend's server.", true)
			end
		end)
	end,
	OnOpenLeaderboard = function()
		if liveOpsUi then
			liveOpsUi.OpenModal("RANKS", "PvpELO")
		end
	end,
	OnRefreshSpectate = function()
		task.spawn(function()
			local ok, list = pcall(function()
				return PvPGetActiveMatches:InvokeServer()
			end)
			if ok and type(list) == "table" and pvpUi then
				pvpUi.SetActiveMatches(list)
			end
		end)
	end,
	OnJoinSpectate = function(matchId)
		task.spawn(function()
			local ok, res = pcall(function()
				return PvPJoinSpectate:InvokeServer(matchId)
			end)
			if ok and res and res.Success and res.Match then
				enterSpectateMode(res.Match)
			elseif pvpUi then
				pvpUi.ShowToast((res and res.Message) or "Cannot spectate match.", true)
			end
		end)
	end,
	OnTourneyAction = function(action, opts)
		task.spawn(function()
			local ok, res = pcall(function()
				return PvPTourneyAction:InvokeServer(action, opts)
			end)
			if ok and res then
				if res.Profile then
					profile = res.Profile
					syncProfileToUI()
				end
				if pvpUi then
					pvpUi.SetTourneyState(res.Tourney)
					if res.Message and action ~= "GET_STATE" then
						pvpUi.ShowToast(res.Message, not res.Success)
					end
				end
			end
		end)
	end,
})

PvPStateEvent.OnClientEvent:Connect(function(eventType: string, payload: any)
	if eventType == "QUEUE_UPDATE" then
		if type(payload) == "table" then
			inPvPQueue = payload.InQueue == true
		end
		if pvpUi then
			pvpUi.SetQueueUpdate(payload)
		end
	elseif eventType == "LOBBY_DIRTY" then
		if pvpUi and pvpUi.IsVisible() then
			refreshPvPLobby()
		end
	elseif eventType == "CHALLENGE_RECEIVED" then
		if pvpUi then
			pvpUi.ShowIncomingChallenge(payload)
		end
	elseif eventType == "CHALLENGE_UPDATED" then
		if type(payload) == "table" then
			if pvpUi then
				pvpUi.ClearChallengeBanner(payload.ChallengeId)
				if pvpUi.IsVisible() then
					refreshPvPLobby()
				end
			end
			if payload.Message and payload.Message ~= "" then
				showLiveToast(payload.Message, payload.Status == "DECLINED" or payload.Status == "FAILED")
			end
		end
	elseif eventType == "MATCH_FOUND" then
		inPvPQueue = false
		startPvPMatch(payload)
	elseif eventType == "OPPONENT_STAGED" then
		if raceSession.RaceMode == "PVP" and pvpMatch.Active and type(payload) == "table" and payload.MatchId == pvpMatch.MatchId then
			raceHud.ShowCallout(
				string.upper(tostring(payload.OpponentName or "OPPONENT")) .. " IS STAGED! ROLL TO THE LINE!",
				Color3.fromRGB(255, 224, 88)
			)
		end
	elseif eventType == "STAGING_START" then
		if raceSession.RaceMode == "PVP" and pvpMatch.Active and type(payload) == "table" and payload.MatchId == pvpMatch.MatchId then
			pvpMatch.TreeStartTime = tonumber(payload.TreeStartTime) or workspace:GetServerTimeNow()
			pvpMatch.GreenTime = tonumber(payload.GreenTime) or (pvpMatch.TreeStartTime + 2.65)
			if mode == "BURNOUT" then
				stageFromBurnout()
			else
				raceHud.ShowCallout("BOTH CARS STAGED! WATCH THE TREE!", Color3.fromRGB(255, 230, 105))
			end
		end
	elseif eventType == "OPPONENT_FINISHED" then
		if raceSession.RaceMode == "PVP" and pvpMatch.Active and type(payload) == "table" and payload.MatchId == pvpMatch.MatchId then
			if payload.FalseStart then
				raceHud.ShowCallout(
					string.upper(tostring(payload.OpponentName or "OPPONENT")) .. " RED-LIGHTED! FINISH CLEAN TO WIN!",
					Color3.fromRGB(85, 250, 145)
				)
			else
				raceHud.ShowCallout(
					string.format("%s FINISHED IN %.3fs!", string.upper(tostring(payload.OpponentName or "OPPONENT")), tonumber(payload.OpponentET) or 0),
					Color3.fromRGB(255, 200, 75)
				)
			end
		end
	elseif eventType == "MATCH_CANCELLED" then
		if raceSession.RaceMode == "PVP" and pvpMatch.Active then
			pvpMatch.Active = false
			enterScreen("PVP")
			if type(payload) == "table" and payload.Message then
				showLiveToast(payload.Message, true)
			end
		end
	elseif eventType == "MATCH_RESULT" then
		if type(payload) ~= "table" then
			return
		end
		pvpMatch.Active = false
		lastPvPResult = payload
		mode = "FINISHED"

		if payload.Profile then
			profile = payload.Profile
		end
		if payload.RetentionState then
			liveRetState = payload.RetentionState
		end
		if payload.MonetizationState then
			liveMonState = payload.MonetizationState
		end
		syncProfileToUI()

		local bonusLines: { string } = {}
		if payload.IsPracticeBot then
			table.insert(bonusLines, "MODE:           PRACTICE RIVAL (NO ELO CHANGE)")
		else
			local sign = if (payload.EloDelta or 0) >= 0 then "+" else ""
			local capNote = if payload.EloCapped then " (HOURLY CAP)" else ""
			local provNote = if payload.IsProvisional
				then string.format(" [PROV %d/%d]", math.floor(payload.ProvisionalMatches or 0), math.floor(payload.ProvisionalTotal or 10))
				else ""
			table.insert(
				bonusLines,
				string.format("PVP ELO:        %d (%s%d)%s%s", math.floor(payload.NewELO or 1000), sign, math.floor(payload.EloDelta or 0), capNote, provNote)
			)
			table.insert(bonusLines, "PVP RANK:       " .. tostring(payload.NewRankName or "RACER"))
			if payload.OpponentClassLetter then
				table.insert(
					bonusLines,
					string.format("RIVAL MATCH:    CLASS [%s]  •  RATING %d", tostring(payload.OpponentClassLetter), math.floor(payload.OpponentRating or 0))
				)
			end
		end

		if (payload.Wager or 0) > 0 then
			local wNet = tonumber(payload.WagerNet) or 0
			local wTxt = if wNet > 0
				then string.format("+$%d PROFIT (POT $%d)", wNet, payload.Wager * 2)
				elseif wNet < 0 then string.format("-$%d LOST", math.abs(wNet))
				else "REFUNDED (DRAW)"
			table.insert(bonusLines, "WAGER RESULT:   " .. wTxt)
		end

		if payload.BonusBreakdown then
			local bb = payload.BonusBreakdown
			if (bb.SeasonXP or 0) > 0 then
				table.insert(bonusLines, string.format("SEASON PASS:    +%d XP", bb.SeasonXP))
			end
			if bb.OnboardingBonus then
				table.insert(bonusLines, "ROOKIE BONUS:   +$2,500 + 1x FREE CRATE KEY!")
				SoundController.PlayCashRegister()
			end
		end

		if payload.Won then
			SoundController.PlayCashRegister()
		end

		local primaryText = if payload.RematchAvailable == true
			then "QUICK REMATCH (15s)"
			elseif payload.Mode == "PRACTICE_BOT" then "RACE AGAIN"
			else "PLAY AGAIN"

		raceHud.ShowResults({
			Won = payload.Won == true,
			IsDraw = payload.IsDraw == true,
			FalseStart = payload.FalseStart == true,
			TrackName = payload.TrackName,
			OpponentName = tostring(payload.OpponentName or "Online Rival"),
			DistanceName = tostring(payload.DistanceName or "1/4 Mile"),
			PlayerET = tonumber(payload.PlayerET) or 99.999,
			OpponentET = tonumber(payload.OpponentET) or 99.999,
			ReactionTime = tonumber(payload.ReactionTime) or 0,
			SixtyFt = tonumber(payload.SixtyFt) or 0,
			TrapMPH = tonumber(payload.TrapMPH) or 0,
			PerfectShifts = tonumber(payload.PerfectShifts) or 0,
			Reward = tonumber(payload.TotalReward) or 0,
			ShiftBonus = tonumber(payload.ShiftBonus) or 0,
			JumpStartFine = tonumber(payload.JumpStartFine) or 0,
			NewRecord = payload.NewRecord == true,
			TournamentBanner = tostring(payload.WinReason or "ONLINE PVP RESULT"),
			BonusLines = bonusLines,
			PrimaryButtonText = primaryText,
		})
	elseif eventType == "REMATCH_OFFERED" then
		if type(payload) == "table" and pvpUi then
			local wagerStr = if (payload.Wager or 0) > 0 then string.format(" ($%d)", payload.Wager) else ""
			pvpUi.ShowToast(
				string.format("%s wants a QUICK REMATCH%s! Tap QUICK REMATCH (%ds).", tostring(payload.FromName or "Rival"), wagerStr, math.floor(payload.RemainingSec or 15)),
				false
			)
			SoundController.PlayMenuClick(false)
		end
	elseif eventType == "TOURNEY_UPDATE" then
		if type(payload) == "table" and pvpUi then
			pvpUi.SetTourneyState(payload.Tourney)
		end
	elseif eventType == "SPECTATE_STAGING" then
		if spectateState.Active and type(payload) == "table" and payload.MatchId == spectateState.MatchId then
			spectateState.TreeStartTime = tonumber(payload.TreeStartTime) or 0
			spectateState.GreenTime = tonumber(payload.GreenTime) or 0
			if spectateState.MetaLbl then
				spectateState.MetaLbl.Text = "STAGING — LIGHTS DROPPING!"
			end
		end
	elseif eventType == "SPECTATE_RESULT" then
		if spectateState.Active and type(payload) == "table" and payload.MatchId == spectateState.MatchId then
			if spectateState.MetaLbl then
				spectateState.MetaLbl.Text = string.format(
					"WINNER: %s (%s) • Returning...",
					string.upper(tostring(payload.WinnerName or "DRAW")),
					tostring(payload.WinReason or "FINISH")
				)
			end
			task.delay(3.5, function()
				if spectateState.Active and spectateState.MatchId == payload.MatchId then
					leaveSpectateAndReturn()
				end
			end)
		end
	end
end)

PvPTelemetry.OnClientEvent:Connect(function(packet: any)
	if type(packet) ~= "table" then
		return
	end
	if spectateState.Active and packet.MatchId == spectateState.MatchId then
		local lane = if packet.Lane == "B" then spectateState.B else spectateState.A
		lane.TargetDist = tonumber(packet.DistFt) or lane.TargetDist
		lane.Speed = tonumber(packet.SpeedFtSec) or 0
		lane.Pitch = tonumber(packet.PitchDeg) or 0
		lane.Spin = tonumber(packet.Wheelspin) or 0
		lane.Nos = packet.NosActive == true
		lane.Backfire = packet.Backfire == true
		lane.Braking = packet.Braking == true
		lane.LastAt = os.clock()
		return
	end
	if not pvpMatch.Active or pvpMatch.IsPracticeBot then
		return
	end
	if packet.MatchId ~= pvpMatch.MatchId then
		return
	end
	pvpMatch.RemoteTargetDist = tonumber(packet.DistFt) or pvpMatch.RemoteTargetDist
	pvpMatch.RemoteSpeed = tonumber(packet.SpeedFtSec) or 0
	pvpMatch.RemotePitch = tonumber(packet.PitchDeg) or 0
	pvpMatch.RemoteSpin = tonumber(packet.Wheelspin) or 0
	pvpMatch.RemoteNos = packet.NosActive == true
	pvpMatch.RemoteBackfire = packet.Backfire == true
	pvpMatch.RemoteBraking = packet.Braking == true
	pvpMatch.LastPacketAt = os.clock()
end)

dialogueUi = DialogueUI.Create(playerGui)
devProfilerUi = DevProfilerUI.Create(playerGui, function()
	local trk = if activeTrack then (activeTrack.ShortName or activeTrack.Id) else "?"
	return string.format("%s | %s", tostring(mode), tostring(trk))
end)

topBarUi = TopBarUI.Create(playerGui, {
	OnToggleMute = function()
		return toggleMute()
	end,
	OnOpenStore = function()
		SoundController.PlayMenuClick(false)
		liveOpsUi.OpenModal("STORE", "CASH")
	end,
	OnSaveSettings = function(newSettings)
		task.spawn(function()
			local ok, res = pcall(function()
				return UpdateSettings:InvokeServer(newSettings)
			end)
			if ok and res and res.Success then
				if res.Profile then
					profile = res.Profile
					syncProfileToUI()
				end
				if garageUi then
					garageUi.ShowToast(res.Message or "Controls & haptics saved!", false)
				end
			end
		end)
	end,
})

mainMenuUi = MainMenuUI.Create(playerGui, {
	OnOpenPlayMenu = function()
		enterScreen("PLAY_MENU")
	end,
	OnOpenGarage = function()
		enterScreen("GARAGE")
	end,
	OnOpenShop = function()
		enterScreen("SHOP", "DEALERSHIP")
	end,
	OnOpenStory = function()
		enterScreen("STORY")
	end,
	OnOpenRaceNow = function()
		enterScreen("RACEHUB")
	end,
	OnOpenPvP = function()
		enterScreen("PVP")
	end,
	OnBackToMain = function()
		enterScreen("MAIN_MENU")
	end,
	OnOpenLiveOps = function(modalName, subTab)
		refreshLiveOpsState()
		liveOpsUi.OpenModal(modalName :: any, subTab)
	end,
})

raceHud = RaceHUD.Create(playerGui, {
	OnGasChanged = function(pressed)
		uiGas = pressed
	end,
	OnShiftUp = function()
		doShiftUp()
	end,
	OnShiftDown = function()
		doShiftDown()
	end,
	OnNosChanged = function(pressed)
		uiNos = pressed
	end,
	OnStageFromBurnout = function()
		stageFromBurnout()
	end,
	OnToggleMute = function()
		return toggleMute()
	end,
	OnRaceAgain = function()
		if raceSession.RaceMode == "PVP" then
			local last = lastPvPResult
			if last and last.Mode == "PRACTICE_BOT" then
				task.spawn(function()
					PvPStartPracticeMatch:InvokeServer({
						TrackId = last.TrackId or "ANY",
						DistanceName = last.DistanceName or "1/4 Mile",
					})
				end)
			elseif last and last.RematchAvailable == true and type(last.MatchId) == "string" then
				task.spawn(function()
					local ok, res = pcall(function()
						return PvPRequestRematch:InvokeServer(last.MatchId)
					end)
					if ok and res and res.Success then
						if not res.Started and pvpUi then
							pvpUi.ShowToast(res.Message or "Quick Rematch requested!", false)
						end
					else
						-- Rematch expired or opponent left -> fall back to Quick Play or Friends lobby
						if pvpUi and res and res.Message then
							pvpUi.ShowToast(res.Message, true)
						end
						if last.Mode == "QUICK_PLAY" then
							enterScreen("PVP", "QUICK_PLAY")
						else
							enterScreen("PVP", "FRIENDS")
						end
					end
				end)
			elseif last and last.Mode == "QUICK_PLAY" then
				enterScreen("PVP", "QUICK_PLAY")
				local opts = pvpUi.GetSelectedOptions()
				task.spawn(function()
					local ok, res = pcall(function()
						return PvPJoinQueue:InvokeServer(opts)
					end)
					if ok and res and res.Success and not res.MatchedImmediately then
						inPvPQueue = true
						pvpUi.SetQueueUpdate({ InQueue = true, ElapsedSec = 0, Message = res.Message })
					end
				end)
			elseif last and (last.OpponentUserId or 0) > 0 then
				enterScreen("PVP", "FRIENDS")
				task.spawn(function()
					local ok, res = pcall(function()
						return PvPSendChallenge:InvokeServer(last.OpponentUserId, {
							TrackId = last.TrackId or "pro_dragway",
							DistanceName = last.DistanceName or "1/4 Mile",
							Wager = last.Wager or 0,
						})
					end)
					if ok and res then
						pvpUi.ShowToast(res.Message or "Rematch challenge sent!", not res.Success)
						refreshPvPLobby()
					end
				end)
			else
				enterScreen("PVP")
			end
		elseif raceSession.RaceMode == "TEST_DRIVE" then
			exitRace("SHOP")
		elseif raceSession.RaceMode == "TOURNAMENT" then
			enterScreen("RACEHUB")
			if activeTournament then
				garageUi.SetTournamentState(activeTournament, true)
			end
		elseif raceSession.RaceMode == "STORY" and raceSession.StoryEvent then
			if activeStorySeries and activeStorySeries.EventId == raceSession.StoryEvent.Id then
				startStoryEvent(raceSession.StoryEvent.Id, raceSession.IsAuto, true)
			elseif raceSession.LastStoryCompleted then
				exitRace("STORY")
			else
				startStoryEvent(raceSession.StoryEvent.Id, raceSession.IsAuto, true)
			end
		elseif raceSession.RaceMode == "QUICK_RACE" then
			startQuickRace(raceSession.Track.Id, raceSession.DistanceName, raceSession.IsAuto, raceSession.WeatherOverride)
		elseif raceSession.RaceMode == "GHOST" and raceSession.GhostData then
			startRaceWithOpponent(raceSession.Opponent, raceSession.Track.Id, raceSession.DistanceName, raceSession.IsAuto, "GHOST", nil, nil, nil, "Default", raceSession.GhostData)
		else
			startRace(raceSession.Opponent.Id, raceSession.Track.Id, raceSession.DistanceName, raceSession.IsAuto, raceSession.WeatherOverride)
		end
	end,
	OnReturnGarage = function()
		exitRace(nil)
	end,
	OnReturnMainMenu = function()
		exitRace("MAIN_MENU")
	end,
})

garageUi = GarageUI.Create(playerGui, {
	OnStartRace = function(oppId, trackId, distName, isAuto, weatherOverride)
		startRace(oppId, trackId, distName, isAuto, weatherOverride)
	end,
	OnStartQuickRace = function(trackId, distName, isAuto, weatherOverride)
		startQuickRace(trackId, distName, isAuto, weatherOverride)
	end,
	OnStartStoryEvent = function(eventId, isAuto)
		startStoryEvent(eventId, isAuto, false)
	end,
	OnStartTournament = function(tournamentId)
		task.spawn(function()
			local ok, res = pcall(function()
				return StartTournament:InvokeServer(tournamentId)
			end)
			if ok and res then
				if res.Success and res.Tournament then
					if res.Profile then
						profile = res.Profile
						syncProfileToUI()
					end
					activeTournament = res.Tournament
					SoundController.PlayCashRegister()
					garageUi.ShowToast(res.Message or "Entered tournament!", false)
					garageUi.SetTournamentState(activeTournament, true)
				else
					if res.Tournament then
						activeTournament = res.Tournament
						garageUi.SetTournamentState(activeTournament, true)
					end
					garageUi.ShowToast(res.Message or "Cannot enter tournament.", true)
				end
			end
		end)
	end,
	OnRaceTournamentHeat = function(isAuto)
		startTournamentHeat(isAuto)
	end,
	OnAbandonTournament = function()
		task.spawn(function()
			local ok, res = pcall(function()
				return AbandonTournament:InvokeServer()
			end)
			if ok and res and res.Success then
				activeTournament = nil
				garageUi.SetTournamentState(nil, false)
				garageUi.ShowToast(res.Message or "Abandoned bracket.", false)
			end
		end)
	end,
	OnRequestTournamentReplays = function()
		task.spawn(function()
			local ok, list = pcall(function()
				return GetTournamentReplays:InvokeServer()
			end)
			if ok and type(list) == "table" then
				savedTournamentReplays = list
				garageUi.SetTournamentReplays(savedTournamentReplays)
			end
		end)
	end,
	OnWatchTournamentReplay = function(replay)
		playTournamentReplay(replay)
	end,
	OnRequestGhosts = function(trackId, distName)
		task.spawn(function()
			local ok, list = pcall(function()
				return GetTopGhosts:InvokeServer(trackId, distName)
			end)
			if ok and type(list) == "table" and garageUi then
				garageUi.SetCommunityGhosts(trackId, distName, list)
			end
		end)
	end,
	OnRaceGhost = function(ghostId, isAuto)
		startGhostRace(ghostId, isAuto)
	end,
	OnSelectTrack = function(trackId)
		-- Remember track choice without disrupting the menu attract race!
		activeTrack = GameConfig.GetTrackById(trackId)
		garageUi.ShowToast("Track selected: " .. activeTrack.Name, false)
	end,
	OnBuyUpgrade = function(category, upgradeId, carId)
		task.spawn(function()
			local ok, res = pcall(function()
				return BuyUpgrade:InvokeServer(category, upgradeId, carId)
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					syncProfileToUI()
					SoundController.PlayCashRegister()
					garageUi.ShowToast(res.Message or "Bought part — install it in the Garage!", false)
				else
					garageUi.ShowToast(res.Message or "Cannot purchase part.", true)
				end
			end
		end)
	end,
	OnEquipUpgrade = function(category, upgradeId, carId)
		task.spawn(function()
			local ok, res = pcall(function()
				return EquipUpgrade:InvokeServer(category, upgradeId, carId)
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					if mode == "GARAGE" or mode == "SHOP" then
						rebuildPlayerCar()
					end
					syncProfileToUI()
					SoundController.PlayMenuClick(false)
					garageUi.ShowToast(res.Message or "Part installed!", false)
				else
					garageUi.ShowToast(res.Message or "Cannot install part.", true)
				end
			end
		end)
	end,
	OnBuyOrSelectCar = function(carId)
		task.spawn(function()
			local owned = (profile.GarageSlots and profile.GarageSlots[carId] ~= nil) or (profile.OwnedCars and profile.OwnedCars[carId] == true)
			local ok, res = pcall(function()
				if owned then
					return SelectCar:InvokeServer(carId)
				else
					return BuyCar:InvokeServer(carId)
				end
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					if mode == "GARAGE" or mode == "SHOP" then
						rebuildPlayerCar()
					end
					syncProfileToUI()
					if not owned then
						SoundController.PlayCashRegister()
					else
						SoundController.PlayMenuClick(false)
					end
					garageUi.ShowToast(res.Message or "Car selected!", false)
				else
					garageUi.ShowToast(res.Message or "Not enough cash!", true)
				end
			end
		end)
	end,
	OnPreviewCar = function(carId)
		if mode ~= "SHOP" then
			return
		end
		if not carId then
			rebuildPlayerCar()
			if playerSprite then
				playerSprite:SetEffects(0, false, false, false, false)
				playerSprite:SetPose(0, 0, 0)
			end
			return
		end
		local carDef = GameConfig.FindCarById(carId)
		if not carDef then
			return
		end
		SoundController.PlayMenuClick(false)
		local ownedSlot = profile.GarageSlots and profile.GarageSlots[carId]
		if type(ownedSlot) == "table" then
			local carStats = CarPhysics.ComputeStats(profile, carId)
			playerSprite = world2D.SetPlayerCar({
				CarId = carId,
				Paint = ownedSlot.Cosmetics.Paint,
				RimColor = ownedSlot.Cosmetics.RimColor,
				Spoiler = ownedSlot.Cosmetics.Spoiler,
				RideHeight = ownedSlot.Cosmetics.RideHeight,
				Livery = ownedSlot.Cosmetics.Livery,
				UnderglowEnabled = ownedSlot.Cosmetics.UnderglowEnabled,
				UnderglowColor = ownedSlot.Cosmetics.UnderglowColor,
				TireLettering = ownedSlot.Cosmetics.TireLettering,
				ExhaustFlameScale = carStats.ExhaustFlameScale,
				TurboVisual = carStats.TurboVisual,
				TireVisual = carStats.TireVisual,
			})
		else
			local sig = carDef.DefaultCosmetics or carDef.BossCosmetics
			playerSprite = world2D.SetPlayerCar({
				CarId = carId,
				Paint = (sig and sig.Paint) or carDef.DefaultColor,
				RimColor = (sig and sig.RimColor) or { 205, 210, 218 },
				Spoiler = (sig and sig.Spoiler) or "none",
				RideHeight = if sig and type(sig.RideHeight) == "number" then sig.RideHeight else -0.10,
				Livery = (sig and sig.Livery) or "none",
				UnderglowEnabled = if sig and sig.UnderglowEnabled == true then true else false,
				UnderglowColor = (sig and sig.UnderglowColor) or { 45, 225, 255 },
				TireLettering = (sig and sig.TireLettering) or "none",
				ExhaustFlameScale = 1.15,
				TurboVisual = "None",
				TireVisual = "Sport",
			})
		end
		if playerSprite then
			playerSprite:SetEffects(0, false, false, false, false)
			playerSprite:SetPose(0, 0, 0)
		end
	end,
	OnTestDriveCar = function(carId)
		task.spawn(function()
			local ok, res = pcall(function()
				return StartTestDrive:InvokeServer(carId)
			end)
			if ok and res and res.Success then
				if res.Profile then
					profile = res.Profile
					syncProfileToUI()
				end
				SoundController.PlayMenuClick(false)
				local tdSlot = GameConfig.CreateDefaultCarSlot(carId)
				local tdStats = CarPhysics.ComputeStats({ SelectedCar = carId, GarageSlots = { [carId] = tdSlot } }, carId)
				local paceOpp = CarPhysics.GenerateQuickRaceOpponent(tdStats)
				startRaceWithOpponent(paceOpp, "pro_dragway", "1/4 Mile", false, "TEST_DRIVE", nil, nil, carId)
			else
				garageUi.ShowToast((res and res.Message) or "Test drive already used!", true)
			end
		end)
	end,
	OnShortOnCash = function(itemName, price)
		if liveOpsUi then
			liveOpsUi.ShowShortOnCash(itemName, price, profile.Cash or 0)
		end
	end,
	OnOpenLiveOps = function(modalName, subTab)
		refreshLiveOpsState()
		if liveOpsUi then
			liveOpsUi.OpenModal(modalName :: any, subTab)
		end
	end,
	OnSellCar = function(carId)
		task.spawn(function()
			local ok, res = pcall(function()
				return SellCar:InvokeServer(carId)
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					if mode == "GARAGE" or mode == "SHOP" then
						rebuildPlayerCar()
					end
					syncProfileToUI()
					SoundController.PlayCashRegister()
					garageUi.ShowToast(res.Message or "Car sold!", false)
				else
					garageUi.ShowToast(res.Message or "Cannot sell car.", true)
				end
			end
		end)
	end,
	OnUpdateCosmetics = function(cosmetics)
		task.spawn(function()
			local ok, res = pcall(function()
				return UpdateCosmetics:InvokeServer(cosmetics)
			end)
			if ok and res and res.Success and res.Profile then
				profile = res.Profile
				if mode == "GARAGE" or mode == "SHOP" then
					rebuildPlayerCar()
				end
				syncProfileToUI()
			end
		end)
	end,
	OnUpdateTuning = function(tuning)
		task.spawn(function()
			local ok, res = pcall(function()
				return UpdateTuning:InvokeServer(tuning)
			end)
			if ok and res and res.Success and res.Profile then
				profile = res.Profile
				syncProfileToUI()
				garageUi.ShowToast("Gearbox tune saved!", false)
			end
		end)
	end,
	OnStartDyno = function()
		startDynoRun()
	end,
	OnBackToMenu = function()
		SoundController.PlayMenuClick(true)
		if screen == "STORY" or screen == "RACEHUB" then
			enterScreen("PLAY_MENU")
		else
			enterScreen("MAIN_MENU")
		end
	end,
	OnNavigateScene = function(targetScene, targetTab)
		SoundController.PlayMenuClick(false)
		enterScreen(targetScene :: AppScreen, targetTab)
	end,
	OnToggleMute = function()
		return toggleMute()
	end,
})

---------------------------------------------------------------------
-- KEYBOARD & GAMEPAD CONTROLLER INPUTS
---------------------------------------------------------------------
local function isGamepadInput(input: InputObject): boolean
	return tostring(input.UserInputType):sub(1, 7) == "Gamepad"
end

local function isActiveDrivingMode(): boolean
	return mode == "BURNOUT" or mode == "STAGING" or mode == "RACING"
end

local function handleBackNavigation()
	if liveOpsUi and liveOpsUi.HandleBack() then
		SoundController.PlayMenuClick(true)
		return
	end
	if mode == "REPLAY" then
		stopReplayAndReturn()
		return
	end
	if mode == "SPECTATE" then
		leaveSpectateAndReturn()
		return
	end
	if mode == "FINISHED" then
		if raceHud and raceHud.IsResultsVisible() then
			exitRace(nil)
		end
		return
	end
	if mode == "GARAGE" or mode == "SHOP" then
		if not garageUi.HandleBack() then
			SoundController.PlayMenuClick(true)
			enterScreen("MAIN_MENU")
		end
		return
	end
	if mode == "MENU" then
		if screen == "PVP" then
			if pvpUi and pvpUi.HandleBack() then
				SoundController.PlayMenuClick(true)
			end
		elseif screen == "STORY" or screen == "RACEHUB" then
			if not garageUi.HandleBack() then
				SoundController.PlayMenuClick(true)
				enterScreen("PLAY_MENU")
			end
		elseif screen == "PLAY_MENU" then
			SoundController.PlayMenuClick(true)
			enterScreen("MAIN_MENU")
		end
	end
end

UserInputService.InputBegan:Connect(function(input, gp)
	if dialogueUi and dialogueUi.IsVisible() then
		return
	end
	local kc = input.KeyCode

	-- GAMEPAD CONTROLS (Xbox / PlayStation / Switch / Mobile Bluetooth Controllers)
	if isGamepadInput(input) then
		if kc == Enum.KeyCode.ButtonL3 then
			toggleMute()
			return
		elseif kc == Enum.KeyCode.ButtonSelect then
			if topBarUi and (mode == "MENU" or mode == "GARAGE" or mode == "SHOP") then
				topBarUi.Toggle()
			end
			return
		end

		if isActiveDrivingMode() then
			if InputResponsive.MatchesAction("Throttle", kc, true) then
				local z = input.Position.Z
				padGas = if z > 0.08 then math.clamp((z - 0.08) / 0.92, 0, 1) else 1.0
			elseif InputResponsive.MatchesAction("ShiftUp", kc, true) then
				doShiftUp()
			elseif InputResponsive.MatchesAction("ShiftDown", kc, true) then
				doShiftDown()
			elseif InputResponsive.MatchesAction("NOS", kc, true) then
				if kc == Enum.KeyCode.ButtonY then
					padNosBtn = true
				else
					padNosL2 = true
				end
				InputResponsive.TriggerHapticPreset("NOS")
			end
			return
		end

		if kc == Enum.KeyCode.ButtonB then
			handleBackNavigation()
			return
		end

		if mode == "GARAGE" or mode == "SHOP" or (mode == "MENU" and (screen == "STORY" or screen == "RACEHUB")) then
			if kc == Enum.KeyCode.ButtonL1 then
				garageUi.CycleTab(-1)
			elseif kc == Enum.KeyCode.ButtonR1 then
				garageUi.CycleTab(1)
			elseif kc == Enum.KeyCode.ButtonL2 then
				local now = os.clock()
				if now - lastGarageTriggerTime > 0.18 then
					lastGarageTriggerTime = now
					garageUi.CycleSubTab(-1)
				end
			elseif kc == Enum.KeyCode.ButtonR2 then
				local now = os.clock()
				if now - lastGarageTriggerTime > 0.18 then
					lastGarageTriggerTime = now
					garageUi.CycleSubTab(1)
				end
			elseif kc == Enum.KeyCode.ButtonY and mode == "GARAGE" then
				if not garageUi.IsBracketOpen() and not garageUi.IsPanelOpen() then
					startDynoRun()
				end
			end
		end
		return
	end

	-- KEYBOARD CONTROLS (supports custom remapped Schema v4 Keybinds)
	if gp then
		return
	end
	if InputResponsive.MatchesAction("Throttle", kc, false) then
		keyGas = true
	elseif InputResponsive.MatchesAction("ShiftUp", kc, false) then
		doShiftUp()
	elseif InputResponsive.MatchesAction("ShiftDown", kc, false) then
		doShiftDown()
	elseif InputResponsive.MatchesAction("NOS", kc, false) then
		keyNos = true
	elseif kc == Enum.KeyCode.M then
		toggleMute()
	elseif kc == Enum.KeyCode.Backspace then
		handleBackNavigation()
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not isGamepadInput(input) then
		return
	end
	local kc = input.KeyCode
	if isActiveDrivingMode() then
		if InputResponsive.MatchesAction("Throttle", kc, true) then
			local z = input.Position.Z
			padGas = if z > 0.08 then math.clamp((z - 0.08) / 0.92, 0, 1) else 0.0
		elseif InputResponsive.MatchesAction("NOS", kc, true) and (kc == Enum.KeyCode.ButtonL2 or kc == Enum.KeyCode.ButtonR2) then
			padNosL2 = (input.Position.Z > 0.25)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local kc = input.KeyCode
	if isGamepadInput(input) then
		if InputResponsive.MatchesAction("Throttle", kc, true) then
			padGas = 0.0
		elseif InputResponsive.MatchesAction("NOS", kc, true) then
			if kc == Enum.KeyCode.ButtonY then
				padNosBtn = false
			else
				padNosL2 = false
			end
		end
		return
	end

	if InputResponsive.MatchesAction("Throttle", kc, false) then
		keyGas = false
	elseif InputResponsive.MatchesAction("NOS", kc, false) then
		keyNos = false
	end
end)

-- Auto-focus active menu/garage UI if player switches to Gamepad
InputResponsive.OnChanged(function(st)
	if st.InputMode == "Gamepad" and not (dialogueUi and dialogueUi.IsVisible()) then
		if not GuiService.SelectedObject then
			task.defer(function()
				if mode == "MENU" and (screen == "MAIN_MENU" or screen == "PLAY_MENU") then
					mainMenuUi.FocusDefault()
				elseif mode == "GARAGE" or mode == "SHOP" or screen == "STORY" or screen == "RACEHUB" then
					garageUi.FocusDefault()
				end
			end)
		end
	elseif st.InputMode ~= "Gamepad" then
		InputResponsive.StopHaptics()
	end
end)

---------------------------------------------------------------------
-- MAIN 60FPS PURE 2D RENDER LOOP
---------------------------------------------------------------------
RunService.RenderStepped:Connect(function(dt)
	local clampedDt = math.min(dt, 0.05)
	-- Park 3D camera away from origin since 100% of the game renders on PixelWorld2D
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.new(0, 500, 0)

	if camShake > 0 then
		camShake = math.max(0, camShake - clampedDt * 2.8)
	end
	local shakeX = (math.random() - 0.5) * camShake * 16
	local shakeY = (math.random() - 0.5) * camShake * 14

	local layoutSt = InputResponsive.GetState()

	if mode == "MENU" then
		local avgSpeed = world2D.StepMenuAttract(clampedDt)
		local speedNorm = math.clamp(avgSpeed / 240, 0, 1)
		local simRPM = stats.IdleRPM + (stats.Redline - stats.IdleRPM) * speedNorm
		SoundController.UpdatePlayerEngine(simRPM, stats.IdleRPM, stats.Redline, speedNorm, "MENU", false, 0, false, clampedDt)
		SoundController.UpdateAIEngine(false, 0, 999, clampedDt)
		return
	end

	if mode == "SHOP" then
		local shopBob = math.sin(os.clock() * 2.4) * 0.25
		world2D.RenderShop({
			PanelOpen = garageUi.IsPanelOpen(),
			PitchDeg = 0,
			BobPx = shopBob,
			Dt = clampedDt,
		})
		SoundController.UpdatePlayerEngine(stats.IdleRPM, stats.IdleRPM, stats.Redline, 0, "SHOP", false, 0, false, clampedDt)
		SoundController.UpdateAIEngine(false, 0, 999, clampedDt)
		return
	end

	if mode == "GARAGE" then
		-- Subtle idle engine hum vibration in 2D Pixel Garage Bay
		local idleBob = math.sin(os.clock() * 22) * 0.22
		world2D.RenderGarage({
			IsDyno = false,
			PanelOpen = garageUi.IsPanelOpen(),
			PitchDeg = math.sin(os.clock() * 22) * 0.12,
			WheelAngle = 0,
			Wheelspin = 0,
			Backfire = false,
			Braking = false,
			BobPx = idleBob,
			DynoProgress = 0,
			ShakeX = 0,
			ShakeY = 0,
			Dt = clampedDt,
		})
		SoundController.UpdatePlayerEngine(stats.IdleRPM, stats.IdleRPM, stats.Redline, 0, "GARAGE", false, 0, false, clampedDt)
		SoundController.UpdateAIEngine(false, 0, 999, clampedDt)
		return
	end

	if mode == "DYNO" then
		dynoTimer += clampedDt
		local pullDur = 3.2
		if dynoTimer < pullDur then
			local prog = dynoTimer / pullDur
			local simRPM = stats.IdleRPM + (stats.Redline - stats.IdleRPM) * prog
			local liveWHP = math.floor(stats.TotalHP * CarPhysics.GetPowerCurve(prog))
			dynoWheelAngle += (20 + prog * 70) * clampedDt
			local squat = 1.4 + prog * 3.4 + math.sin(os.clock() * 35) * 0.3
			world2D.RenderGarage({
				IsDyno = true,
				PanelOpen = false,
				PitchDeg = squat,
				WheelAngle = dynoWheelAngle,
				Wheelspin = if prog > 0.55 then 0.55 else 0,
				Backfire = prog > 0.86,
				Braking = false,
				BobPx = math.sin(os.clock() * 40) * 0.35,
				DynoProgress = prog,
				ShakeX = shakeX + (math.random() - 0.5) * prog * 4,
				ShakeY = shakeY + (math.random() - 0.5) * prog * 3,
				Dt = clampedDt,
			})
			SoundController.UpdatePlayerEngine(simRPM, stats.IdleRPM, stats.Redline, 1, "DYNO", prog > 0.94, 0, false, clampedDt)
			SoundController.UpdateAIEngine(false, 0, 999, clampedDt)
			garageUi.SetDynoDisplay(
				true,
				"DYNO PULL IN PROGRESS...",
				string.format("RPM: %d / %d\nLIVE POWER: %d WHP\nBOOST: %.1f PSI", math.floor(simRPM), stats.Redline, liveWHP, stats.MaxPSI * prog)
			)
		elseif dynoTimer < pullDur + 3.6 then
			if not dynoPeaked then
				dynoPeaked = true
				SoundController.PlayShift(stats.MaxPSI, true)
			end
			-- Show final Dyno Sheet!
			dynoWheelAngle += math.max(0, (pullDur + 1.2 - dynoTimer) * 28) * clampedDt
			world2D.RenderGarage({
				IsDyno = true,
				PanelOpen = false,
				PitchDeg = 0.1,
				WheelAngle = dynoWheelAngle,
				Wheelspin = 0,
				Backfire = false,
				Braking = true,
				BobPx = 0,
				DynoProgress = math.clamp(1 - ((dynoTimer - pullDur) / 1.4), 0, 1),
				ShakeX = 0,
				ShakeY = 0,
				Dt = clampedDt,
			})
			local coastFrac = math.clamp(1 - ((dynoTimer - pullDur) / 1.4), 0, 1)
			local coastRPM = stats.IdleRPM + (stats.Redline - stats.IdleRPM) * 0.55 * coastFrac
			SoundController.UpdatePlayerEngine(coastRPM, stats.IdleRPM, stats.Redline, 0, "FINISHED", false, 0, false, clampedDt)
			SoundController.UpdateAIEngine(false, 0, 999, clampedDt)
			local estQuarter = CarPhysics.EstimateMinValidET(stats, 1320) * 1.15
			garageUi.SetDynoDisplay(
				true,
				"DYNO SHEET COMPLETE!",
				string.format(
					"PEAK POWER: %d WHP | %d FT-LB\nWEIGHT: %d LBS (CLASS %s)\nEST. 1/4 MILE: ~%.2fs",
					stats.TotalHP,
					stats.PeakTorque,
					stats.Weight,
					stats.ClassLetter,
					estQuarter
				)
			)
		else
			garageUi.SetDynoDisplay(false)
			mode = "GARAGE"
		end
		return
	end

	if mode == "REPLAY" then
		local rp = replayState.Replay
		if not replayState.Active or not rp or type(rp.Samples) ~= "table" or #rp.Samples < 2 then
			stopReplayAndReturn()
			return
		end
		replayState.Time += clampedDt
		local samples = rp.Samples
		local tNow = replayState.Time
		local sA = samples[1]
		local sB = samples[#samples]
		for i = 1, #samples - 1 do
			if tNow >= (samples[i].t or 0) and tNow <= (samples[i + 1].t or 0) then
				sA = samples[i]
				sB = samples[i + 1]
				break
			end
		end
		if tNow >= (samples[#samples].t or 0) then
			sA = samples[#samples]
			sB = samples[#samples]
		end
		local span = math.max(0.001, (sB.t or 0) - (sA.t or 0))
		local alpha = math.clamp((tNow - (sA.t or 0)) / span, 0, 1)
		local pDist = (sA.pd or 0) + ((sB.pd or 0) - (sA.pd or 0)) * alpha
		local oDist = (sA.od or 0) + ((sB.od or 0) - (sA.od or 0)) * alpha
		local pSpeed = ((sA.pm or 0) + ((sB.pm or 0) - (sA.pm or 0)) * alpha) / 0.681818
		local oSpeed = ((sA.om or 0) + ((sB.om or 0) - (sA.om or 0)) * alpha) / 0.681818
		local pNos = (sA.pn == 1)
		replayState.PlayerWheelAngle += (pSpeed / 1.5) * clampedDt
		replayState.AIWheelAngle += (oSpeed / 1.5) * clampedDt

		local targetCam = math.max(pDist, oDist * 0.6 + pDist * 0.4) + math.clamp(pSpeed * 0.04, 0, 8)
		camWorldX = camWorldX + (targetCam - camWorldX) * math.min(1, clampedDt * 10)
		world2D.RenderRace({
			CamWorldX = camWorldX,
			TargetDistFt = replayState.TargetDistFt,
			PlayerDistFt = pDist,
			PlayerSpeedFtSec = pSpeed,
			PlayerPitchDeg = if pSpeed > 8 then (if pNos then 3.2 else 1.5) else 0,
			PlayerWheelAngle = replayState.PlayerWheelAngle,
			PlayerWheelspin = if tNow < 0.8 and pSpeed > 10 then 0.4 else 0,
			PlayerBackfire = false,
			PlayerNosActive = pNos,
			PlayerBraking = tNow >= replayState.Duration,
			AIDistFt = oDist,
			AISpeedFtSec = oSpeed,
			AIPitchDeg = if oSpeed > 8 then 1.4 else 0,
			AIWheelAngle = replayState.AIWheelAngle,
			AIWheelspin = if tNow < 0.8 and oSpeed > 10 then 0.35 else 0,
			AINosActive = false,
			AIBraking = tNow >= replayState.Duration,
			ShakeX = 0,
			ShakeY = 0,
			Dt = clampedDt,
		})
		if replayState.Time >= replayState.Duration + 1.8 then
			stopReplayAndReturn()
		end
		return
	end

	if mode == "SPECTATE" then
		if not spectateState.Active then
			leaveSpectateAndReturn()
			return
		end
		local nowClk = os.clock()
		local function stepLane(lane: any)
			if (nowClk - lane.LastAt) < 0.65 then
				lane.TargetDist += lane.Speed * clampedDt
			end
			lane.Dist = lane.Dist + (lane.TargetDist - lane.Dist) * math.min(1, clampedDt * 16)
			lane.Wheel += (lane.Speed / 1.5) * clampedDt
		end
		stepLane(spectateState.A)
		stepLane(spectateState.B)

		local focusDist = if spectateState.Focus == "A"
			then spectateState.A.Dist
			elseif spectateState.Focus == "B" then spectateState.B.Dist
			else math.max(spectateState.A.Dist, spectateState.B.Dist)
		local focusSpeed = if spectateState.Focus == "A"
			then spectateState.A.Speed
			elseif spectateState.Focus == "B" then spectateState.B.Speed
			else math.max(spectateState.A.Speed, spectateState.B.Speed)
		local targetCam = focusDist + math.clamp(focusSpeed * 0.04, 0, 8.5)
		camWorldX = camWorldX + (targetCam - camWorldX) * math.min(1, clampedDt * 12)

		if spectateState.TreeStartTime > 0 then
			local tTree = workspace:GetServerTimeNow() - spectateState.TreeStartTime
			if tTree >= 2.2 then
				world2D.SetTreeState(3, true, false)
			elseif tTree >= 1.7 then
				world2D.SetTreeState(3, false, false)
			elseif tTree >= 1.2 then
				world2D.SetTreeState(2, false, false)
			elseif tTree >= 0.7 then
				world2D.SetTreeState(1, false, false)
			end
		end

		world2D.RenderRace({
			CamWorldX = camWorldX,
			TargetDistFt = spectateState.TargetDistFt,
			PlayerDistFt = spectateState.A.Dist,
			PlayerSpeedFtSec = spectateState.A.Speed,
			PlayerPitchDeg = spectateState.A.Pitch,
			PlayerWheelAngle = spectateState.A.Wheel,
			PlayerWheelspin = spectateState.A.Spin,
			PlayerBackfire = spectateState.A.Backfire,
			PlayerNosActive = spectateState.A.Nos,
			PlayerBraking = spectateState.A.Braking,
			AIDistFt = spectateState.B.Dist,
			AISpeedFtSec = spectateState.B.Speed,
			AIPitchDeg = spectateState.B.Pitch,
			AIWheelAngle = spectateState.B.Wheel,
			AIWheelspin = spectateState.B.Spin,
			AINosActive = spectateState.B.Nos,
			AIBraking = spectateState.B.Braking,
			ShakeX = 0,
			ShakeY = 0,
			Dt = clampedDt,
		})
		return
	end

	-- DRAG RACING MODES (BURNOUT, STAGING, RACING, FINISHED)
	local throttle = math.clamp(math.max(if (keyGas or uiGas) then 1 else 0, padGas), 0, 1)
	local nosHeld = (keyNos or uiNos or padNosL2 or padNosBtn)
	local sim = raceSession.Sim

	if raceSession.BackfireTimer > 0 then
		raceSession.BackfireTimer = math.max(0, raceSession.BackfireTimer - clampedDt)
	end
	if raceSession.ShiftFlashTimer > 0 then
		raceSession.ShiftFlashTimer = math.max(0, raceSession.ShiftFlashTimer - clampedDt)
	end

	local renderPlayerDist = sim.DistanceFt
	local renderPlayerPitch = raceSession.PitchDeg
	local renderPlayerSpin = 0.0
	local renderPlayerBackfire = false
	local renderPlayerNos = false
	local renderPlayerBrake = false
	local renderAIPitch = 0.0
	local renderAIBrake = false

	local isPvP = (raceSession.RaceMode == "PVP")
	local isHumanPvP = isPvP and pvpMatch.Active and (not pvpMatch.IsPracticeBot)

	if mode == "BURNOUT" then
		raceSession.BurnoutTimer += clampedDt
		sim.Gear = 0
		local activeTuning = GameConfig.GetCarSlot(profile).Tuning
		CarPhysics.Step(sim, stats, activeTuning, throttle, false, clampedDt, raceSession.Track)
		sim.DistanceFt = 0
		sim.SpeedFtSec = 0

		local burnoutSpin = 0
		if throttle > 0.2 then
			sim.TireTemp = math.min(100, sim.TireTemp + (34 * throttle) * clampedDt)
			burnoutSpin = 0.92
			raceSession.PlayerWheelAngle += 58 * clampedDt
			camShake = math.max(camShake, 0.14)
		else
			sim.TireTemp = math.max(22, sim.TireTemp - 6 * clampedDt)
		end

		renderPlayerDist = BURNOUT_X
		renderPlayerPitch = if throttle > 0.2 then (1.6 + math.sin(os.clock() * 44) * 0.4) else 0
		renderPlayerSpin = burnoutSpin
		renderPlayerBackfire = sim.RevLimiterHit
		renderPlayerBrake = true
		renderAIBrake = true

		local timeLeft = if isPvP and pvpMatch.Active
			then math.max(0, pvpMatch.BurnoutEndTime - workspace:GetServerTimeNow())
			else (BURNOUT_MAX_TIME - raceSession.BurnoutTimer)
		raceHud.UpdateBurnout(sim.TireTemp, timeLeft)
		SoundController.UpdatePlayerEngine(sim.RPM, stats.IdleRPM, stats.Redline, throttle, "BURNOUT", sim.RevLimiterHit, burnoutSpin, false, clampedDt)
		if not isHumanPvP then
			SoundController.UpdateAIEngine(true, 12, 17, clampedDt)
		end
		InputResponsive.SetContinuousRumble(burnoutSpin * 0.28, burnoutSpin * 0.35)

		if timeLeft <= 0 then
			stageFromBurnout()
		end
	elseif mode == "STAGING" then
		raceSession.StageTimer += clampedDt
		-- Keep car in Neutral while staging so player can rev & spool turbo!
		sim.Gear = 0
		local activeTuning = GameConfig.GetCarSlot(profile).Tuning
		CarPhysics.Step(sim, stats, activeTuning, throttle, false, clampedDt, raceSession.Track)
		sim.DistanceFt = 0
		sim.SpeedFtSec = 0

		local t = raceSession.StageTimer
		local waitForPvPSync = false
		if isPvP and pvpMatch.Active then
			if pvpMatch.TreeStartTime <= 0 then
				waitForPvPSync = true
				t = 0
			else
				t = workspace:GetServerTimeNow() - pvpMatch.TreeStartTime
			end
		end

		if waitForPvPSync or t < 0.7 then
			raceHud.SetTreeState(0, false, false)
			world2D.SetTreeState(0, false, false)
		elseif t < 1.35 then
			raceHud.SetTreeState(1, false, false)
			world2D.SetTreeState(1, false, false)
			if raceSession.LastTreeStage < 1 then
				raceSession.LastTreeStage = 1
				SoundController.PlayTreeAmber(1)
			end
		elseif t < 2.0 then
			raceHud.SetTreeState(2, false, false)
			world2D.SetTreeState(2, false, false)
			if raceSession.LastTreeStage < 2 then
				raceSession.LastTreeStage = 2
				SoundController.PlayTreeAmber(2)
			end
		elseif t < 2.65 then
			raceHud.SetTreeState(3, false, false)
			world2D.SetTreeState(3, false, false)
			if raceSession.LastTreeStage < 3 then
				raceSession.LastTreeStage = 3
				SoundController.PlayTreeAmber(3)
			end
		else
			-- GREEN LIGHT!
			raceHud.SetTreeState(3, true, false)
			world2D.SetTreeState(3, true, false)
			if raceSession.LastTreeStage < 4 then
				raceSession.LastTreeStage = 4
				SoundController.PlayTreeGreen()
			end
			mode = "RACING"
			raceSession.ElapsedTime = if isPvP and pvpMatch.GreenTime > 0
				then math.max(0, workspace:GetServerTimeNow() - pvpMatch.GreenTime)
				else 0

			if raceSession.IsAuto then
				sim.Gear = 1
				raceSession.Launched = true
				raceSession.ReactionTime = 0.045
				camShake = 0.55
				SoundController.PlayLaunch()
				InputResponsive.PulseHaptic(0.65, 0.35, 0.16)
				raceHud.ShowCallout("GO! GO! GO!", Color3.fromRGB(70, 255, 130))
			else
				local goHint = if layoutSt.InputMode == "Touch"
					then "GREEN! TAP SHIFT+ NOW!"
					else string.format("GREEN! TAP [%s] / SHIFT+ NOW!", InputResponsive.GetGlyph("SHIFT_UP", layoutSt))
				raceHud.ShowCallout(goHint, Color3.fromRGB(70, 255, 130))
			end
		end

		renderPlayerDist = 0
		renderPlayerPitch = if throttle > 0.5 then math.sin(os.clock() * 48) * 0.55 else 0
		renderPlayerBackfire = sim.RevLimiterHit
		renderPlayerBrake = true
		renderAIBrake = true

		SoundController.UpdatePlayerEngine(sim.RPM, stats.IdleRPM, stats.Redline, throttle, "STAGING", sim.RevLimiterHit, 0, false, clampedDt)
		if not isHumanPvP then
			SoundController.UpdateAIEngine(true, 18, 0, clampedDt)
		end
		InputResponsive.SetContinuousRumble(if sim.RevLimiterHit then 0.22 else throttle * 0.08, if sim.RevLimiterHit then 0.25 else 0)
	elseif mode == "RACING" then
		raceSession.ElapsedTime += clampedDt

		if raceSession.ElapsedTime > 1.8 then
			raceHud.SetTreeVisible(false)
		end

		-- Auto-transmission shifting logic
		if raceSession.IsAuto and sim.Gear >= 1 and sim.Gear < 6 then
			if sim.RPM >= stats.Redline * 0.915 then
				doShiftUp()
			end
		end

		-- Physics step (with active track surface & aero modifiers!)
		local activeTuning = GameConfig.GetCarSlot(profile).Tuning
		CarPhysics.Step(sim, stats, activeTuning, throttle, nosHeld, clampedDt, raceSession.Track)

		-- Record splits & update live Story Specialty Challenge objective feedback!
		if raceSession.SixtyFtTime == 0 and sim.DistanceFt >= 60 then
			raceSession.SixtyFtTime = raceSession.ElapsedTime
			if raceSession.RaceMode == "STORY" and raceSession.StoryEvent and raceSession.StoryEvent.Type == "WET_LAUNCH" then
				local max60 = (raceSession.StoryEvent.Challenge and raceSession.StoryEvent.Challenge.MaxSixtyFt) or 2.35
				local hit = raceSession.SixtyFtTime <= max60
				raceHud.SetObjective(
					string.format("60FT SPLIT: %.3fs / %.2fs %s", raceSession.SixtyFtTime, max60, if hit then "[PASS!]" else "[MISSED]"),
					if hit then Color3.fromRGB(75, 250, 140) else Color3.fromRGB(255, 95, 100)
				)
			end
		end
		local speedMPH = sim.SpeedFtSec * 0.681818
		if speedMPH > raceSession.TrapMPH then
			raceSession.TrapMPH = speedMPH
		end
		if raceSession.RaceMode == "STORY" and raceSession.StoryEvent then
			local evType = raceSession.StoryEvent.Type
			if evType == "TOP_SPEED_TRAP" then
				local minMPH = (raceSession.StoryEvent.Challenge and raceSession.StoryEvent.Challenge.MinTrapMPH) or 155
				local hit = raceSession.TrapMPH >= minMPH
				raceHud.SetObjective(
					string.format("SPEED TRAP: %.0f / %d MPH %s", raceSession.TrapMPH, minMPH, if hit then "[TARGET HIT!]" else ""),
					if hit then Color3.fromRGB(75, 250, 140) else Color3.fromRGB(255, 225, 90)
				)
			elseif evType == "DIAL_IN" and raceSession.StoryEvent.Challenge then
				local dMin = raceSession.StoryEvent.Challenge.DialMinET or 10.0
				local dMax = raceSession.StoryEvent.Challenge.DialMaxET or 14.0
				local tNow = raceSession.ElapsedTime
				local inWin = (tNow >= dMin and tNow <= dMax)
				local over = (tNow > dMax)
				raceHud.SetObjective(
					string.format("DIAL-IN: %.2fs - %.2fs (NOW %.2fs)", dMin, dMax, tNow),
					if inWin then Color3.fromRGB(75, 250, 140) elseif over then Color3.fromRGB(255, 95, 100) else Color3.fromRGB(255, 225, 90)
				)
			end
		end

		-- Update opponent position: Community Ghost telemetry, AI curve, or live human PvP!
		if not isHumanPvP then
			local aiDist, aiSpeed, aiNos, aiSpin = 0, 0, false, 0
			if raceSession.RaceMode == "GHOST" and raceSession.GhostData and type(raceSession.GhostData.Samples) == "table" and #raceSession.GhostData.Samples >= 2 then
				local samples = raceSession.GhostData.Samples
				local tNow = raceSession.ElapsedTime
				local sA, sB = samples[1], samples[#samples]
				for i = 1, #samples - 1 do
					if tNow >= (samples[i].t or 0) and tNow <= (samples[i + 1].t or 0) then
						sA, sB = samples[i], samples[i + 1]
						break
					end
				end
				if tNow >= (samples[#samples].t or 0) then
					sA, sB = samples[#samples], samples[#samples]
				end
				local span = math.max(0.001, (sB.t or 0) - (sA.t or 0))
				local alpha = math.clamp((tNow - (sA.t or 0)) / span, 0, 1)
				aiDist = (sA.d or 0) + ((sB.d or 0) - (sA.d or 0)) * alpha
				local gMph = (sA.m or 0) + ((sB.m or 0) - (sA.m or 0)) * alpha
				aiSpeed = gMph / 0.681818
				aiNos = (sA.n == 1)
				aiSpin = if tNow < 0.75 and aiSpeed > 8 then 0.35 else 0
			elseif raceSession.AIPlan then
				aiDist, aiSpeed, aiNos, aiSpin = CarPhysics.EvaluateAIAtTime(raceSession.AIPlan, raceSession.ElapsedTime)
			else
				aiDist, aiSpeed = CarPhysics.ComputeAIDistance(raceSession.ElapsedTime, raceSession.OpponentET, raceSession.TargetDistFt)
			end
			raceSession.AIDistFt = aiDist
			raceSession.AISpeedFtSec = aiSpeed
			raceSession.AINosActive = aiNos
			raceSession.AIWheelspin = aiSpin
			raceSession.AIWheelAngle += (aiSpeed / 1.5) * clampedDt
			if aiSpin > 0.1 then
				raceSession.AIWheelAngle += aiSpin * 20 * clampedDt
			end
			renderAIPitch = if aiSpeed < 5 then 0 elseif aiNos then 3.4 elseif aiSpin > 0.15 then 3.0 else 1.2
		end

		-- Advance player wheel rotations & launch squat pitch
		local pWheelRad = playerSprite and playerSprite.WheelRadius or 1.5
		raceSession.PlayerWheelAngle += (sim.SpeedFtSec / pWheelRad) * clampedDt
		if sim.Wheelspin > 0.1 then
			raceSession.PlayerWheelAngle += sim.Wheelspin * 26 * clampedDt
		end

		local targetPitch = 0
		if sim.Gear >= 1 and throttle > 0.5 then
			targetPitch = math.clamp(1.2 + (sim.Wheelspin * 3.8) + (if sim.NosActive then 2.6 else 0) + (if sim.ShiftBoostTimer > 0 then 2.0 else 0), 0, 6.8)
		end
		raceSession.PitchDeg = raceSession.PitchDeg + (targetPitch - raceSession.PitchDeg) * math.min(1, clampedDt * 10)

		if sim.NosActive then
			camShake = math.max(camShake, 0.22)
		end

		renderPlayerDist = sim.DistanceFt
		renderPlayerPitch = raceSession.PitchDeg
		renderPlayerSpin = sim.Wheelspin
		renderPlayerBackfire = sim.RevLimiterHit or (raceSession.BackfireTimer > 0)
		renderPlayerNos = sim.NosActive

		-- Compact 10Hz telemetry sampler (used by Tournament Finals Replays & Community Ghosts)
		if raceSession.ElapsedTime - raceSession.LastReplaySampleT >= 0.10 and #raceSession.ReplaySamples < 180 then
			raceSession.LastReplaySampleT = raceSession.ElapsedTime
			table.insert(raceSession.ReplaySamples, {
				t = math.floor(raceSession.ElapsedTime * 100 + 0.5) / 100,
				pd = math.floor(sim.DistanceFt * 10 + 0.5) / 10,
				od = math.floor(raceSession.AIDistFt * 10 + 0.5) / 10,
				pm = math.floor(sim.SpeedFtSec * 0.681818 + 0.5),
				om = math.floor(raceSession.AISpeedFtSec * 0.681818 + 0.5),
				pg = sim.Gear,
				pn = if sim.NosActive then 1 else 0,
			})
		end

		-- Check Finish Line!
		if sim.DistanceFt >= raceSession.TargetDistFt then
			raceSession.PlayerFinishET = raceSession.ElapsedTime
			finishRace(false)
		end

		SoundController.UpdatePlayerEngine(sim.RPM, stats.IdleRPM, stats.Redline, throttle, "RACING", sim.RevLimiterHit, sim.Wheelspin, sim.NosActive, clampedDt)
		if not isHumanPvP then
			SoundController.UpdateAIEngine(true, raceSession.AISpeedFtSec, sim.DistanceFt - raceSession.AIDistFt, clampedDt)
		end
		local rumbleL = math.clamp(sim.Wheelspin * 0.45 + (if sim.NosActive then 0.20 else 0), 0, 0.8)
		local rumbleS = math.clamp((if sim.NosActive then 0.42 else 0) + (if sim.RevLimiterHit then 0.28 else 0) + sim.Wheelspin * 0.2, 0, 0.85)
		InputResponsive.SetContinuousRumble(rumbleL, rumbleS)
	elseif mode == "FINISHED" then
		-- Coast to a smooth brake stop past the finish line
		sim.SpeedFtSec = math.max(0, sim.SpeedFtSec - 95 * clampedDt)
		sim.DistanceFt += sim.SpeedFtSec * clampedDt
		raceSession.PlayerWheelAngle += (sim.SpeedFtSec / 1.5) * clampedDt
		raceSession.PitchDeg = raceSession.PitchDeg + (-1.8 - raceSession.PitchDeg) * math.min(1, clampedDt * 6)

		if not isHumanPvP then
			raceSession.AISpeedFtSec = math.max(0, raceSession.AISpeedFtSec - 95 * clampedDt)
			raceSession.AIDistFt += raceSession.AISpeedFtSec * clampedDt
			raceSession.AIWheelAngle += (raceSession.AISpeedFtSec / 1.5) * clampedDt
			renderAIBrake = (raceSession.AISpeedFtSec > 5)
		end

		renderPlayerDist = sim.DistanceFt
		renderPlayerPitch = if sim.SpeedFtSec > 5 then raceSession.PitchDeg else 0
		renderPlayerBrake = (sim.SpeedFtSec > 5)

		local coastRPM = stats.IdleRPM + math.clamp(sim.SpeedFtSec / 220, 0, 1) * (stats.Redline - stats.IdleRPM) * 0.55
		SoundController.UpdatePlayerEngine(coastRPM, stats.IdleRPM, stats.Redline, 0, "FINISHED", false, 0, false, clampedDt)
		if not isHumanPvP then
			SoundController.UpdateAIEngine(raceSession.AISpeedFtSec > 4, raceSession.AISpeedFtSec, sim.DistanceFt - raceSession.AIDistFt, clampedDt)
		end
	end

	-- Online Human PvP: Smooth 60 FPS interpolation of opponent telemetry + 20 Hz outbound relay!
	if isHumanPvP then
		local nowClk = os.clock()
		local packetAge = nowClk - pvpMatch.LastPacketAt
		if packetAge < 0.65 then
			pvpMatch.RemoteTargetDist += pvpMatch.RemoteSpeed * clampedDt
		end
		local blend = math.min(1, clampedDt * 16)
		raceSession.AIDistFt = raceSession.AIDistFt + (pvpMatch.RemoteTargetDist - raceSession.AIDistFt) * blend
		raceSession.AISpeedFtSec = pvpMatch.RemoteSpeed
		raceSession.AINosActive = pvpMatch.RemoteNos
		raceSession.AIWheelspin = pvpMatch.RemoteSpin
		raceSession.AIWheelAngle += (pvpMatch.RemoteSpeed / 1.5) * clampedDt
		if pvpMatch.RemoteSpin > 0.1 then
			raceSession.AIWheelAngle += pvpMatch.RemoteSpin * 24 * clampedDt
		end
		renderAIPitch = pvpMatch.RemotePitch
		renderAIBrake = pvpMatch.RemoteBraking
		SoundController.UpdateAIEngine(
			(mode == "BURNOUT" or mode == "STAGING" or mode == "RACING" or pvpMatch.RemoteSpeed > 4),
			math.max(if mode == "STAGING" then 18 else 0, pvpMatch.RemoteSpeed),
			renderPlayerDist - raceSession.AIDistFt,
			clampedDt
		)

		if (nowClk - pvpMatch.LastTelemetrySent) >= 0.05 then
			pvpMatch.LastTelemetrySent = nowClk
			PvPTelemetry:FireServer({
				MatchId = pvpMatch.MatchId,
				DistFt = renderPlayerDist,
				SpeedFtSec = sim.SpeedFtSec,
				PitchDeg = renderPlayerPitch,
				Wheelspin = renderPlayerSpin,
				NosActive = renderPlayerNos,
				Backfire = renderPlayerBackfire,
				Braking = renderPlayerBrake,
				TireTemp = sim.TireTemp,
			})
		end
	end

	-- Update HUD Telemetry
	raceHud.UpdateTelemetry({
		ElapsedTime = raceSession.ElapsedTime,
		PlayerProgress = sim.DistanceFt / raceSession.TargetDistFt,
		AIProgress = raceSession.AIDistFt / raceSession.TargetDistFt,
		RPM = sim.RPM,
		Redline = stats.Redline,
		Gear = sim.Gear,
		SpeedMPH = sim.SpeedFtSec * 0.681818,
		BoostPSI = sim.BoostPSI,
		MaxPSI = stats.MaxPSI,
		NosRemaining = sim.NosRemaining,
		NosDuration = stats.NosDuration,
	})

	-- Smooth 2D Side-Scrolling Camera with speed lookahead!
	local speedLookAhead = math.clamp(sim.SpeedFtSec * 0.045, 0, 9.5)
	local targetCamX = renderPlayerDist + speedLookAhead
	camWorldX = camWorldX + (targetCamX - camWorldX) * math.min(1, clampedDt * 12)

	world2D.RenderRace({
		CamWorldX = camWorldX,
		TargetDistFt = raceSession.TargetDistFt,
		PlayerDistFt = renderPlayerDist,
		PlayerSpeedFtSec = sim.SpeedFtSec,
		PlayerPitchDeg = renderPlayerPitch,
		PlayerWheelAngle = raceSession.PlayerWheelAngle,
		PlayerWheelspin = renderPlayerSpin,
		PlayerBackfire = renderPlayerBackfire,
		PlayerNosActive = renderPlayerNos,
		PlayerBraking = renderPlayerBrake,
		PlayerRPMRatio = if stats.Redline > 0 then (sim.RPM / stats.Redline) else 0,
		PlayerBoostRatio = if stats.MaxPSI > 0 then math.clamp(sim.BoostPSI / stats.MaxPSI, 0, 1) else 0,
		PlayerTireTemp = sim.TireTemp,
		PlayerShiftFlash = raceSession.ShiftFlashTimer > 0,
		AIDistFt = raceSession.AIDistFt,
		AISpeedFtSec = raceSession.AISpeedFtSec,
		AIPitchDeg = renderAIPitch,
		AIWheelAngle = raceSession.AIWheelAngle,
		AIWheelspin = raceSession.AIWheelspin,
		AINosActive = raceSession.AINosActive,
		AIBraking = renderAIBrake,
		ShakeX = shakeX,
		ShakeY = shakeY,
		Dt = clampedDt,
	})
end)

---------------------------------------------------------------------
-- BOOTSTRAP: FETCH PROFILE & LAUNCH INTO MAIN MENU
---------------------------------------------------------------------
task.spawn(function()
	local ok, data = pcall(function()
		return GetPlayerData:InvokeServer()
	end)
	if ok and type(data) == "table" then
		profile = data
	end
	local tOk, tData = pcall(function()
		return GetTournamentState:InvokeServer()
	end)
	if tOk and type(tData) == "table" then
		activeTournament = tData
		garageUi.SetTournamentState(activeTournament, false)
	end
	local sOk, sData = pcall(function()
		return GetStorySeriesState:InvokeServer()
	end)
	if sOk and type(sData) == "table" then
		activeStorySeries = sData
		garageUi.SetStorySeriesState(activeStorySeries)
	end
	stats = CarPhysics.ComputeStats(profile)
	syncProfileToUI()
	refreshLiveOpsState()
	enterScreen("MAIN_MENU")
end)

return true
