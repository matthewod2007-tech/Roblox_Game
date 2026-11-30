--!strict
-- PixelCarClient.luau
-- Main client controller for Pixel Drag Racer: 2.5D camera, garage/dyno mode,
-- 60fps drag racing loop, input handling, and UI coordination.

local GuiService = game:GetService("GuiService")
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
local CarBuilder = require(Modules:WaitForChild("CarBuilder"))
local TrackBuilder = require(Modules:WaitForChild("TrackBuilder"))

local InputResponsive = require(script.Parent:WaitForChild("InputResponsive"))
local RaceHUD = require(script.Parent:WaitForChild("RaceHUD"))
local GarageUI = require(script.Parent:WaitForChild("GarageUI"))
local DialogueUI = require(script.Parent:WaitForChild("DialogueUI"))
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

---------------------------------------------------------------------
-- CLIENT STATE
---------------------------------------------------------------------
local GARAGE_X = -120
local GARAGE_Z = GameConfig.TRACK.LANE_PLAYER_Z
local ROAD_Y = GameConfig.TRACK.ROAD_Y
local BURNOUT_X = -17
local BURNOUT_MAX_TIME = 5.5

local mode: "GARAGE" | "DYNO" | "BURNOUT" | "STAGING" | "RACING" | "FINISHED" = "GARAGE"
local profile: any = GameConfig.CreateDefaultProfile()
local stats = CarPhysics.ComputeStats(profile)
local activeTrack: any = GameConfig.GetTrackById("alpine_highway")
local activeTournament: any = nil
local activeStorySeries: any = nil
local pendingPostDialogue: { lines: any, subtitle: string }? = nil

-- Dedicated local folder for spawned 3D cars
local localCarsFolder = Instance.new("Folder")
localCarsFolder.Name = "LocalRaceCars"
localCarsFolder.Parent = workspace

local playerRig: CarBuilder.CarRig? = nil
local aiRig: CarBuilder.CarRig? = nil

-- Input state
local keyGas = false
local uiGas = false
local padGas = 0.0
local keyNos = false
local uiNos = false
local padNosL2 = false
local padNosBtn = false
local lastGarageTriggerTime = 0

-- Camera state
local camPos = Vector3.new(GARAGE_X + 2, 7.5, 42)
local camLook = Vector3.new(GARAGE_X + 2, 4.0, GARAGE_Z)
local camShake = 0

-- Race runtime state
local raceSession = {
	RaceMode = "STANDARD" :: "STANDARD" | "QUICK_RACE" | "TOURNAMENT" | "STORY",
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
local dialogueUi: any = nil

---------------------------------------------------------------------
-- CAR SPAWNING / VISUAL REFRESH
---------------------------------------------------------------------
local function rebuildPlayerCar()
	if playerRig then
		playerRig:Destroy()
		playerRig = nil
	end
	stats = CarPhysics.ComputeStats(profile)
	local carDef = GameConfig.GetCarById(profile.SelectedCar)
	local slot = GameConfig.GetCarSlot(profile)
	SoundController.SetCarProfile(carDef.Style, slot.Equipped.Engine, stats.MaxPSI, carDef.SoundProfile, stats.ExhaustPitchMod)
	playerRig = CarBuilder.Build({
		CarId = profile.SelectedCar,
		Paint = slot.Cosmetics.Paint,
		RimColor = slot.Cosmetics.RimColor,
		Spoiler = slot.Cosmetics.Spoiler,
		RideHeight = slot.Cosmetics.RideHeight,
		Livery = slot.Cosmetics.Livery,
		UnderglowEnabled = slot.Cosmetics.UnderglowEnabled,
		UnderglowColor = slot.Cosmetics.UnderglowColor,
		TireLettering = slot.Cosmetics.TireLettering,
		ExhaustFlameScale = stats.ExhaustFlameScale,
		TurboVisual = stats.TurboVisual,
		TireVisual = stats.TireVisual,
	}, localCarsFolder)

	if mode == "GARAGE" or mode == "DYNO" then
		playerRig:UpdatePose(GARAGE_X, ROAD_Y, GARAGE_Z, 0, 0)
	else
		playerRig:UpdatePose(raceSession.Sim.DistanceFt, ROAD_Y, GameConfig.TRACK.LANE_PLAYER_Z, 0, 0)
	end
end

local function spawnAICar(opp: any)
	if aiRig then
		aiRig:Destroy()
		aiRig = nil
	end
	aiRig = CarBuilder.Build({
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
	}, localCarsFolder)
	aiRig:UpdatePose(0, ROAD_Y, GameConfig.TRACK.LANE_AI_Z, 0, 0)
end

---------------------------------------------------------------------
-- MODE TRANSITIONS
---------------------------------------------------------------------
local function enterGarage()
	mode = "GARAGE"
	keyGas = false
	uiGas = false
	padGas = 0.0
	keyNos = false
	uiNos = false
	padNosL2 = false
	padNosBtn = false
	dynoTimer = 0
	InputResponsive.StopHaptics()

	if aiRig then
		aiRig:Destroy()
		aiRig = nil
	end

	raceHud.SetVisible(false)
	garageUi.SetVisible(true)
	garageUi.SetDynoDisplay(false)
	garageUi.UpdateProfile(profile)
	task.defer(function()
		if mode == "GARAGE" and not (dialogueUi and dialogueUi.IsVisible()) then
			garageUi.FocusDefault()
		end
	end)

	if playerRig then
		playerRig:SetEffects(0, false, false, false)
		playerRig:UpdatePose(GARAGE_X, ROAD_Y, GARAGE_Z, 0, 0)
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

	local bonusPct = math.floor((sim.LaunchGripBonus - 1) * 100 + 0.5)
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

	if playerRig then
		playerRig:SetEffects(0, false, false, true)
		playerRig:UpdatePose(0, ROAD_Y, GameConfig.TRACK.LANE_PLAYER_Z, 0, 0)
	end
end

local function loadTrackBiome(trackId: string)
	if TrackBuilder.GetCurrentTrackId() ~= trackId then
		activeTrack = TrackBuilder.LoadTrack(trackId)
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
	raceMode: ("STANDARD" | "QUICK_RACE" | "TOURNAMENT" | "STORY"),
	storyEvent: any?,
	storySeries: any?
)
	loadTrackBiome(trackId)
	local validDist = if GameConfig.TrackSupportsDistance(activeTrack.Id, distanceName)
		then distanceName
		else GameConfig.GetTrackDefaultDistance(activeTrack.Id)
	local distFt = GameConfig.TRACK.DISTANCES[validDist] or 1320

	stats = CarPhysics.ComputeStats(profile)
	local aiPlan = CarPhysics.CreateAIRacePlan(opp, validDist, activeTrack)

	raceSession.RaceMode = raceMode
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
	keyGas = false
	uiGas = false
	padGas = 0.0
	keyNos = false
	uiNos = false
	padNosL2 = false
	padNosBtn = false
	GuiService.SelectedObject = nil

	garageUi.SetVisible(false)
	raceHud.SetVisible(true)
	local headerTag = activeTrack.ShortName or activeTrack.Name
	if raceMode == "TOURNAMENT" and activeTournament then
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

	if not playerRig then
		rebuildPlayerCar()
	end
	if playerRig then
		playerRig:SetEffects(0, false, false, true)
		playerRig:UpdatePose(BURNOUT_X, ROAD_Y, GameConfig.TRACK.LANE_PLAYER_Z, 0, 0)
	end
	spawnAICar(opp)

	camPos = Vector3.new(-6, 22.5, 54)
	camLook = Vector3.new(-4, 0.5, 1.2)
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
			garageUi.SetVisible(false)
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

	raceHud.ShowCallout(
		if falseStart then "FALSE START! JUMPED THE LIGHT!" else "FINISH!",
		if falseStart then Color3.fromRGB(255, 70, 80) else Color3.fromRGB(85, 250, 145)
	)

	-- Submit race result to server asynchronously and show time slip
	task.spawn(function()
		local ok, res = pcall(function()
			return SubmitRaceResult:InvokeServer({
				RaceMode = raceSession.RaceMode,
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
			garageUi.UpdateProfile(profile)

			local tBanner: string? = nil
			local crateLabel: string? = nil
			local storyBonusLines: { string }? = nil
			local primaryText = "RACE AGAIN"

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
		-- Shifting out of Neutral before Green = False Start!
		if not raceSession.IsAuto then
			raceHud.SetTreeState(3, false, true)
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
local function exitRaceToGarage(openTab: string?)
	enterGarage()
	if pendingPostDialogue then
		local pd = pendingPostDialogue
		pendingPostDialogue = nil
		dialogueUi.Show(pd.lines, pd.subtitle, function()
			if openTab then
				garageUi.OpenTab(openTab)
			end
		end)
	elseif openTab then
		garageUi.OpenTab(openTab)
	end
end

local function toggleMute(): boolean
	local isMuted = SoundController.ToggleMute()
	if garageUi then
		garageUi.SetMutedVisual(isMuted)
	end
	if raceHud then
		raceHud.SetMutedVisual(isMuted)
	end
	if mode == "GARAGE" or mode == "DYNO" then
		garageUi.ShowToast(if isMuted then "Audio Muted" else "Audio Unmuted", false)
	end
	return isMuted
end

dialogueUi = DialogueUI.Create(playerGui)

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
		if raceSession.RaceMode == "TOURNAMENT" then
			enterGarage()
			if activeTournament then
				garageUi.SetTournamentState(activeTournament, true)
			end
		elseif raceSession.RaceMode == "STORY" and raceSession.StoryEvent then
			if activeStorySeries and activeStorySeries.EventId == raceSession.StoryEvent.Id then
				startStoryEvent(raceSession.StoryEvent.Id, raceSession.IsAuto, true)
			elseif raceSession.LastStoryCompleted then
				exitRaceToGarage("STORY")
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
		exitRaceToGarage(nil)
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
						garageUi.UpdateProfile(profile)
					end
					activeTournament = res.Tournament
					loadTrackBiome(activeTournament.TrackId)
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
		loadTrackBiome(trackId)
		garageUi.ShowToast("Track loaded: " .. activeTrack.Name, false)
	end,
	OnBuyOrEquipUpgrade = function(category, upgradeId)
		task.spawn(function()
			local ok, res = pcall(function()
				return BuyUpgrade:InvokeServer(category, upgradeId)
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					rebuildPlayerCar()
					garageUi.UpdateProfile(profile)
					SoundController.PlayCashRegister()
					garageUi.ShowToast(res.Message or "Part updated!", false)
				else
					garageUi.ShowToast(res.Message or "Cannot purchase part.", true)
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
					rebuildPlayerCar()
					garageUi.UpdateProfile(profile)
					if not owned then
						SoundController.PlayCashRegister()
					end
					garageUi.ShowToast(res.Message or "Car selected!", false)
				else
					garageUi.ShowToast(res.Message or "Not enough cash!", true)
				end
			end
		end)
	end,
	OnSellCar = function(carId)
		task.spawn(function()
			local ok, res = pcall(function()
				return SellCar:InvokeServer(carId)
			end)
			if ok and res then
				if res.Success and res.Profile then
					profile = res.Profile
					rebuildPlayerCar()
					garageUi.UpdateProfile(profile)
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
				rebuildPlayerCar()
				garageUi.UpdateProfile(profile)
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
				garageUi.UpdateProfile(profile)
				garageUi.ShowToast("Gearbox tune saved!", false)
			end
		end)
	end,
	OnStartDyno = function()
		startDynoRun()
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

		if mode == "FINISHED" then
			if kc == Enum.KeyCode.ButtonB and raceHud and raceHud.IsResultsVisible() then
				exitRaceToGarage(nil)
			end
			return
		end

		if mode == "GARAGE" then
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
			elseif kc == Enum.KeyCode.ButtonB then
				garageUi.HandleBack()
			elseif kc == Enum.KeyCode.ButtonY then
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

-- Auto-focus Garage UI if player switches to Gamepad while in Garage
InputResponsive.OnChanged(function(st)
	if st.InputMode == "Gamepad" and mode == "GARAGE" and not (dialogueUi and dialogueUi.IsVisible()) then
		if not GuiService.SelectedObject then
			task.defer(function()
				if mode == "GARAGE" then
					garageUi.FocusDefault()
				end
			end)
		end
	elseif st.InputMode ~= "Gamepad" then
		InputResponsive.StopHaptics()
	end
end)

---------------------------------------------------------------------
-- MAIN 60FPS RENDER LOOP
---------------------------------------------------------------------
RunService.RenderStepped:Connect(function(dt)
	local clampedDt = math.min(dt, 0.05)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 34

	if camShake > 0 then
		camShake = math.max(0, camShake - clampedDt * 2.8)
	end
	local shakeVec = Vector3.new(
		(math.random() - 0.5) * camShake * 0.9,
		(math.random() - 0.5) * camShake * 0.9,
		0
	)

	local layoutSt = InputResponsive.GetState()

	if mode == "GARAGE" then
		TrackBuilder.UpdateWeather(GARAGE_X, false)
		-- Subtle idle engine hum vibration in Garage Bay
		if playerRig then
			local idleBob = math.sin(os.clock() * 22) * 0.08
			playerRig:UpdatePose(GARAGE_X, ROAD_Y, GARAGE_Z, idleBob, 0)
			playerRig:SetEffects(0, false, false, false)
		end
		SoundController.UpdatePlayerEngine(stats.IdleRPM, stats.IdleRPM, stats.Redline, 0, "GARAGE", false, 0, false, clampedDt)
		SoundController.UpdateAIEngine(false, 0, 999, clampedDt)

		local targetPos: Vector3
		local targetLook: Vector3
		if layoutSt.IsPortrait then
			camera.FieldOfView = 42
			local yShift = if garageUi.IsPanelOpen() then 0.6 else 2.6
			targetPos = Vector3.new(GARAGE_X + 1.8, 5.4, 46)
			targetLook = Vector3.new(GARAGE_X + 1.8, yShift, GARAGE_Z - 1.5)
		elseif layoutSt.IsCompact and garageUi.IsPanelOpen() then
			camera.FieldOfView = 35
			targetPos = Vector3.new(GARAGE_X + 7.2, 6.0, 40)
			targetLook = Vector3.new(GARAGE_X + 7.2, 3.2, GARAGE_Z - 1.5)
		else
			camera.FieldOfView = 34
			targetPos = Vector3.new(GARAGE_X + 3.5, 6.2, 38)
			targetLook = Vector3.new(GARAGE_X + 3.5, 3.4, GARAGE_Z - 1.5)
		end
		camPos = camPos:Lerp(targetPos, math.min(1, clampedDt * 6))
		camLook = camLook:Lerp(targetLook, math.min(1, clampedDt * 6))
		camera.CFrame = CFrame.lookAt(camPos, camLook)
		return
	end

	if mode == "DYNO" then
		TrackBuilder.UpdateWeather(GARAGE_X, false)
		camera.FieldOfView = if layoutSt.IsPortrait then 42 else 34
		dynoTimer += clampedDt
		local pullDur = 3.2
		if dynoTimer < pullDur then
			local prog = dynoTimer / pullDur
			local simRPM = stats.IdleRPM + (stats.Redline - stats.IdleRPM) * prog
			local liveWHP = math.floor(stats.TotalHP * CarPhysics.GetPowerCurve(prog))
			dynoWheelAngle += (20 + prog * 70) * clampedDt
			local squat = 1.2 + prog * 3.0 + math.sin(os.clock() * 35) * 0.25
			if playerRig then
				playerRig:UpdatePose(GARAGE_X, ROAD_Y, GARAGE_Z, squat, dynoWheelAngle)
				playerRig:SetEffects(if prog > 0.6 then 0.35 else 0, prog > 0.88, false, false)
			end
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
			if playerRig then
				playerRig:UpdatePose(GARAGE_X, ROAD_Y, GARAGE_Z, 0.1, dynoWheelAngle)
				playerRig:SetEffects(0, false, false, true)
			end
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

		local dynoZ = if layoutSt.IsPortrait then 44 else 34
		local targetPos = Vector3.new(GARAGE_X + 1.5, 5.8, dynoZ)
		local targetLook = Vector3.new(GARAGE_X + 1.5, 3.2, GARAGE_Z - 1)
		camPos = camPos:Lerp(targetPos, math.min(1, clampedDt * 6))
		camLook = camLook:Lerp(targetLook, math.min(1, clampedDt * 6))
		camera.CFrame = CFrame.lookAt(camPos + shakeVec, camLook)
		return
	end

	-- DRAG RACING MODES (BURNOUT, STAGING, RACING, FINISHED)
	local throttle = math.clamp(math.max(if (keyGas or uiGas) then 1 else 0, padGas), 0, 1)
	local nosHeld = (keyNos or uiNos or padNosL2 or padNosBtn)
	local sim = raceSession.Sim

	if raceSession.BackfireTimer > 0 then
		raceSession.BackfireTimer = math.max(0, raceSession.BackfireTimer - clampedDt)
	end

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

		if playerRig then
			local squat = if throttle > 0.2 then 1.4 + math.sin(os.clock() * 44) * 0.35 else 0
			playerRig:UpdatePose(BURNOUT_X, ROAD_Y, GameConfig.TRACK.LANE_PLAYER_Z, squat, raceSession.PlayerWheelAngle)
			playerRig:SetEffects(burnoutSpin, sim.RevLimiterHit, false, true)
		end

		local timeLeft = BURNOUT_MAX_TIME - raceSession.BurnoutTimer
		raceHud.UpdateBurnout(sim.TireTemp, timeLeft)
		SoundController.UpdatePlayerEngine(sim.RPM, stats.IdleRPM, stats.Redline, throttle, "BURNOUT", sim.RevLimiterHit, burnoutSpin, false, clampedDt)
		SoundController.UpdateAIEngine(true, 12, 17, clampedDt)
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
		if t < 0.7 then
			raceHud.SetTreeState(0, false, false)
		elseif t < 1.35 then
			raceHud.SetTreeState(1, false, false)
			if raceSession.LastTreeStage < 1 then
				raceSession.LastTreeStage = 1
				SoundController.PlayTreeAmber(1)
			end
		elseif t < 2.0 then
			raceHud.SetTreeState(2, false, false)
			if raceSession.LastTreeStage < 2 then
				raceSession.LastTreeStage = 2
				SoundController.PlayTreeAmber(2)
			end
		elseif t < 2.65 then
			raceHud.SetTreeState(3, false, false)
			if raceSession.LastTreeStage < 3 then
				raceSession.LastTreeStage = 3
				SoundController.PlayTreeAmber(3)
			end
		else
			-- GREEN LIGHT!
			raceHud.SetTreeState(3, true, false)
			if raceSession.LastTreeStage < 4 then
				raceSession.LastTreeStage = 4
				SoundController.PlayTreeGreen()
			end
			mode = "RACING"
			raceSession.ElapsedTime = 0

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

		if playerRig then
			local revShake = if throttle > 0.5 then math.sin(os.clock() * 48) * 0.45 else 0
			playerRig:UpdatePose(0, ROAD_Y, GameConfig.TRACK.LANE_PLAYER_Z, revShake, 0)
			playerRig:SetEffects(0, sim.RevLimiterHit, false, true)
		end

		SoundController.UpdatePlayerEngine(sim.RPM, stats.IdleRPM, stats.Redline, throttle, "STAGING", sim.RevLimiterHit, 0, false, clampedDt)
		SoundController.UpdateAIEngine(true, 18, 0, clampedDt)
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

		-- Update AI opponent position along its realistic AIProfile curve (RT, Launch vs Top-End, NOS surge!)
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

		-- Advance wheel rotations & launch squat pitch
		local pWheelRad = playerRig and playerRig.WheelRadius or 1.5
		raceSession.PlayerWheelAngle += (sim.SpeedFtSec / pWheelRad) * clampedDt
		if sim.Wheelspin > 0.1 then
			raceSession.PlayerWheelAngle += sim.Wheelspin * 26 * clampedDt
		end
		raceSession.AIWheelAngle += (aiSpeed / 1.5) * clampedDt
		if aiSpin > 0.1 then
			raceSession.AIWheelAngle += aiSpin * 20 * clampedDt
		end

		local targetPitch = 0
		if sim.Gear >= 1 and throttle > 0.5 then
			targetPitch = math.clamp(1.2 + (sim.Wheelspin * 3.5) + (if sim.NosActive then 2.4 else 0) + (if sim.ShiftBoostTimer > 0 then 1.8 else 0), 0, 6.2)
		end
		raceSession.PitchDeg = raceSession.PitchDeg + (targetPitch - raceSession.PitchDeg) * math.min(1, clampedDt * 10)

		if sim.NosActive then
			camShake = math.max(camShake, 0.22)
		end

		if playerRig then
			playerRig:UpdatePose(sim.DistanceFt, ROAD_Y, GameConfig.TRACK.LANE_PLAYER_Z, raceSession.PitchDeg, raceSession.PlayerWheelAngle)
			playerRig:SetEffects(sim.Wheelspin, sim.RevLimiterHit or raceSession.BackfireTimer > 0, sim.NosActive, false)
		end
		if aiRig then
			local aiSquat = if aiSpeed < 5 then 0 elseif aiNos then 3.2 elseif aiSpin > 0.15 then 2.8 else 1.1
			aiRig:UpdatePose(aiDist, ROAD_Y, GameConfig.TRACK.LANE_AI_Z, aiSquat, raceSession.AIWheelAngle)
			aiRig:SetEffects(aiSpin, false, aiNos, false)
		end

		-- Check Finish Line!
		if sim.DistanceFt >= raceSession.TargetDistFt then
			raceSession.PlayerFinishET = raceSession.ElapsedTime
			finishRace(false)
		end

		SoundController.UpdatePlayerEngine(sim.RPM, stats.IdleRPM, stats.Redline, throttle, "RACING", sim.RevLimiterHit, sim.Wheelspin, sim.NosActive, clampedDt)
		SoundController.UpdateAIEngine(true, aiSpeed, sim.DistanceFt - aiDist, clampedDt)
		local rumbleL = math.clamp(sim.Wheelspin * 0.45 + (if sim.NosActive then 0.20 else 0), 0, 0.8)
		local rumbleS = math.clamp((if sim.NosActive then 0.42 else 0) + (if sim.RevLimiterHit then 0.28 else 0) + sim.Wheelspin * 0.2, 0, 0.85)
		InputResponsive.SetContinuousRumble(rumbleL, rumbleS)
	elseif mode == "FINISHED" then
		-- Coast to a smooth brake stop past the finish line
		sim.SpeedFtSec = math.max(0, sim.SpeedFtSec - 95 * clampedDt)
		sim.DistanceFt += sim.SpeedFtSec * clampedDt
		raceSession.PlayerWheelAngle += (sim.SpeedFtSec / 1.5) * clampedDt
		raceSession.PitchDeg = raceSession.PitchDeg + (-1.5 - raceSession.PitchDeg) * math.min(1, clampedDt * 6)
		if playerRig then
			playerRig:UpdatePose(sim.DistanceFt, ROAD_Y, GameConfig.TRACK.LANE_PLAYER_Z, if sim.SpeedFtSec > 5 then raceSession.PitchDeg else 0, raceSession.PlayerWheelAngle)
			playerRig:SetEffects(0, false, false, sim.SpeedFtSec > 5)
		end

		raceSession.AISpeedFtSec = math.max(0, raceSession.AISpeedFtSec - 95 * clampedDt)
		raceSession.AIDistFt += raceSession.AISpeedFtSec * clampedDt
		raceSession.AIWheelAngle += (raceSession.AISpeedFtSec / 1.5) * clampedDt
		if aiRig then
			aiRig:UpdatePose(raceSession.AIDistFt, ROAD_Y, GameConfig.TRACK.LANE_AI_Z, 0, raceSession.AIWheelAngle)
			aiRig:SetEffects(0, false, false, raceSession.AISpeedFtSec > 5)
		end

		local coastRPM = stats.IdleRPM + math.clamp(sim.SpeedFtSec / 220, 0, 1) * (stats.Redline - stats.IdleRPM) * 0.55
		SoundController.UpdatePlayerEngine(coastRPM, stats.IdleRPM, stats.Redline, 0, "FINISHED", false, 0, false, clampedDt)
		SoundController.UpdateAIEngine(raceSession.AISpeedFtSec > 4, raceSession.AISpeedFtSec, sim.DistanceFt - raceSession.AIDistFt, clampedDt)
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

	-- Smooth 2.5D Side-Scrolling Camera with speed lookahead & portrait-phone framing!
	camera.FieldOfView = if layoutSt.IsPortrait then 42 else 28
	local speedLookAhead = math.clamp(sim.SpeedFtSec * 0.085, 0, 18)
	local baseX = if mode == "BURNOUT" then BURNOUT_X else sim.DistanceFt
	local camX = baseX + (if layoutSt.IsPortrait then 4 else 7) + speedLookAhead
	local camZ = (if layoutSt.IsPortrait then 66 else 56) + speedLookAhead * 0.25
	local targetCamPos = Vector3.new(camX, 23.5, camZ)
	local targetCamLook = Vector3.new(camX + 2, 0.4, 1.2)
	camPos = camPos:Lerp(targetCamPos, math.min(1, clampedDt * 12))
	camLook = camLook:Lerp(targetCamLook, math.min(1, clampedDt * 12))
	camera.CFrame = CFrame.lookAt(camPos + shakeVec, camLook)

	-- Keep active track weather particles drifting over the active strip section
	TrackBuilder.UpdateWeather(camX, true)
end)

---------------------------------------------------------------------
-- BOOTSTRAP: LOAD DEFAULT TRACK, FETCH PROFILE & ENTER GARAGE
---------------------------------------------------------------------
task.spawn(function()
	loadTrackBiome("alpine_highway")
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
	rebuildPlayerCar()
	enterGarage()
end)

return true
