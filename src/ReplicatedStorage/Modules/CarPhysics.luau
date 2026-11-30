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

	local totalHP = car.BaseHP + (eng.HP or 0) + (trb.HP or 0) + (ecu.HP or 0)
	local weight = math.max(1350, car.BaseWeight + (eng.Weight or 0) + (wgt.Weight or 0))
	local grip = car.BaseGrip + (tir.Grip or 0)
	local redline = car.Redline + (eng.Redline or 0) + (ecu.Redline or 0)
	local maxPSI = trb.MaxPSI or 0
	local shiftBonus = ecu.ShiftBonus or 0
	local nosHP = nos.ShotHP or 0
	local nosDuration = nos.Duration or 0

	-- Peak torque approximation (ft-lbs)
	local peakTorque = math.floor((totalHP * 5252) / (redline * 0.78))
	local ptw = (totalHP / weight) * 1000 -- HP per 1000 lbs
	local rating = math.floor(ptw * 2.2 + grip * 120 + (nosHP * 0.12))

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
}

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
	}
end

-- Advances one physics tick (dt in seconds)
function CarPhysics.Step(
	state: SimState,
	stats: CarStats,
	tuning: any,
	throttle: number,
	nosPressed: boolean,
	dt: number
)
	local clampedDt = math.min(dt, 0.05)
	throttle = math.clamp(throttle, 0, 1)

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

	-- Update Turbo Boost PSI
	local rpmFrac = math.clamp((state.RPM - stats.IdleRPM) / math.max(1, stats.Redline - stats.IdleRPM), 0, 1)
	if stats.MaxPSI > 0 then
		local targetPSI = throttle * stats.MaxPSI * math.clamp(rpmFrac * 1.25, 0.15, 1.0)
		local spoolRate = if targetPSI > state.BoostPSI then 4.2 else 8.5
		state.BoostPSI = state.BoostPSI + (targetPSI - state.BoostPSI) * math.min(1, spoolRate * clampedDt)
	else
		state.BoostPSI = 0
	end

	state.RevLimiterHit = false

	-- Neutral revving (staging / launch hold)
	if state.Gear == 0 then
		local revUpRate = stats.Redline * 1.65
		local revDownRate = stats.Redline * 1.15
		if throttle > 0.1 then
			state.RPM = state.RPM + revUpRate * throttle * clampedDt
		else
			state.RPM = state.RPM - revDownRate * clampedDt
		end

		if state.RPM >= stats.Redline then
			state.RPM = stats.Redline - math.random(120, 290)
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

	local effectiveHP = stats.TotalHP * boostFactor * CarPhysics.GetPowerCurve(rpmFrac)
	if state.NosActive then
		effectiveHP += stats.NosHP
	end
	if state.ShiftBoostTimer > 0 then
		effectiveHP *= (1.10 + stats.ShiftBonus)
	end

	-- Convert HP to tractive force (scaled nicely for thrilling 6s-14s 1/4 mile times)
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

	-- Traction / Wheelspin limit
	local maxTractionForce = stats.Weight * (0.98 * stats.Grip)
	-- Slightly extra grip as weight transfers to rear under launch
	local tractionLimit = maxTractionForce * 1.18
	if driveForce > tractionLimit then
		local excess = (driveForce - tractionLimit) / math.max(1, tractionLimit)
		state.Wheelspin = math.clamp(excess * 0.85, 0, 1)
		-- Spinning tires lose a bit of peak forward bite
		driveForce = tractionLimit * (0.95 - state.Wheelspin * 0.14)
	else
		state.Wheelspin = math.max(0, state.Wheelspin - clampedDt * 5)
	end

	-- Aerodynamic drag + rolling resistance
	local aeroDrag = 0.0022 * state.SpeedFtSec * state.SpeedFtSec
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

-- Returns an AI progress curve (distance in ft at time t) calibrated cleanly to opponent's target 1/4 mile ET
function CarPhysics.ComputeAIDistance(elapsedTime: number, targetQuarterET: number): (number, number)
	if elapsedTime <= 0 then
		return 0, 0
	end
	-- Realistic drag strip kinematic profile: d(t) = 1320 * (t / ET)^1.72
	local ratio = elapsedTime / targetQuarterET
	local dist = 1320 * (ratio ^ 1.72)
	local speedFtSec = (1320 * 1.72 / targetQuarterET) * (ratio ^ 0.72)
	return dist, speedFtSec
end

-- Rough minimum physically plausible ET for server anti-cheat validation
function CarPhysics.EstimateMinValidET(stats: CarStats, distanceFt: number): number
	local hpPerTon = (stats.TotalHP + stats.NosHP * 0.65) / (stats.Weight / 2000)
	local estQuarter = math.clamp(21.5 / (hpPerTon ^ 0.27), 4.2, 18.0)
	if distanceFt <= 700 then
		return estQuarter * 0.58
	end
	return estQuarter * 0.72
end

return CarPhysics
