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
local SubmitRaceResult = Remotes:WaitForChild("SubmitRaceResult") :: RemoteFunction
local StartTournament = Remotes:WaitForChild("StartTournament") :: RemoteFunction
local GetTournamentState = Remotes:WaitForChild("GetTournamentState") :: RemoteFunction
local AbandonTournament = Remotes:WaitForChild("AbandonTournament") :: RemoteFunction
local StartStoryEvent = Remotes:WaitForChild("StartStoryEvent") :: RemoteFunction
local GetStorySeriesState = Remotes:WaitForChild("GetStorySeriesState") :: RemoteFunction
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
local mode: "MENU" | "GARAGE" | "SHOP" | "DYNO" | "BURNOUT" | "STAGING" | "RACING" | "FINISHED" = "MENU"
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
	RaceMode = "STANDARD" :: "STANDARD" | "QUICK_RACE" | "TOURNAMENT" | "STORY" | "TEST_DRIVE" | "PVP",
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
	PitchDeg = 0,
	LastTreeStage = 0,
	Sim = CarPhysics.CreateSimState(stats),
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

local function loadTrackBiome(trackId: string)
	if world2D.GetCurrentTrackId() ~= trackId then
		activeTrack = world2D.LoadTrack(trackId)
	else
		activeTrack = GameConfig.GetTrackById(trackId)
	end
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
	raceMode: ("STANDARD" | "QUICK_RACE" | "TOURNAMENT" | "STORY" | "TEST_DRIVE"),
	storyEvent: any?,
	storySeries: any?,
	testDriveCarId: string?
)
	loadTrackBiome(trackId)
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
	raceSession.PitchDeg = 0
	raceSession.LastTreeStage = 0
	raceSession.OpponentET = aiPlan.FinishET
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
		local rNames = { "QF", "SF", "FINALS" }
		headerTag = (rNames[activeTournament.CurrentRound] or "CUP") .. " • " .. headerTag
	elseif raceMode == "QUICK_RACE" then
		headerTag = "MATCH • " .. headerTag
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

	camWorldX = BURNOUT_X
end

local function startRace(opponentId: string, trackId: string, distanceName: string, isAuto: boolean)
	local opp = GameConfig.GetOpponentById(opponentId)
	startRaceWithOpponent(opp, trackId, distanceName, isAuto, "STANDARD")
end

local function startQuickRace(trackId: string, distanceName: string, isAuto: boolean)
	stats = CarPhysics.ComputeStats(profile)
	local matchedOpp = CarPhysics.GenerateQuickRaceOpponent(stats)
	startRaceWithOpponent(matchedOpp, trackId, distanceName, isAuto, "QUICK_RACE")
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
			and ev.PreDialogue
			and #ev.PreDialogue > 0
			and (not res.Series or (res.Series.GameNum or 1) <= 1)

		if shouldShowPre then
			mainMenuUi.SetView("HIDDEN")
			garageUi.SetVisible(false)
			if topBarUi then
				topBarUi.SetVisible(false)
			end
			dialogueUi.Show(ev.PreDialogue, ev.Name, function()
				startRaceWithOpponent(opp, ev.TrackId, ev.DistanceName, isAuto, "STORY", ev, res.Series)
			end)
		else
			startRaceWithOpponent(opp, ev.TrackId, ev.DistanceName, isAuto, "STORY", ev, res.Series)
		end
	end)
end

local function startTournamentHeat(isAuto: boolean)
	if not activeTournament or activeTournament.Status ~= "ACTIVE" then
		garageUi.ShowToast("No active tournament heat!", true)
		return
	end
	local roundList = activeTournament.Rounds[activeTournament.CurrentRound]
	if not roundList then
		return
	end
	local playerHeat: any = nil
	for _, h in ipairs(roundList) do
		if h.IsPlayerHeat then
			playerHeat = h
			break
		end
	end
	if not playerHeat or not playerHeat.B then
		garageUi.ShowToast("Bracket matchup not ready.", true)
		return
	end
	local opp = GameConfig.GetOpponentById(tostring(playerHeat.B.OpponentId or "rookie"))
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
			})
		end)

		if ok and res and res.Success then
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
				if (sout.RepGain or 0) > 0 then
					table.insert(bLines, string.format("REPUTATION:     +%d REP", sout.RepGain))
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
		InputResponsive.PulseHaptic(0.65, 0.35, 0.16)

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
		SoundController.PlayShift(preShiftBoost, quality == "PERFECT")

		if quality == "PERFECT" then
			raceSession.PerfectShifts += 1
			sim.ShiftBoostTimer = 0.45
			camShake = 0.5
			InputResponsive.PulseHaptic(0.25, 0.55, 0.10)
			raceHud.ShowCallout("PERFECT SHIFT! +$120", Color3.fromRGB(75, 255, 135))
		elseif quality == "GOOD" then
			sim.ShiftBoostTimer = 0.2
			camShake = 0.25
			InputResponsive.PulseHaptic(0.12, 0.22, 0.06)
			raceHud.ShowCallout("GOOD SHIFT", Color3.fromRGB(145, 220, 255))
		elseif quality == "OVERREV" then
			raceHud.ShowCallout("OVER-REV!", Color3.fromRGB(255, 90, 95))
		else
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
			table.insert(
				bonusLines,
				string.format("PVP ELO:        %d (%s%d)%s", math.floor(payload.NewELO or 1000), sign, math.floor(payload.EloDelta or 0), capNote)
			)
			table.insert(bonusLines, "PVP RANK:       " .. tostring(payload.NewRankName or "RACER"))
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

		local primaryText = if payload.Mode == "QUICK_PLAY"
			then "PLAY AGAIN"
			elseif payload.Mode == "PRACTICE_BOT" then "RACE AGAIN"
			else "REMATCH"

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
			NewRecord = payload.NewRecord == true,
			TournamentBanner = tostring(payload.WinReason or "ONLINE PVP RESULT"),
			BonusLines = bonusLines,
			PrimaryButtonText = primaryText,
		})
	end
end)

PvPTelemetry.OnClientEvent:Connect(function(packet: any)
	if not pvpMatch.Active or pvpMatch.IsPracticeBot or type(packet) ~= "table" then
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

topBarUi = TopBarUI.Create(playerGui, {
	OnToggleMute = function()
		return toggleMute()
	end,
	OnOpenStore = function()
		SoundController.PlayMenuClick(false)
		liveOpsUi.OpenModal("STORE", "CASH")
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
			startQuickRace(raceSession.Track.Id, raceSession.DistanceName, raceSession.IsAuto)
		else
			startRace(raceSession.Opponent.Id, raceSession.Track.Id, raceSession.DistanceName, raceSession.IsAuto)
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
	OnStartRace = function(oppId, trackId, distName, isAuto)
		startRace(oppId, trackId, distName, isAuto)
	end,
	OnStartQuickRace = function(trackId, distName, isAuto)
		startQuickRace(trackId, distName, isAuto)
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
			if kc == Enum.KeyCode.ButtonR2 then
				local z = input.Position.Z
				padGas = if z > 0.08 then math.clamp((z - 0.08) / 0.92, 0, 1) else 1.0
			elseif kc == Enum.KeyCode.ButtonR1 or kc == Enum.KeyCode.ButtonA or kc == Enum.KeyCode.DPadUp then
				doShiftUp()
			elseif kc == Enum.KeyCode.ButtonL1 or kc == Enum.KeyCode.ButtonX or kc == Enum.KeyCode.DPadDown then
				doShiftDown()
			elseif kc == Enum.KeyCode.ButtonL2 then
				padNosL2 = true
			elseif kc == Enum.KeyCode.ButtonY then
				padNosBtn = true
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

	-- KEYBOARD CONTROLS
	if gp then
		return
	end
	if kc == Enum.KeyCode.W or kc == Enum.KeyCode.Up then
		keyGas = true
	elseif kc == Enum.KeyCode.E or kc == Enum.KeyCode.Right or kc == Enum.KeyCode.LeftShift then
		doShiftUp()
	elseif kc == Enum.KeyCode.Q or kc == Enum.KeyCode.Left then
		doShiftDown()
	elseif kc == Enum.KeyCode.F or kc == Enum.KeyCode.Space then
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
		if kc == Enum.KeyCode.ButtonR2 then
			local z = input.Position.Z
			padGas = if z > 0.08 then math.clamp((z - 0.08) / 0.92, 0, 1) else 0.0
		elseif kc == Enum.KeyCode.ButtonL2 then
			padNosL2 = (input.Position.Z > 0.25)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local kc = input.KeyCode
	if isGamepadInput(input) then
		if kc == Enum.KeyCode.ButtonR2 then
			padGas = 0.0
		elseif kc == Enum.KeyCode.ButtonL2 then
			padNosL2 = false
		elseif kc == Enum.KeyCode.ButtonY then
			padNosBtn = false
		end
		return
	end

	if kc == Enum.KeyCode.W or kc == Enum.KeyCode.Up then
		keyGas = false
	elseif kc == Enum.KeyCode.F or kc == Enum.KeyCode.Space then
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

	-- DRAG RACING MODES (BURNOUT, STAGING, RACING, FINISHED)
	local throttle = math.clamp(math.max(if (keyGas or uiGas) then 1 else 0, padGas), 0, 1)
	local nosHeld = (keyNos or uiNos or padNosL2 or padNosBtn)
	local sim = raceSession.Sim

	if raceSession.BackfireTimer > 0 then
		raceSession.BackfireTimer = math.max(0, raceSession.BackfireTimer - clampedDt)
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

		-- Update opponent position: AI curve for solo/practice modes, live telemetry for human PvP!
		if not isHumanPvP then
			local aiDist, aiSpeed, aiNos, aiSpin = 0, 0, false, 0
			if raceSession.AIPlan then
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
