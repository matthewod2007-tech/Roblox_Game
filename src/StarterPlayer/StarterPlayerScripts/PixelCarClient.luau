--!strict
-- PixelCarClient.luau
-- Main client controller for Pixel Drag Racer: 2.5D camera, garage/dyno mode,
-- 60fps drag racing loop, input handling, and UI coordination.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local CarBuilder = require(Modules:WaitForChild("CarBuilder"))

local RaceHUD = require(script.Parent:WaitForChild("RaceHUD"))
local GarageUI = require(script.Parent:WaitForChild("GarageUI"))
local SoundController = require(script.Parent:WaitForChild("SoundController"))

-- RemoteFunctions
local GetPlayerData = Remotes:WaitForChild("GetPlayerData") :: RemoteFunction
local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade") :: RemoteFunction
local BuyCar = Remotes:WaitForChild("BuyCar") :: RemoteFunction
local SelectCar = Remotes:WaitForChild("SelectCar") :: RemoteFunction
local UpdateCosmetics = Remotes:WaitForChild("UpdateCosmetics") :: RemoteFunction
local UpdateTuning = Remotes:WaitForChild("UpdateTuning") :: RemoteFunction
local SubmitRaceResult = Remotes:WaitForChild("SubmitRaceResult") :: RemoteFunction

---------------------------------------------------------------------
-- CLIENT STATE
---------------------------------------------------------------------
local GARAGE_X = -120
local GARAGE_Z = GameConfig.TRACK.LANE_PLAYER_Z
local ROAD_Y = GameConfig.TRACK.ROAD_Y

local mode: "GARAGE" | "DYNO" | "STAGING" | "RACING" | "FINISHED" = "GARAGE"
local profile: any = GameConfig.CreateDefaultProfile()
local stats = CarPhysics.ComputeStats(profile)

-- Dedicated local folder for spawned 3D cars
local localCarsFolder = Instance.new("Folder")
localCarsFolder.Name = "LocalRaceCars"
localCarsFolder.Parent = workspace

-- Subtle falling pixel-snow volume that follows the highway camera outside the Garage
local snowEmitterPart = Instance.new("Part")
snowEmitterPart.Name = "WinterSnowVolume"
snowEmitterPart.Size = Vector3.new(110, 2, 54)
snowEmitterPart.Transparency = 1
snowEmitterPart.Anchored = true
snowEmitterPart.CanCollide = false
snowEmitterPart.CastShadow = false
snowEmitterPart.CFrame = CFrame.new(12, 22, 0)
snowEmitterPart.Parent = localCarsFolder

local snowParticles = Instance.new("ParticleEmitter")
snowParticles.Name = "HighwaySnow"
snowParticles.Enabled = false
snowParticles.Color = ColorSequence.new(Color3.fromRGB(246, 250, 255))
snowParticles.LightEmission = 0.25
snowParticles.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.22),
	NumberSequenceKeypoint.new(1, 0.16),
})
snowParticles.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.15),
	NumberSequenceKeypoint.new(0.85, 0.2),
	NumberSequenceKeypoint.new(1, 1),
})
snowParticles.Lifetime = NumberRange.new(2.0, 3.2)
snowParticles.Speed = NumberRange.new(4, 7)
snowParticles.Acceleration = Vector3.new(-16, -8, 0)
snowParticles.EmissionDirection = Enum.NormalId.Bottom
snowParticles.Rate = 65
snowParticles.Parent = snowEmitterPart

local playerRig: CarBuilder.CarRig? = nil
local aiRig: CarBuilder.CarRig? = nil

-- Input state
local keyGas = false
local uiGas = false
local keyNos = false
local uiNos = false

-- Camera state
local camPos = Vector3.new(GARAGE_X + 2, 7.5, 42)
local camLook = Vector3.new(GARAGE_X + 2, 4.0, GARAGE_Z)
local camShake = 0

-- Race runtime state
local raceSession = {
	Opponent = GameConfig.OPPONENTS[1],
	DistanceName = "1/4 Mile",
	TargetDistFt = 1320,
	IsAuto = false,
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
	SoundController.SetCarProfile(carDef.Style, slot.Equipped.Engine, stats.MaxPSI)
	playerRig = CarBuilder.Build({
		CarId = profile.SelectedCar,
		Paint = slot.Cosmetics.Paint,
		RimColor = slot.Cosmetics.RimColor,
		Spoiler = slot.Cosmetics.Spoiler,
		RideHeight = slot.Cosmetics.RideHeight,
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
		RideHeight = -0.15,
		TurboVisual = if opp.Id == "boss" or opp.Id == "dragking" then "Blower" else "Intercooler",
		TireVisual = if opp.Id == "boss" then "ProSlick" else "Slick",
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
	keyNos = false
	uiNos = false
	dynoTimer = 0

	if aiRig then
		aiRig:Destroy()
		aiRig = nil
	end

	raceHud.SetVisible(false)
	garageUi.SetVisible(true)
	garageUi.SetDynoDisplay(false)
	garageUi.UpdateProfile(profile)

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

local function startRace(opponentId: string, distanceName: string, isAuto: boolean)
	local opp = GameConfig.GetOpponentById(opponentId)
	local distFt = GameConfig.TRACK.DISTANCES[distanceName] or 1320

	stats = CarPhysics.ComputeStats(profile)
	raceSession.Opponent = opp
	raceSession.DistanceName = distanceName
	raceSession.TargetDistFt = distFt
	raceSession.IsAuto = isAuto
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
	raceSession.BackfireTimer = 0
	raceSession.PitchDeg = 0
	raceSession.LastTreeStage = 0
	raceSession.Sim = CarPhysics.CreateSimState(stats)

	-- Compute opponent finish time for selected distance (1/8 mile ~ 0.65x of 1/4 mile ET)
	local jitter = (math.random() - 0.5) * 0.24
	if distanceName == "1/8 Mile" then
		raceSession.OpponentET = (opp.TargetQuarterET * 0.652) + jitter
	else
		raceSession.OpponentET = opp.TargetQuarterET + jitter
	end

	mode = "STAGING"
	keyGas = false
	uiGas = false
	keyNos = false
	uiNos = false

	garageUi.SetVisible(false)
	raceHud.SetVisible(true)
	raceHud.ConfigureRace(distanceName, isAuto, stats.NosDuration > 0)

	if isAuto then
		raceHud.ShowCallout("HOLD [W] OR GAS TO REV — AUTO LAUNCH ON GREEN!", Color3.fromRGB(255, 230, 105))
	else
		raceHud.ShowCallout("HOLD [W] TO REV — TAP [E] / SHIFT+ ON GREEN!", Color3.fromRGB(255, 230, 105))
	end

	if not playerRig then
		rebuildPlayerCar()
	end
	if playerRig then
		playerRig:SetEffects(0, false, false, true)
		playerRig:UpdatePose(0, ROAD_Y, GameConfig.TRACK.LANE_PLAYER_Z, 0, 0)
	end
	spawnAICar(opp)

	-- Snap camera neatly to starting line (Pixel Car Racer 2.5D winter highway framing)
	camPos = Vector3.new(10, 23.5, 56)
	camLook = Vector3.new(12, 0.4, 1.2)
end

local function finishRace(falseStart: boolean)
	if mode == "FINISHED" then
		return
	end
	mode = "FINISHED"
	raceSession.FalseStart = falseStart
	keyNos = false
	uiNos = false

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
				OpponentId = raceSession.Opponent.Id,
				DistanceName = raceSession.DistanceName,
				PlayerET = playerET,
				OpponentET = raceSession.OpponentET,
				TrapMPH = raceSession.TrapMPH,
				PerfectShifts = raceSession.PerfectShifts,
				FalseStart = falseStart,
			})
		end)

		if ok and res and res.Success then
			profile = res.Profile
			garageUi.UpdateProfile(profile)
			raceHud.ShowResults({
				Won = res.Won,
				FalseStart = falseStart,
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
			})
		else
			-- Fallback local slip if remote timed out
			local won = (not falseStart) and (playerET <= raceSession.OpponentET)
			raceHud.ShowResults({
				Won = won,
				FalseStart = falseStart,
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

		-- Launch RPM bonus!
		local rpmRatio = sim.RPM / stats.Redline
		if rpmRatio >= 0.55 and rpmRatio <= 0.88 then
			sim.ShiftBoostTimer = 0.42
			raceHud.ShowCallout(string.format("GREAT LAUNCH! (R/T %.3fs)", raceSession.ReactionTime), Color3.fromRGB(75, 250, 140))
		else
			raceHud.ShowCallout(string.format("LAUNCHED! (R/T %.3fs)", raceSession.ReactionTime), Color3.fromRGB(255, 225, 105))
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
			raceHud.ShowCallout("PERFECT SHIFT! +$120", Color3.fromRGB(75, 255, 135))
		elseif quality == "GOOD" then
			sim.ShiftBoostTimer = 0.2
			camShake = 0.25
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
	OnRaceAgain = function()
		startRace(raceSession.Opponent.Id, raceSession.DistanceName, raceSession.IsAuto)
	end,
	OnReturnGarage = function()
		enterGarage()
	end,
})

garageUi = GarageUI.Create(playerGui, {
	OnStartRace = function(oppId, distName, isAuto)
		startRace(oppId, distName, isAuto)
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
})

---------------------------------------------------------------------
-- KEYBOARD CONTROLS
---------------------------------------------------------------------
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then
		return
	end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.W or kc == Enum.KeyCode.Up then
		keyGas = true
	elseif kc == Enum.KeyCode.E or kc == Enum.KeyCode.Right or kc == Enum.KeyCode.LeftShift then
		doShiftUp()
	elseif kc == Enum.KeyCode.Q or kc == Enum.KeyCode.Left then
		doShiftDown()
	elseif kc == Enum.KeyCode.F or kc == Enum.KeyCode.Space then
		keyNos = true
	elseif kc == Enum.KeyCode.M then
		local isMuted = SoundController.ToggleMute()
		if mode == "GARAGE" or mode == "DYNO" then
			garageUi.ShowToast(if isMuted then "Audio Muted [M]" else "Audio Unmuted [M]", false)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local kc = input.KeyCode
	if kc == Enum.KeyCode.W or kc == Enum.KeyCode.Up then
		keyGas = false
	elseif kc == Enum.KeyCode.F or kc == Enum.KeyCode.Space then
		keyNos = false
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

	if mode == "GARAGE" then
		snowParticles.Enabled = false
		camera.FieldOfView = 34
		-- Subtle idle engine hum vibration in Garage Bay
		if playerRig then
			local idleBob = math.sin(os.clock() * 22) * 0.08
			playerRig:UpdatePose(GARAGE_X, ROAD_Y, GARAGE_Z, idleBob, 0)
			playerRig:SetEffects(0, false, false, false)
		end
		SoundController.UpdatePlayerEngine(stats.IdleRPM, stats.IdleRPM, stats.Redline, 0, "GARAGE", false, 0, false, clampedDt)
		SoundController.UpdateAIEngine(false, 0, 999, clampedDt)
		local targetPos = Vector3.new(GARAGE_X + 3.5, 6.2, 38)
		local targetLook = Vector3.new(GARAGE_X + 3.5, 3.4, GARAGE_Z - 1.5)
		camPos = camPos:Lerp(targetPos, math.min(1, clampedDt * 6))
		camLook = camLook:Lerp(targetLook, math.min(1, clampedDt * 6))
		camera.CFrame = CFrame.lookAt(camPos, camLook)
		return
	end

	if mode == "DYNO" then
		snowParticles.Enabled = false
		camera.FieldOfView = 34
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

		local targetPos = Vector3.new(GARAGE_X + 1.5, 5.8, 34)
		local targetLook = Vector3.new(GARAGE_X + 1.5, 3.2, GARAGE_Z - 1)
		camPos = camPos:Lerp(targetPos, math.min(1, clampedDt * 6))
		camLook = camLook:Lerp(targetLook, math.min(1, clampedDt * 6))
		camera.CFrame = CFrame.lookAt(camPos + shakeVec, camLook)
		return
	end

	-- DRAG RACING MODES (STAGING, RACING, FINISHED)
	local throttle = if (keyGas or uiGas) then 1 else 0
	local nosHeld = (keyNos or uiNos)
	local sim = raceSession.Sim

	if raceSession.BackfireTimer > 0 then
		raceSession.BackfireTimer = math.max(0, raceSession.BackfireTimer - clampedDt)
	end

	if mode == "STAGING" then
		raceSession.StageTimer += clampedDt
		-- Keep car in Neutral while staging so player can rev & spool turbo!
		sim.Gear = 0
		local activeTuning = GameConfig.GetCarSlot(profile).Tuning
		CarPhysics.Step(sim, stats, activeTuning, throttle, false, clampedDt)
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
				raceHud.ShowCallout("GO! GO! GO!", Color3.fromRGB(70, 255, 130))
			else
				raceHud.ShowCallout("GREEN! TAP [E] / SHIFT+ NOW!", Color3.fromRGB(70, 255, 130))
			end
		end

		if playerRig then
			local revShake = if throttle > 0.5 then math.sin(os.clock() * 48) * 0.45 else 0
			playerRig:UpdatePose(0, ROAD_Y, GameConfig.TRACK.LANE_PLAYER_Z, revShake, 0)
			playerRig:SetEffects(0, sim.RevLimiterHit, false, true)
		end

		SoundController.UpdatePlayerEngine(sim.RPM, stats.IdleRPM, stats.Redline, throttle, "STAGING", sim.RevLimiterHit, 0, false, clampedDt)
		SoundController.UpdateAIEngine(true, 18, 0, clampedDt)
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

		-- Physics step
		local activeTuning = GameConfig.GetCarSlot(profile).Tuning
		CarPhysics.Step(sim, stats, activeTuning, throttle, nosHeld, clampedDt)

		-- Record splits
		if raceSession.SixtyFtTime == 0 and sim.DistanceFt >= 60 then
			raceSession.SixtyFtTime = raceSession.ElapsedTime
		end
		local speedMPH = sim.SpeedFtSec * 0.681818
		if speedMPH > raceSession.TrapMPH then
			raceSession.TrapMPH = speedMPH
		end

		-- Update AI opponent position cleanly along its target ET curve
		local aiTargetQuarter = if raceSession.DistanceName == "1/8 Mile"
			then raceSession.OpponentET / 0.652
			else raceSession.OpponentET
		local aiDist, aiSpeed = CarPhysics.ComputeAIDistance(raceSession.ElapsedTime, aiTargetQuarter)
		raceSession.AIDistFt = aiDist
		raceSession.AISpeedFtSec = aiSpeed

		-- Advance wheel rotations & launch squat pitch
		local pWheelRad = playerRig and playerRig.WheelRadius or 1.5
		raceSession.PlayerWheelAngle += (sim.SpeedFtSec / pWheelRad) * clampedDt
		if sim.Wheelspin > 0.1 then
			raceSession.PlayerWheelAngle += sim.Wheelspin * 26 * clampedDt
		end
		raceSession.AIWheelAngle += (aiSpeed / 1.5) * clampedDt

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
			local aiSquat = if raceSession.ElapsedTime < 2.0 then 2.6 else 1.0
			aiRig:UpdatePose(aiDist, ROAD_Y, GameConfig.TRACK.LANE_AI_Z, aiSquat, raceSession.AIWheelAngle)
			aiRig:SetEffects(if raceSession.ElapsedTime < 0.9 then 0.5 else 0, false, false, false)
		end

		-- Check Finish Line!
		if sim.DistanceFt >= raceSession.TargetDistFt then
			raceSession.PlayerFinishET = raceSession.ElapsedTime
			finishRace(false)
		end

		SoundController.UpdatePlayerEngine(sim.RPM, stats.IdleRPM, stats.Redline, throttle, "RACING", sim.RevLimiterHit, sim.Wheelspin, sim.NosActive, clampedDt)
		SoundController.UpdateAIEngine(true, aiSpeed, sim.DistanceFt - aiDist, clampedDt)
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

	-- Smooth 2.5D Winter Highway Side-Scrolling Camera with speed lookahead!
	camera.FieldOfView = 28
	local speedLookAhead = math.clamp(sim.SpeedFtSec * 0.085, 0, 18)
	local camX = sim.DistanceFt + 7 + speedLookAhead
	local targetCamPos = Vector3.new(camX, 23.5, 56 + speedLookAhead * 0.25)
	local targetCamLook = Vector3.new(camX + 2, 0.4, 1.2)
	camPos = camPos:Lerp(targetCamPos, math.min(1, clampedDt * 12))
	camLook = camLook:Lerp(targetCamLook, math.min(1, clampedDt * 12))
	camera.CFrame = CFrame.lookAt(camPos + shakeVec, camLook)

	-- Keep gentle pixel snow drifting over the active highway section
	snowEmitterPart.CFrame = CFrame.new(camX + 8, 22, 0)
	snowParticles.Enabled = true
end)

---------------------------------------------------------------------
-- BOOTSTRAP: FETCH PROFILE FROM SERVER & ENTER GARAGE
---------------------------------------------------------------------
task.spawn(function()
	local ok, data = pcall(function()
		return GetPlayerData:InvokeServer()
	end)
	if ok and type(data) == "table" then
		profile = data
	end
	rebuildPlayerCar()
	enterGarage()
end)

return true
