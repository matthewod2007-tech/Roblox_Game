--!strict
-- SoundController.luau
-- Client-side audio engine for Pixel Drag Racer:
-- Dynamic RPM-driven car engine loops, opponent car audio, tire screech,
-- turbo BOV & exhaust shift pops, NOS boost, Christmas tree lights, and shop SFX.

local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))

local SoundController = {}

local IDS = GameConfig.SOUND_IDS

-- Master SoundGroup so mute/volume stays clean
local masterGroup = Instance.new("SoundGroup")
masterGroup.Name = "PixelDragAudio"
masterGroup.Volume = 1.0
masterGroup.Parent = SoundService

local muted = false

-- Engine voice presets by car body style or SoundProfile
local ENGINE_VOICES = {
	Hatch = { MinPitch = 0.72, MaxPitch = 2.08, UseV8 = false },
	Coupe = { MinPitch = 0.64, MaxPitch = 1.92, UseV8 = false },
	Muscle = { MinPitch = 0.56, MaxPitch = 1.62, UseV8 = true },
	Supercar = { MinPitch = 0.80, MaxPitch = 2.32, UseV8 = false },
	Wagon = { MinPitch = 0.60, MaxPitch = 1.82, UseV8 = false },
	Truck = { MinPitch = 0.54, MaxPitch = 1.56, UseV8 = true },
	Roadster = { MinPitch = 0.76, MaxPitch = 2.15, UseV8 = false },
	JDM_Widebody = { MinPitch = 0.68, MaxPitch = 2.04, UseV8 = false },
	Euro_GT = { MinPitch = 0.66, MaxPitch = 1.98, UseV8 = true },
	ProMod = { MinPitch = 0.48, MaxPitch = 1.48, UseV8 = true },
	I4 = { MinPitch = 0.72, MaxPitch = 2.10, UseV8 = false },
	I6 = { MinPitch = 0.64, MaxPitch = 1.96, UseV8 = false },
	Boxer = { MinPitch = 0.58, MaxPitch = 1.78, UseV8 = true },
	Rotary = { MinPitch = 0.86, MaxPitch = 2.52, UseV8 = false },
	V8 = { MinPitch = 0.54, MaxPitch = 1.62, UseV8 = true },
	V10 = { MinPitch = 0.82, MaxPitch = 2.38, UseV8 = false },
}

local currentVoice = ENGINE_VOICES.Hatch
local currentMaxPSI = 0
local currentExhaustPitchMod = 1.0

-- Helper to create a managed Sound with automatic fallback if primary asset fails to load
local function createSound(name: string, primaryId: string, fallbackIds: { string }?, looped: boolean, volume: number): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = primaryId
	s.Looped = looped
	s.Volume = volume
	s.SoundGroup = masterGroup
	s.Parent = masterGroup

	if primaryId ~= "" then
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync({ s })
			end)
			if s.TimeLength > 0 then
				return
			end
			if fallbackIds then
				for _, fb in ipairs(fallbackIds) do
					if fb ~= "" and fb ~= s.SoundId then
						s.SoundId = fb
						pcall(function()
							ContentProvider:PreloadAsync({ s })
						end)
						if s.TimeLength > 0 then
							return
						end
					end
				end
			end
		end)
	end

	return s
end

-- Continuous looped sounds
local playerEngine = createSound("PlayerEngine", IDS.EngineLoop, { IDS.EngineFallback, IDS.EngineV8Loop }, true, 0)
local engineEQ = Instance.new("EqualizerSoundEffect")
engineEQ.LowGain = 2.5
engineEQ.MidGain = 1.0
engineEQ.HighGain = -1.5
engineEQ.Parent = playerEngine

local aiEngine = createSound("AIEngine", IDS.EngineLoop, { IDS.EngineFallback, IDS.EngineV8Loop }, true, 0)
local tireScreech = createSound("TireScreech", IDS.TireScreech, { IDS.TireScreechFallback }, true, 0)
local nosLoop = createSound("NosLoop", IDS.NosLoop, { IDS.EngineFallback }, true, 0)

-- One-shot template sounds
local shiftPop = createSound("ShiftPop", IDS.ShiftPop, { IDS.NosLoop }, false, 0.55)
local turboBOV = createSound("TurboBOV", IDS.TurboBOV, {}, false, 0.48)
local treeBeep = createSound("TreeAmberBeep", IDS.CountdownBeep, { IDS.CountdownBeepFallback }, false, 0.65)
local treeGreen = createSound("TreeGreenGo", IDS.GreenGo, { IDS.CountdownBeepFallback }, false, 0.85)
local treeGreenHorn = createSound("TreeGreenHorn", IDS.GreenGoHorn, {}, false, 0.35)
local treeRed = createSound("TreeRedFalseStart", IDS.RedFalseStart, { IDS.CountdownBeep }, false, 0.72)
local cashRegister = createSound("CashRegister", IDS.CashRegister, { IDS.CountdownBeep }, false, 0.55)

-- Smoothed runtime state
local smoothPitch = 0.72
local smoothEngineVol = 0.0
local smoothAiVol = 0.0
local smoothTireVol = 0.0
local smoothNosVol = 0.0
local revLimiterPopCooldown = 0.0

local function ensurePlaying(s: Sound)
	if s.SoundId ~= "" and not s.IsPlaying then
		s:Play()
	end
end

local function ensureStopped(s: Sound)
	if s.IsPlaying then
		s:Stop()
	end
end

local function playOneShot(template: Sound, pitch: number, volume: number, maxDuration: number?)
	if template.SoundId == "" then
		return
	end
	local clone = template:Clone()
	clone.PlaybackSpeed = pitch
	clone.Volume = volume
	clone.Looped = false
	clone.TimePosition = 0
	clone.Parent = masterGroup
	clone:Play()

	if maxDuration and maxDuration > 0 then
		task.delay(maxDuration, function()
			if clone and clone.Parent then
				clone:Stop()
				clone:Destroy()
			end
		end)
	else
		clone.Ended:Once(function()
			if clone and clone.Parent then
				clone:Destroy()
			end
		end)
		task.delay(3.5, function()
			if clone and clone.Parent then
				clone:Destroy()
			end
		end)
	end
end

---------------------------------------------------------------------
-- PUBLIC API
---------------------------------------------------------------------

function SoundController.SetCarProfile(carStyle: string, engineId: string, maxPSI: number, soundProfile: string?, exhaustPitchMod: number?)
	local voice = (if soundProfile then ENGINE_VOICES[soundProfile] else nil) or ENGINE_VOICES[carStyle] or ENGINE_VOICES.Coupe
	currentVoice = voice
	currentMaxPSI = maxPSI
	currentExhaustPitchMod = math.clamp(exhaustPitchMod or 1.0, 0.9, 1.25)

	-- Muscle cars, Pro-Mods, or V8/Hemi swaps get the deeper V8 loop
	local useV8 = voice.UseV8 or (engineId == "eng_3") or (engineId == "eng_6")
	local desiredId = if useV8 and IDS.EngineV8Loop ~= "" then IDS.EngineV8Loop else IDS.EngineLoop
	if desiredId ~= "" and playerEngine.SoundId ~= desiredId then
		local wasPlaying = playerEngine.IsPlaying
		playerEngine:Stop()
		playerEngine.SoundId = desiredId
		if wasPlaying then
			playerEngine:Play()
		end
	end
end

function SoundController.UpdatePlayerEngine(
	rpm: number,
	idleRPM: number,
	redline: number,
	throttle: number,
	mode: string,
	revLimiter: boolean,
	wheelspin: number,
	nosActive: boolean,
	dt: number
)
	local span = math.max(1000, redline - idleRPM)
	local rpmNorm = math.clamp((rpm - idleRPM) / span, 0, 1.05)

	local targetPitch = (currentVoice.MinPitch + (currentVoice.MaxPitch - currentVoice.MinPitch) * rpmNorm) * currentExhaustPitchMod
	local targetVol = 0.0

	if mode == "GARAGE" then
		-- Gentle low idle purr in the garage
		targetPitch = currentVoice.MinPitch * 0.92 + math.sin(os.clock() * 6.5) * 0.015
		targetVol = 0.14
	elseif mode == "SHOP" then
		-- Quiet showroom ambiance (no loud idle inside dealership)
		targetPitch = currentVoice.MinPitch * 0.85
		targetVol = 0.0
	elseif mode == "MENU" then
		-- Distant ambient drag-strip rumble synced loosely to attract race speed
		targetPitch = 0.72 + rpmNorm * 0.85
		targetVol = if rpmNorm > 0.05 then (0.04 + rpmNorm * 0.07) else 0.0
	elseif mode == "DYNO" then
		targetVol = 0.42 + rpmNorm * 0.34
	elseif mode == "BURNOUT" then
		targetVol = 0.28 + throttle * 0.36 + rpmNorm * 0.24
	elseif mode == "STAGING" then
		targetVol = 0.24 + throttle * 0.30 + rpmNorm * 0.20
	elseif mode == "RACING" then
		targetVol = 0.34 + throttle * 0.28 + rpmNorm * 0.26
	elseif mode == "FINISHED" then
		targetVol = 0.16 + rpmNorm * 0.22
	end

	-- 2-Step / Rev-Limiter stutter & crisp exhaust pops!
	if revLimiterPopCooldown > 0 then
		revLimiterPopCooldown = math.max(0, revLimiterPopCooldown - dt)
	end
	if revLimiter and (mode == "STAGING" or mode == "RACING") then
		local flutter = math.sin(os.clock() * 88)
		targetPitch += flutter * 0.07
		targetVol *= (0.78 + math.abs(flutter) * 0.28)
		if revLimiterPopCooldown <= 0 then
			revLimiterPopCooldown = 0.16
			playOneShot(shiftPop, 0.95 + math.random() * 0.25, 0.36, 0.22)
		end
	end

	-- Extra turbo/NOS pitch energy
	if nosActive then
		targetPitch += 0.14
		targetVol = math.min(0.95, targetVol + 0.12)
	end

	local lerpAlpha = math.min(1, dt * 14)
	smoothPitch += (targetPitch - smoothPitch) * lerpAlpha
	smoothEngineVol += (targetVol - smoothEngineVol) * math.min(1, dt * 10)

	playerEngine.PlaybackSpeed = math.clamp(smoothPitch, 0.35, 3.0)
	playerEngine.Volume = smoothEngineVol
	if smoothEngineVol > 0.01 then
		ensurePlaying(playerEngine)
	else
		ensureStopped(playerEngine)
	end

	-- Tire screech during heavy wheelspin or Pre-Stage Burnout Box!
	local targetTireVol = 0
	if (mode == "RACING" or mode == "BURNOUT") and wheelspin > 0.12 then
		targetTireVol = math.clamp((wheelspin - 0.12) * 0.68, 0, 0.52)
	end
	smoothTireVol += (targetTireVol - smoothTireVol) * math.min(1, dt * 12)
	tireScreech.Volume = smoothTireVol
	tireScreech.PlaybackSpeed = 0.92 + wheelspin * 0.35
	if smoothTireVol > 0.02 then
		ensurePlaying(tireScreech)
	else
		ensureStopped(tireScreech)
	end

	-- Nitrous boost whoosh loop
	local targetNosVol = if (mode == "RACING" and nosActive) then 0.42 else 0
	smoothNosVol += (targetNosVol - smoothNosVol) * math.min(1, dt * 12)
	nosLoop.Volume = smoothNosVol
	nosLoop.PlaybackSpeed = 1.48 + rpmNorm * 0.25
	if smoothNosVol > 0.02 then
		ensurePlaying(nosLoop)
	else
		ensureStopped(nosLoop)
	end
end

function SoundController.UpdateAIEngine(active: boolean, aiSpeedFtSec: number, distDiffFt: number, dt: number)
	local targetVol = 0
	local targetPitch = 0.72
	if active then
		-- Audible when opponent is close alongside player, fades smoothly with separation
		local proximity = math.clamp(1 - (math.abs(distDiffFt) / 140), 0, 1)
		local speedNorm = math.clamp(aiSpeedFtSec / 260, 0, 1)
		targetVol = proximity * (0.12 + speedNorm * 0.24)
		targetPitch = 0.68 + ((speedNorm * 3.8) % 1.0) * 0.95 + speedNorm * 0.35
	end

	smoothAiVol += (targetVol - smoothAiVol) * math.min(1, dt * 8)
	aiEngine.Volume = smoothAiVol
	aiEngine.PlaybackSpeed = math.clamp(targetPitch, 0.5, 2.2)

	if smoothAiVol > 0.015 then
		ensurePlaying(aiEngine)
	else
		ensureStopped(aiEngine)
	end
end

function SoundController.PlayLaunch()
	playOneShot(shiftPop, 0.88 + math.random() * 0.14, 0.52, 0.35)
end

function SoundController.PlayShift(boostPSI: number, isPerfect: boolean)
	-- Crisp exhaust pop on every upshift
	local popPitch = (if isPerfect then 1.08 else 0.92) + (math.random() - 0.5) * 0.12
	playOneShot(shiftPop, popPitch, if isPerfect then 0.58 else 0.44, 0.3)

	-- Turbo blow-off valve flutter when boosted!
	if currentMaxPSI > 0 and boostPSI > 3 then
		local boostRatio = math.clamp(boostPSI / math.max(1, currentMaxPSI), 0, 1)
		playOneShot(turboBOV, 0.92 + boostRatio * 0.32, 0.26 + boostRatio * 0.28, 0.55)
	end
end

-- Christmas Tree Starting Light Sounds!
function SoundController.PlayTreeAmber(stage: number)
	-- Authentic crisp amber countdown tones (stage 1, 2, 3)
	local pitches = { 0.92, 0.98, 1.04 }
	local pitch = pitches[stage] or 1.0
	playOneShot(treeBeep, pitch, 0.65, 0.28)
end

function SoundController.PlayTreeGreen()
	-- High bright GO tone + crisp drag-strip start pulse
	playOneShot(treeGreen, 1.62, 0.85, 0.55)
	playOneShot(treeGreenHorn, 1.38, 0.26, 0.36)
end

function SoundController.PlayTreeRed()
	-- Harsh low red-light foul / false start buzzer
	playOneShot(treeRed, 0.45, 0.72, 0.55)
end

function SoundController.PlayCashRegister()
	playOneShot(cashRegister, 1.0, 0.52, 1.2)
end

function SoundController.PlayMenuClick(isBack: boolean?)
	local pitch = if isBack then 0.82 else 1.32
	playOneShot(treeBeep, pitch, 0.22, 0.09)
end

function SoundController.ToggleMute(): boolean
	muted = not muted
	masterGroup.Volume = if muted then 0 else 1
	return muted
end

function SoundController.IsMuted(): boolean
	return muted
end

return SoundController
