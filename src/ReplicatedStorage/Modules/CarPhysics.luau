--!strict
-- CarPhysics.luau
-- Shared drag-racing physics, power calculation, and dyno simulation for Pixel Drag Racer.

local GameConfig = require(script.Parent.GameConfig)

local CarPhysics = {}

export type CarStats = {
	TotalHP: number,
	PeakTorque: number,
	Weight: number,
	Grip: number,
	Redline: number,
	IdleRPM: number,
	MaxPSI: number,
	ShiftBonus: number,
	NosHP: number,
	NosDuration: number,
	Drivetrain: string, -- "FWD" | "RWD" | "AWD"
	HasTwoStep: boolean,
	LaunchTransfer: number, -- from Suspension upgrade
	StanceMin: number,
	StanceMax: number,
	ExhaustFlameScale: number,
	ExhaustPitchMod: number,
	TurboVisual: string,
	TireVisual: string,
	PowerToWeight: number,
	Rating: number,
	ClassLetter: string,
}

function CarPhysics.ComputeStats(profile: any, carId: string?): CarStats
	local targetCarId = carId or (if type(profile) == "table" then profile.SelectedCar else nil) or "civic_92"
	local car = GameConfig.GetCarById(targetCarId)
	local slot = GameConfig.GetCarSlot(profile, targetCarId)
	local eq = slot.Equipped or {}

	local eng = GameConfig.GetUpgrade("Engine", eq.Engine or "eng_0")
	local trb = GameConfig.GetUpgrade("Turbo", eq.Turbo or "trb_0")
	local tir = GameConfig.GetUpgrade("Tires", eq.Tires or "tir_0")
	local ecu = GameConfig.GetUpgrade("ECU", eq.ECU or "ecu_0")
	local wgt = GameConfig.GetUpgrade("Weight", eq.Weight or "wgt_0")
	local nos = GameConfig.GetUpgrade("NOS", eq.NOS or "nos_0")
	local sus = GameConfig.GetUpgrade("Suspension", eq.Suspension or "sus_0")
	local exh = GameConfig.GetUpgrade("Exhaust", eq.Exhaust or "exh_0")

	local totalHP = car.BaseHP + (eng.HP or 0) + (trb.HP or 0) + (ecu.HP or 0) + (exh.HP or 0)
	local weight = math.max(1250, car.BaseWeight + (eng.Weight or 0) + (wgt.Weight or 0))
	local grip = car.BaseGrip + (tir.Grip or 0)
	local redline = car.Redline + (eng.Redline or 0) + (ecu.Redline or 0)
	local maxPSI = trb.MaxPSI or 0
	local shiftBonus = ecu.ShiftBonus or 0
	local nosHP = nos.ShotHP or 0
	local nosDuration = nos.Duration or 0
	local drivetrain = car.Drivetrain or "RWD"
	local hasTwoStep = ecu.HasTwoStep == true
	local launchTransfer = sus.LaunchTransfer or 0
	local stanceMin = sus.StanceMin or -0.35
	local stanceMax = sus.StanceMax or 0.25
	local exhaustFlameScale = exh.FlameScale or 1.0
	local exhaustPitchMod = exh.PitchMod or 1.0

	-- Peak torque approximation (ft-lbs)
	local peakTorque = math.floor((totalHP * 5252) / (redline * 0.78))
	local ptw = (totalHP / weight) * 1000 -- HP per 1000 lbs
	local driveBonus = if drivetrain == "AWD" then 22 elseif drivetrain == "RWD" then 8 else 0
	local rating = math.floor(ptw * 2.2 + (grip + launchTransfer) * 120 + (nosHP * 0.12) + driveBonus)

	local classLetter = "D"
	if rating >= 950 then
		classLetter = "X"
	elseif rating >= 680 then
		classLetter = "R2"
	elseif rating >= 480 then
		classLetter = "R1"
	elseif rating >= 340 then
		classLetter = "S"
	elseif rating >= 245 then
		classLetter = "A"
	elseif rating >= 175 then
		classLetter = "B"
	elseif rating >= 125 then
		classLetter = "C"
	end

	return {
		TotalHP = totalHP,
		PeakTorque = peakTorque,
		Weight = weight,
		Grip = grip,
		Redline = redline,
		IdleRPM = car.IdleRPM,
		MaxPSI = maxPSI,
		ShiftBonus = shiftBonus,
		NosHP = nosHP,
		NosDuration = nosDuration,
		Drivetrain = drivetrain,
		HasTwoStep = hasTwoStep,
		LaunchTransfer = launchTransfer,
		StanceMin = stanceMin,
		StanceMax = stanceMax,
		ExhaustFlameScale = exhaustFlameScale,
		ExhaustPitchMod = exhaustPitchMod,
		TurboVisual = trb.Visual or "None",
		TireVisual = tir.Visual or "Street",
		PowerToWeight = ptw,
		Rating = rating,
		ClassLetter = classLetter,
	}
end

-- Torque curve multiplier (0.0 to 1.05) across normalized RPM (0..1)
function CarPhysics.GetPowerCurve(rpmFraction: number): number
	local x = math.clamp(rpmFraction, 0, 1.05)
	if x < 0.2 then
		return 0.42 + (x / 0.2) * 0.23
	elseif x < 0.78 then
		return 0.65 + ((x - 0.2) / 0.58) * 0.37
	elseif x <= 0.94 then
		return 1.02 - ((x - 0.78) / 0.16) * 0.06
	else
		return math.max(0.55, 0.96 - ((x - 0.94) / 0.11) * 0.40)
	end
end

-- Convert wheel speed (ft/s) & gear ratio to engine RPM
local TIRE_CIRCUMFERENCE_FT = 6.8 -- ~26 inch drag tire
function CarPhysics.SpeedToRPM(speedFtPerSec: number, gearRatio: number, finalDrive: number, idleRPM: number): number
	local wheelRPS = speedFtPerSec / TIRE_CIRCUMFERENCE_FT
	local engineRPM = wheelRPS * 60 * gearRatio * finalDrive
	return math.max(idleRPM, engineRPM)
end

function CarPhysics.RPMToSpeed(rpm: number, gearRatio: number, finalDrive: number): number
	local wheelRPS = (rpm / 60) / (gearRatio * finalDrive)
	return wheelRPS * TIRE_CIRCUMFERENCE_FT
end

export type TrackModifiers = {
	GripMult: number?,
	AirDensity: number?,
	AeroMult: number?,
}

export type SimState = {
	DistanceFt: number,
	SpeedFtSec: number,
	RPM: number,
	Gear: number, -- 0 = Neutral, 1..6 = Gears
	BoostPSI: number,
	NosRemaining: number,
	NosActive: boolean,
	Wheelspin: number, -- 0..1
	ShiftBoostTimer: number,
	RevLimiterHit: boolean,
	TireTemp: number, -- 0..100% from Pre-Stage Burnout Box
	LaunchGripBonus: number, -- 1.00 .. 1.14 multiplier fading over launch
}

function CarPhysics.ComputeBurnoutGripBonus(tireTemp: number): number
	local t = math.clamp(tireTemp, 0, 100)
	if t >= 85 then
		return 1.14 -- Optimal 85-100% sticky rubber!
	elseif t >= 50 then
		return 1.03 + ((t - 50) / 35) * 0.11
	else
		return 1.0 + (t / 50) * 0.03
	end
end

function CarPhysics.CreateSimState(stats: CarStats): SimState
	return {
		DistanceFt = 0,
		SpeedFtSec = 0,
		RPM = stats.IdleRPM,
		Gear = 0,
		BoostPSI = 0,
		NosRemaining = stats.NosDuration,
		NosActive = false,
		Wheelspin = 0,
		ShiftBoostTimer = 0,
		RevLimiterHit = false,
		TireTemp = 22,
		LaunchGripBonus = 1.0,
	}
end

-- Advances one physics tick (dt in seconds)
function CarPhysics.Step(
	state: SimState,
	stats: CarStats,
	tuning: any,
	throttle: number,
	nosPressed: boolean,
	dt: number,
	trackMods: TrackModifiers?
)
	local clampedDt = math.min(dt, 0.05)
	throttle = math.clamp(throttle, 0, 1)

	local gripMult = if trackMods and trackMods.GripMult then trackMods.GripMult else 1.0
	local airDensity = if trackMods and trackMods.AirDensity then trackMods.AirDensity else 1.0
	local aeroMult = if trackMods and trackMods.AeroMult then trackMods.AeroMult else 1.0

	-- Update NOS
	if nosPressed and state.Gear >= 1 and state.NosRemaining > 0 and throttle > 0.5 then
		state.NosActive = true
		state.NosRemaining = math.max(0, state.NosRemaining - clampedDt)
	else
		state.NosActive = false
	end

	-- Update shift boost timer
	if state.ShiftBoostTimer > 0 then
		state.ShiftBoostTimer = math.max(0, state.ShiftBoostTimer - clampedDt)
	end

	-- Update Turbo Boost PSI (2-Step antilag spools turbo +35% faster on the line!)
	local twoStepTarget = if stats.HasTwoStep and tuning and (tonumber(tuning.TwoStepRPM) or 0) >= 2500
		then math.clamp(tonumber(tuning.TwoStepRPM) or 0, 2500, stats.Redline - 250)
		else 0
	local twoStepEngaged = (state.Gear == 0 and twoStepTarget > 0 and throttle > 0.5 and state.RPM >= twoStepTarget - 250)

	local rpmFrac = math.clamp((state.RPM - stats.IdleRPM) / math.max(1, stats.Redline - stats.IdleRPM), 0, 1)
	if stats.MaxPSI > 0 then
		local spoolFloor = if twoStepEngaged then 0.85 else 0.15
		local targetPSI = throttle * stats.MaxPSI * math.clamp(rpmFrac * 1.25, spoolFloor, 1.0)
		local spoolRate = if targetPSI > state.BoostPSI then (if twoStepEngaged then 6.2 else 4.2) else 8.5
		state.BoostPSI = state.BoostPSI + (targetPSI - state.BoostPSI) * math.min(1, spoolRate * clampedDt)
	else
		state.BoostPSI = 0
	end

	state.RevLimiterHit = false

	-- Neutral revving (staging / launch hold + 2-Step Launch Control!)
	if state.Gear == 0 then
		local revUpRate = stats.Redline * 1.65
		local revDownRate = stats.Redline * 1.15
		if throttle > 0.1 then
			state.RPM = state.RPM + revUpRate * throttle * clampedDt
		else
			state.RPM = state.RPM - revDownRate * clampedDt
		end

		local neutralCap = if twoStepTarget > 0 then twoStepTarget else stats.Redline
		if state.RPM >= neutralCap then
			state.RPM = neutralCap - math.random(90, 210)
			state.RevLimiterHit = true
		elseif state.RPM < stats.IdleRPM then
			state.RPM = stats.IdleRPM
		end

		-- Rolling resistance if coasting in neutral
		if state.SpeedFtSec > 0 then
			state.SpeedFtSec = math.max(0, state.SpeedFtSec - (8 + 0.0007 * state.SpeedFtSec * state.SpeedFtSec) * clampedDt)
			state.DistanceFt += state.SpeedFtSec * clampedDt
		end
		state.Wheelspin = 0
		return
	end

	-- In gear (1..6)
	local gKey = "G" .. tostring(state.Gear)
	local gearRatio = tuning[gKey] or GameConfig.DEFAULT_GEAR_RATIOS[gKey] or 1.0
	local finalDrive = tuning.FinalDrive or GameConfig.DEFAULT_GEAR_RATIOS.FinalDrive
	local totalRatio = gearRatio * finalDrive

	local wheelRPM = CarPhysics.SpeedToRPM(state.SpeedFtSec, gearRatio, finalDrive, stats.IdleRPM)

	-- Compute effective horsepower at current RPM
	local boostFactor = 1.0
	if stats.MaxPSI > 0 then
		-- Turbo contributes up to 40% of its output dynamically as it spools
		local spoolRatio = state.BoostPSI / stats.MaxPSI
		boostFactor = 0.72 + 0.28 * spoolRatio
	end

	-- Drivetrain top-end efficiency (FWD slightly lower parasitic loss, AWD slight high-speed loss)
	local drivetrainEff = 1.0
	if stats.Drivetrain == "AWD" and state.SpeedFtSec > 210 then
		drivetrainEff = 0.98
	elseif stats.Drivetrain == "FWD" and state.SpeedFtSec > 90 then
		drivetrainEff = 1.02
	end

	local effectiveHP = stats.TotalHP * boostFactor * airDensity * drivetrainEff * CarPhysics.GetPowerCurve(rpmFrac)
	if state.NosActive then
		effectiveHP += stats.NosHP
	end
	if state.ShiftBoostTimer > 0 then
		effectiveHP *= (1.10 + stats.ShiftBonus)
	end

	-- Convert HP to tractive force (scaled nicely for thrilling 5s-14s 1/4 mile times)
	local effectiveSpeed = math.max(24, state.SpeedFtSec)
	local driveForce = (effectiveHP * 550 / effectiveSpeed) * throttle
	-- Low-speed gearing torque punch
	local torqueFloor = (effectiveHP * 0.85 * totalRatio) * throttle
	driveForce = math.max(driveForce, torqueFloor)

	-- Rev limiter cuts power near/above redline
	if wheelRPM >= stats.Redline then
		state.RevLimiterHit = true
		driveForce *= 0.08
	end

	-- Traction / Wheelspin limit (Tire grip * Track grip * Burnout heat * Drivetrain launch * Suspension weight transfer!)
	local launchFade = math.clamp(1 - (state.DistanceFt / 360), 0, 1)
	local burnoutMult = 1 + ((state.LaunchGripBonus or 1.0) - 1) * launchFade
	local drivetrainLaunch = if stats.Drivetrain == "AWD"
		then (1.0 + 0.14 * launchFade)
		elseif stats.Drivetrain == "RWD" then (1.0 + (0.05 + stats.LaunchTransfer * 0.65) * launchFade)
		else (0.91 + 0.09 * (1 - launchFade) + stats.LaunchTransfer * 0.35 * launchFade)
	local maxTractionForce = stats.Weight * (0.98 * stats.Grip * gripMult * burnoutMult * drivetrainLaunch)
	-- Suspension weight transfer improves rear squat bite on launch
	local tractionLimit = maxTractionForce * (1.16 + stats.LaunchTransfer * 0.45)
	if driveForce > tractionLimit then
		local excess = (driveForce - tractionLimit) / math.max(1, tractionLimit)
		state.Wheelspin = math.clamp(excess * 0.85, 0, 1)
		-- Spinning tires lose a bit of peak forward bite
		driveForce = tractionLimit * (0.95 - state.Wheelspin * 0.14)
	else
		state.Wheelspin = math.max(0, state.Wheelspin - clampedDt * 5)
	end

	-- Aerodynamic drag + rolling resistance (scaled by track AeroMult!)
	local aeroDrag = 0.0022 * aeroMult * state.SpeedFtSec * state.SpeedFtSec
	local rollingDrag = stats.Weight * 0.015
	local engineBrake = if throttle < 0.1 then 120 + state.SpeedFtSec * 2.2 else 0

	local netForce = driveForce - aeroDrag - rollingDrag - engineBrake
	local massSlugs = stats.Weight / 32.174
	local accelFtSec2 = netForce / massSlugs

	state.SpeedFtSec = math.max(0, state.SpeedFtSec + accelFtSec2 * clampedDt)
	state.DistanceFt += state.SpeedFtSec * clampedDt

	-- Update RPM (slip clutch/wheelspin flares RPM above wheel speed briefly)
	local targetRPM = CarPhysics.SpeedToRPM(state.SpeedFtSec, gearRatio, finalDrive, stats.IdleRPM)
	if state.Wheelspin > 0.05 then
		targetRPM += state.Wheelspin * (stats.Redline * 0.22)
	end
	if state.SpeedFtSec < 35 and throttle > 0.5 then
		-- Smooth clutch engagement off the line so RPM doesn't bog down to idle
		targetRPM = math.max(targetRPM, stats.IdleRPM + (stats.Redline - stats.IdleRPM) * 0.42 * throttle)
	end

	if targetRPM >= stats.Redline then
		state.RPM = stats.Redline - math.random(70, 180)
		state.RevLimiterHit = true
	else
		state.RPM = state.RPM + (targetRPM - state.RPM) * math.min(1, clampedDt * 18)
	end
end

-- Helper to evaluate shift quality when shifting up from gear >= 1
function CarPhysics.EvaluateShift(rpm: number, redline: number): ("PERFECT" | "GOOD" | "EARLY" | "OVERREV")
	local ratio = rpm / redline
	if ratio >= 0.87 and ratio <= 0.965 then
		return "PERFECT"
	elseif ratio >= 0.78 and ratio < 0.87 then
		return "GOOD"
	elseif ratio > 0.965 then
		return "OVERREV"
	else
		return "EARLY"
	end
end

-- Computes calibrated AI target ET for any track & distance (1/8, 1/4, 1/2, 1 Mile)
function CarPhysics.ComputeOpponentTargetET(baseQuarterET: number, distanceName: string, trackMods: TrackModifiers?): number
	local gripMult = if trackMods and trackMods.GripMult then trackMods.GripMult else 1.0
	local aeroMult = if trackMods and trackMods.AeroMult then trackMods.AeroMult else 1.0
	local surfaceFactor = (1 / math.clamp(gripMult, 0.78, 1.25)) ^ 0.14 * (aeroMult ^ 0.08)
	local adjQuarter = baseQuarterET * surfaceFactor

	if distanceName == "1/8 Mile" then
		return adjQuarter * 0.652
	elseif distanceName == "1/2 Mile" then
		return adjQuarter * 1.625
	elseif distanceName == "1 Mile" then
		return adjQuarter * 2.68
	end
	return adjQuarter
end

export type AIRacePlan = {
	TargetDistFt: number,
	ReactionTime: number,
	RunET: number,
	FinishET: number,
	CurveExp: number,
	ShiftRipple: number,
	NosStart: number, -- 0 = no NOS, else normalized progress 0.15..0.75
	NosEnd: number,
	LaunchWheelspin: number,
}

-- Builds a deterministic AI race kinematics plan driven by the opponent's AIProfile
function CarPhysics.CreateAIRacePlan(opponent: any, distanceName: string, trackMods: TrackModifiers?): AIRacePlan
	local distFt = GameConfig.TRACK.DISTANCES[distanceName] or 1320
	local ai = (opponent and opponent.AIProfile) or {}
	local launchSkill = math.clamp(tonumber(ai.LaunchSkill) or 0.85, 0.55, 1.0)
	local shiftCons = math.clamp(tonumber(ai.ShiftConsistency) or 0.85, 0.55, 1.0)
	local nosTiming = math.clamp(tonumber(ai.NosTiming) or 0, 0, 0.80)
	local topEndBias = math.clamp(tonumber(ai.TopEndBias) or 1.0, 0.82, 1.24)
	local rtRange = ai.ReactionRange or { 0.12, 0.26 }
	local minRT = tonumber(rtRange[1]) or 0.12
	local maxRT = tonumber(rtRange[2]) or 0.26

	local reactionTime = minRT + math.random() * math.max(0.01, maxRT - minRT)
	local baseTargetET = CarPhysics.ComputeOpponentTargetET(
		tonumber(opponent and opponent.TargetQuarterET) or 12.0,
		distanceName,
		trackMods
	)

	-- Shift consistency controls lap-to-lap ET variance
	local jitterMag = math.clamp((1.03 - shiftCons) * 0.45, 0.015, 0.22)
	local jitter = (math.random() * 2 - 1) * jitterMag
	-- Target total ET includes reaction time so the rival stays competitive around TargetQuarterET
	local totalET = math.max(2.2, baseTargetET + jitter)
	local runET = math.max(1.8, totalET - reactionTime * 0.65)

	-- Launch torque vs top-end pull curve exponent
	local baseDistExp = if distFt >= 5000 then 1.44 elseif distFt >= 2500 then 1.56 else 1.70
	local styleShift = (topEndBias - 1.0) * 0.62 - (launchSkill - 0.85) * 0.42
	local curveExp = math.clamp(baseDistExp + styleShift, 1.32, 1.98)

	local nosStart = if nosTiming > 0.05 then nosTiming else 0
	local nosEnd = if nosStart > 0 then math.min(0.95, nosStart + 0.26) else 0

	return {
		TargetDistFt = distFt,
		ReactionTime = math.floor(reactionTime * 1000 + 0.5) / 1000,
		RunET = runET,
		FinishET = reactionTime + runET,
		CurveExp = curveExp,
		ShiftRipple = math.clamp((1.0 - shiftCons) * 0.014, 0, 0.008),
		NosStart = nosStart,
		NosEnd = nosEnd,
		LaunchWheelspin = math.clamp(1.12 - launchSkill * 0.72, 0.18, 0.75),
	}
end

local function evalPlanNormalized(plan: AIRacePlan, u: number): number
	if u <= 0 then
		return 0
	end
	local base = u ^ plan.CurveExp
	-- Subtle mid-run NOS surge bump (vanishes at u=0 and u=1 so FinishET stays exact!)
	local nosBump = 0
	if plan.NosStart > 0 and u > plan.NosStart and u < 1.0 then
		local span = math.max(0.05, 1.0 - plan.NosStart)
		local s = (u - plan.NosStart) / span
		nosBump = 0.032 * math.sin(math.pi * s)
	end
	-- Micro shift hesitation ripple for lower ShiftConsistency drivers
	local ripple = if u < 1.0 and plan.ShiftRipple > 0
		then -plan.ShiftRipple * math.abs(math.sin(u * math.pi * 5))
		else 0
	return math.max(0, base + nosBump + ripple)
end

-- Evaluates AI car at elapsedTime -> (distFt, speedFtSec, nosActive, wheelspin)
function CarPhysics.EvaluateAIAtTime(plan: AIRacePlan, elapsedTime: number): (number, number, boolean, number)
	local t = elapsedTime - plan.ReactionTime
	if t <= 0 then
		return 0, 0, false, 0
	end
	local u = t / math.max(0.5, plan.RunET)
	local pNow = evalPlanNormalized(plan, u)
	local eps = 0.004
	local pNext = evalPlanNormalized(plan, u + eps)
	local distFt = plan.TargetDistFt * pNow
	local speedFtSec = math.max(0, plan.TargetDistFt * ((pNext - pNow) / (eps * math.max(0.5, plan.RunET))))
	local nosActive = (plan.NosStart > 0 and u >= plan.NosStart and u <= plan.NosEnd)
	local wheelspin = if t < 1.1 then plan.LaunchWheelspin * (1 - t / 1.1) else 0
	return distFt, speedFtSec, nosActive, wheelspin
end

-- Returns an AI progress curve (distance in ft at time t) calibrated to targetET and targetDistFt
function CarPhysics.ComputeAIDistance(elapsedTime: number, targetET: number, targetDistFt: number?): (number, number)
	if elapsedTime <= 0 then
		return 0, 0
	end
	local distGoal = targetDistFt or 1320
	local safeET = math.max(1.5, targetET)
	local exp = if distGoal >= 5000 then 1.46 elseif distGoal >= 2500 then 1.58 else 1.72
	local ratio = elapsedTime / safeET
	local dist = distGoal * (ratio ^ exp)
	local speedFtSec = (distGoal * exp / safeET) * (ratio ^ (exp - 1))
	return dist, speedFtSec
end

-- Rough typical 1/4 mile ET for a given CarStats build (used for Class-Matched Quick Race)
function CarPhysics.EstimateTypicalQuarterET(stats: CarStats): number
	local hpPerTon = (stats.TotalHP + stats.NosHP * 0.55) / (stats.Weight / 2000)
	local gripFactor = math.clamp(stats.Grip + (stats.LaunchTransfer or 0) * 0.5, 0.72, 2.2)
	local raw = 22.8 / (math.max(40, hpPerTon) ^ 0.278) / (gripFactor ^ 0.14)
	return math.clamp(raw, 4.95, 15.2)
end

-- Class-Matched Quick Race Generator: selects/tunes an opponent within ±30 of player's Rating!
function CarPhysics.GenerateQuickRaceOpponent(playerStats: CarStats): any
	local targetRating = playerStats.Rating
	local matches = {}
	local closestOpp = GameConfig.OPPONENTS[1]
	local closestDelta = math.huge

	for _, opp in ipairs(GameConfig.OPPONENTS) do
		local delta = math.abs((opp.Rating or 150) - targetRating)
		if delta <= 30 then
			table.insert(matches, opp)
		end
		if delta < closestDelta then
			closestDelta = delta
			closestOpp = opp
		end
	end

	local baseOpp = if #matches > 0 then matches[math.random(1, #matches)] else closestOpp
	local clone = {}
	for k, v in pairs(baseOpp) do
		clone[k] = v
	end

	-- Tune Quick Race rival tightly around the player's Rating (±30) & realistic 1/4 mile capability
	local ratingOffset = math.random(-28, 28)
	clone.Rating = math.max(90, targetRating + ratingOffset)
	local playerEstET = CarPhysics.EstimateTypicalQuarterET(playerStats)
	local difficultySwing = 1.0 + (-ratingOffset / 950) + (math.random() * 0.04 - 0.02)
	clone.TargetQuarterET = math.floor(math.clamp(playerEstET * difficultySwing, 4.9, 15.4) * 100 + 0.5) / 100
	clone.Reward = GameConfig.ComputeQuickRaceBaseReward(targetRating)
	clone.IsQuickRace = true
	clone.DifficultyLabel = "MATCHED " .. playerStats.ClassLetter
	return clone
end

export type IdealSplits = {
	ET30: number,
	ET60: number,
	ET100: number,
	FinishET: number,
	MaxTrapMPH: number,
	MaxSpeedFtSec: number,
	MaxAccelFtSec2: number,
}

-- Deterministic fast-step server/client physics floor simulation:
-- Simulates an optimal burnout (100% tire temp), full 2-step boost spool,
-- perfect launch & shift boosts, and full NOS to derive physically plausible split floors.
function CarPhysics.SimulateIdealSplits(
	stats: CarStats,
	tuning: any?,
	distanceFt: number,
	trackMods: TrackModifiers?
): IdealSplits
	local useTuning = if type(tuning) == "table" then tuning else GameConfig.DEFAULT_GEAR_RATIOS
	local goalDist = math.max(60, distanceFt or 1320)
	local state = CarPhysics.CreateSimState(stats)
	state.TireTemp = 100
	state.LaunchGripBonus = CarPhysics.ComputeBurnoutGripBonus(100)
	state.Gear = 1
	state.RPM = math.clamp(stats.Redline * 0.72, stats.IdleRPM, stats.Redline - 200)
	state.BoostPSI = stats.MaxPSI
	state.ShiftBoostTimer = 0.55 -- Optimal launch boost matching PixelCarClient

	local dt = 1 / 30
	local elapsed = 0
	local maxTime = 45.0
	local et30 = 0
	local et60 = 0
	local et100 = 0
	local maxSpeed = 0
	local maxAccel = 0
	local prevSpeed = 0

	while state.DistanceFt < goalDist and elapsed < maxTime do
		local prevDist = state.DistanceFt
		CarPhysics.Step(state, stats, useTuning, 1.0, state.NosRemaining > 0, dt, trackMods)
		elapsed += dt

		local accel = (state.SpeedFtSec - prevSpeed) / dt
		if accel > maxAccel then
			maxAccel = accel
		end
		prevSpeed = state.SpeedFtSec
		if state.SpeedFtSec > maxSpeed then
			maxSpeed = state.SpeedFtSec
		end

		-- Linear interpolation for accurate split crossing times
		local stepDist = math.max(0.001, state.DistanceFt - prevDist)
		if et30 == 0 and state.DistanceFt >= 30 then
			local frac = math.clamp((30 - prevDist) / stepDist, 0, 1)
			et30 = (elapsed - dt) + frac * dt
		end
		if et60 == 0 and state.DistanceFt >= 60 then
			local frac = math.clamp((60 - prevDist) / stepDist, 0, 1)
			et60 = (elapsed - dt) + frac * dt
		end
		if et100 == 0 and state.DistanceFt >= 100 then
			local frac = math.clamp((100 - prevDist) / stepDist, 0, 1)
			et100 = (elapsed - dt) + frac * dt
		end

		-- Perfect automatic upshift when approaching redline
		if state.Gear < 6 then
			local gKey = "G" .. tostring(state.Gear)
			local gearRatio = useTuning[gKey] or GameConfig.DEFAULT_GEAR_RATIOS[gKey] or 1.0
			local finalDrive = useTuning.FinalDrive or GameConfig.DEFAULT_GEAR_RATIOS.FinalDrive
			local wheelRPM = CarPhysics.SpeedToRPM(state.SpeedFtSec, gearRatio, finalDrive, stats.IdleRPM)
			if wheelRPM >= stats.Redline * 0.90 or state.RPM >= stats.Redline * 0.91 then
				state.Gear += 1
				state.ShiftBoostTimer = 0.45 -- Perfect shift boost matching PixelCarClient
				local nextKey = "G" .. tostring(state.Gear)
				local nextRatio = useTuning[nextKey] or GameConfig.DEFAULT_GEAR_RATIOS[nextKey] or 1.0
				state.RPM = CarPhysics.SpeedToRPM(state.SpeedFtSec, nextRatio, finalDrive, stats.IdleRPM)
			end
		end
	end

	local finishET = math.max(0.5, elapsed)
	return {
		ET30 = if et30 > 0 then et30 else finishET * 0.14,
		ET60 = if et60 > 0 then et60 else finishET * 0.22,
		ET100 = if et100 > 0 then et100 else finishET * 0.30,
		FinishET = finishET,
		MaxTrapMPH = maxSpeed * 0.681818,
		MaxSpeedFtSec = maxSpeed,
		MaxAccelFtSec2 = math.max(35, maxAccel),
	}
end

-- Minimum physically plausible ET for server anti-cheat validation (uses dynamic SimulateIdealSplits)
function CarPhysics.EstimateMinValidET(stats: CarStats, distanceFt: number, trackMods: TrackModifiers?, tuning: any?): number
	local ideal = CarPhysics.SimulateIdealSplits(stats, tuning, distanceFt, trackMods)
	return math.max(0.8, ideal.FinishET * 0.92)
end

return CarPhysics
