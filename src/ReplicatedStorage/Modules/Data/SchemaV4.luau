--!strict
-- Data/SchemaV4.luau
-- Strict Schema v4 profile definitions, defaults, field-level validation/repair,
-- and deterministic critical-field integrity checksums.

local CarsData = require(script.Parent:WaitForChild("CarsData"))
local UpgradesData = require(script.Parent:WaitForChild("UpgradesData"))
local CosmeticsData = require(script.Parent:WaitForChild("CosmeticsData"))
local RetentionData = require(script.Parent:WaitForChild("RetentionData"))

local SchemaV4 = {}

SchemaV4.VERSION = 4
SchemaV4.MAX_TOURNAMENT_REPLAYS = 3

SchemaV4.DEFAULT_GEAR_RATIOS = {
	G1 = 3.25,
	G2 = 2.15,
	G3 = 1.55,
	G4 = 1.18,
	G5 = 0.94,
	G6 = 0.78,
	FinalDrive = 3.90,
	TwoStepRPM = 0, -- 0 = OFF; unlocked at ECU Stage 2+ (2500..10500 RPM)
}

SchemaV4.DEFAULT_SETTINGS = {
	HapticsEnabled = true,
	Keybinds = {
		Throttle = "W",
		ShiftUp = "E",
		ShiftDown = "Q",
		NOS = "Space",
	},
	GamepadBinds = {
		Throttle = "ButtonR2",
		ShiftUp = "ButtonR1",
		ShiftDown = "ButtonL1",
		NOS = "ButtonX",
	},
}

export type GarageSlotV4 = {
	OwnedUpgrades: { [string]: boolean },
	Equipped: { [string]: string },
	Cosmetics: {
		Paint: { number },
		RimColor: { number },
		Spoiler: string,
		RideHeight: number,
		Livery: string,
		UnderglowEnabled: boolean,
		UnderglowColor: { number },
		TireLettering: string,
		SmokeColor: string,
		FlameColor: string,
	},
	Tuning: {
		G1: number,
		G2: number,
		G3: number,
		G4: number,
		G5: number,
		G6: number,
		FinalDrive: number,
		TwoStepRPM: number,
	},
	BestQuarterET: number,
	BestEighthET: number,
	BestTrapMPH: number,
}

export type SettingsV4 = {
	HapticsEnabled: boolean,
	Keybinds: { [string]: string },
	GamepadBinds: { [string]: string },
}

export type ProfileV4 = {
	SchemaVersion: number,
	Cash: number,
	SelectedCar: string,
	OwnedCars: { [string]: boolean },
	GarageSlots: { [string]: GarageSlotV4 },
	Stats: {
		Wins: number,
		Losses: number,
		TournamentsWon: number,
		BestQuarterET: number,
		BestEighthET: number,
		BestHalfET: number,
		BestMileET: number,
		BestTrapMPH: number,
	},
	Story: {
		CurrentChapter: number,
		Reputation: number,
		CompletedEvents: { [string]: boolean },
		UnlockedTracks: { [string]: boolean },
		ClaimedBossCars: { [string]: boolean },
		Choices: { [string]: string },
		Collectibles: { [string]: boolean },
		SeenCutscenes: { [string]: boolean },
	},
	PvP: {
		ELO: number,
		Wins: number,
		Losses: number,
		WinStreak: number,
		BestELO: number,
		ProvisionalMatches: number,
	},
	Retention: { [string]: any },
	Monetization: { [string]: any },
	Season: { [string]: any },
	Settings: SettingsV4,
	TournamentReplays: { any },
	_SaveRev: number?,
	_Checksum: string?,
	_LastSavedAt: number?,
	_SessionLock: { JobId: string, Timestamp: number }?,
}

---------------------------------------------------------------------
-- UTILITIES
---------------------------------------------------------------------
local function isFiniteNumber(v: any): boolean
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function deepCopy(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local copy: { [any]: any } = {}
	for k, v in pairs(t) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function fillMissing(target: { [any]: any }, defaults: { [any]: any })
	for k, v in pairs(defaults) do
		if target[k] == nil then
			target[k] = deepCopy(v)
		elseif type(v) == "table" and type(target[k]) == "table" then
			fillMissing(target[k], v)
		end
	end
end

local function isValidRGB(t: any): boolean
	if type(t) ~= "table" or #t < 3 then
		return false
	end
	return isFiniteNumber(t[1]) and isFiniteNumber(t[2]) and isFiniteNumber(t[3])
end

SchemaV4.DeepCopy = deepCopy
SchemaV4.FillMissing = fillMissing
SchemaV4.IsFiniteNumber = isFiniteNumber

---------------------------------------------------------------------
-- FACTORIES
---------------------------------------------------------------------
function SchemaV4.CreateDefaultCarSlot(carId: string, defaultSpoiler: string?): GarageSlotV4
	local car = CarsData.GetById(carId)
	local defCos = car.DefaultCosmetics
	local defaultColor = (defCos and defCos.Paint) or car.DefaultColor or { 225, 55, 55 }
	local defaultRim = (defCos and defCos.RimColor) or { 205, 210, 218 }
	local defaultUG = (defCos and defCos.UnderglowColor) or { 45, 225, 255 }
	local resolvedSpoiler = defaultSpoiler
		or (defCos and defCos.Spoiler)
		or (if carId == "civic_92" then "ducktail" else "none")
	return {
		OwnedUpgrades = UpgradesData.CreateDefaultOwned(),
		Equipped = UpgradesData.CreateDefaultEquipped(),
		Cosmetics = {
			Paint = { defaultColor[1], defaultColor[2], defaultColor[3] },
			RimColor = { defaultRim[1], defaultRim[2], defaultRim[3] },
			Spoiler = resolvedSpoiler,
			RideHeight = if defCos and type(defCos.RideHeight) == "number" then defCos.RideHeight else 0.0,
			Livery = (defCos and defCos.Livery) or "none",
			UnderglowEnabled = if defCos and defCos.UnderglowEnabled == true then true else false,
			UnderglowColor = { defaultUG[1], defaultUG[2], defaultUG[3] },
			TireLettering = (defCos and defCos.TireLettering) or "none",
			SmokeColor = (defCos and defCos.SmokeColor) or "default",
			FlameColor = (defCos and defCos.FlameColor) or "default",
		},
		Tuning = {
			G1 = SchemaV4.DEFAULT_GEAR_RATIOS.G1,
			G2 = SchemaV4.DEFAULT_GEAR_RATIOS.G2,
			G3 = SchemaV4.DEFAULT_GEAR_RATIOS.G3,
			G4 = SchemaV4.DEFAULT_GEAR_RATIOS.G4,
			G5 = SchemaV4.DEFAULT_GEAR_RATIOS.G5,
			G6 = SchemaV4.DEFAULT_GEAR_RATIOS.G6,
			FinalDrive = SchemaV4.DEFAULT_GEAR_RATIOS.FinalDrive,
			TwoStepRPM = SchemaV4.DEFAULT_GEAR_RATIOS.TwoStepRPM,
		},
		BestQuarterET = 99.999,
		BestEighthET = 99.999,
		BestTrapMPH = 0,
	}
end

function SchemaV4.CreateDefaultProfile(): ProfileV4
	local starterId = "civic_92"
	return {
		SchemaVersion = SchemaV4.VERSION,
		Cash = 3500,
		SelectedCar = starterId,
		OwnedCars = { [starterId] = true },
		GarageSlots = {
			[starterId] = SchemaV4.CreateDefaultCarSlot(starterId, "ducktail"),
		},
		Stats = {
			Wins = 0,
			Losses = 0,
			TournamentsWon = 0,
			BestQuarterET = 99.999,
			BestEighthET = 99.999,
			BestHalfET = 99.999,
			BestMileET = 99.999,
			BestTrapMPH = 0,
		},
		Story = {
			CurrentChapter = 1,
			Reputation = 0,
			CompletedEvents = {},
			UnlockedTracks = { alpine_highway = true },
			ClaimedBossCars = {},
			Choices = {},
			Collectibles = {},
			SeenCutscenes = {},
		},
		PvP = {
			ELO = 1000,
			Wins = 0,
			Losses = 0,
			WinStreak = 0,
			BestELO = 1000,
			ProvisionalMatches = 0,
		},
		Retention = {
			FirstJoinUnix = 0,
			OnboardingClaimed = false,
			WinStreak = 0,
			BestWinStreak = 0,
			LoginStreakDay = 0,
			LastStreakDate = "",
			ContractDate = "",
			ContractProgress = {},
			ClaimedContracts = {},
			AllContractsBonusDate = "",
			RedeemedCodes = {},
			GroupRewardClaimed = false,
			TestDrivesUsed = {},
		},
		Monetization = {
			CrateKeys = 0,
			CratesOpened = 0,
			StarterPackPurchased = false,
			OwnedPasses = {
				DoubleCash = false,
				VIPClub = false,
				CustomFlex = false,
			},
			ActiveBoosts = {
				Cash2xUntil = 0,
				Rep2xUntil = 0,
			},
			ProcessedReceipts = {},
		},
		Season = {
			SeasonId = RetentionData.SEASON.Id,
			XP = 0,
			PremiumUnlocked = false,
			ClaimedFree = {},
			ClaimedPremium = {},
		},
		Settings = deepCopy(SchemaV4.DEFAULT_SETTINGS),
		TournamentReplays = {},
	}
end

---------------------------------------------------------------------
-- SLOT RECONCILIATION
---------------------------------------------------------------------
function SchemaV4.ReconcileCarSlot(carId: string, rawSlot: any): (GarageSlotV4, number)
	local defSlot = SchemaV4.CreateDefaultCarSlot(carId)
	if type(rawSlot) ~= "table" then
		return defSlot, 1
	end

	local repairs = 0
	local slot: any = deepCopy(rawSlot)
	fillMissing(slot, defSlot)

	if type(slot.OwnedUpgrades) ~= "table" then
		slot.OwnedUpgrades = deepCopy(defSlot.OwnedUpgrades)
		repairs += 1
	end
	if type(slot.Equipped) ~= "table" then
		slot.Equipped = deepCopy(defSlot.Equipped)
		repairs += 1
	end
	if type(slot.Cosmetics) ~= "table" then
		slot.Cosmetics = deepCopy(defSlot.Cosmetics)
		repairs += 1
	end
	if type(slot.Tuning) ~= "table" then
		slot.Tuning = deepCopy(defSlot.Tuning)
		repairs += 1
	end

	-- Ensure every stock upgrade is owned and every category has a valid equipped part
	for _, cat in ipairs(UpgradesData.CATEGORIES) do
		local list = UpgradesData.PARTS[cat]
		if list and list[1] then
			local stockId = list[1].Id
			slot.OwnedUpgrades[stockId] = true

			local eqId = slot.Equipped[cat]
			if type(eqId) ~= "string" or not UpgradesData.FindPart(cat, eqId) or not slot.OwnedUpgrades[eqId] then
				slot.Equipped[cat] = stockId
				repairs += 1
			end
		end
	end

	-- Clamp cosmetics
	if not isValidRGB(slot.Cosmetics.Paint) then
		slot.Cosmetics.Paint = deepCopy(defSlot.Cosmetics.Paint)
		repairs += 1
	end
	if not isValidRGB(slot.Cosmetics.RimColor) then
		slot.Cosmetics.RimColor = deepCopy(defSlot.Cosmetics.RimColor)
		repairs += 1
	end
	if type(slot.Cosmetics.Spoiler) ~= "string" or not CosmeticsData.FindSpoilerById(slot.Cosmetics.Spoiler) then
		slot.Cosmetics.Spoiler = defSlot.Cosmetics.Spoiler
		repairs += 1
	end
	if type(slot.Cosmetics.Livery) ~= "string" or not CosmeticsData.FindLiveryByCode(slot.Cosmetics.Livery) then
		slot.Cosmetics.Livery = "none"
		repairs += 1
	end
	slot.Cosmetics.UnderglowEnabled = slot.Cosmetics.UnderglowEnabled == true
	if not isValidRGB(slot.Cosmetics.UnderglowColor) then
		slot.Cosmetics.UnderglowColor = deepCopy(defSlot.Cosmetics.UnderglowColor)
		repairs += 1
	end
	if type(slot.Cosmetics.TireLettering) ~= "string" or not CosmeticsData.FindTireLetteringByCode(slot.Cosmetics.TireLettering) then
		slot.Cosmetics.TireLettering = "none"
		repairs += 1
	end
	if type(slot.Cosmetics.SmokeColor) ~= "string" or not CosmeticsData.FindSmokeColorByCode(slot.Cosmetics.SmokeColor) then
		slot.Cosmetics.SmokeColor = "default"
		repairs += 1
	end
	if type(slot.Cosmetics.FlameColor) ~= "string" or not CosmeticsData.FindFlameColorByCode(slot.Cosmetics.FlameColor) then
		slot.Cosmetics.FlameColor = "default"
		repairs += 1
	end

	local susPart = UpgradesData.GetPart("Suspension", slot.Equipped.Suspension or "sus_0")
	local minRH = if susPart and susPart.StanceMin then susPart.StanceMin else -0.45
	local maxRH = if susPart and susPart.StanceMax then susPart.StanceMax else 0.35
	local rawRH = if isFiniteNumber(slot.Cosmetics.RideHeight) then slot.Cosmetics.RideHeight else 0
	slot.Cosmetics.RideHeight = math.clamp(rawRH, minRH, maxRH)

	-- Clamp gear ratios & 2-Step Launch Control RPM
	for g = 1, 6 do
		local gKey = "G" .. tostring(g)
		local rawG = slot.Tuning[gKey]
		local val = if isFiniteNumber(rawG) then rawG else SchemaV4.DEFAULT_GEAR_RATIOS[gKey]
		slot.Tuning[gKey] = math.clamp(val, 0.45, 5.0)
	end
	local rawFD = slot.Tuning.FinalDrive
	slot.Tuning.FinalDrive = math.clamp(
		if isFiniteNumber(rawFD) then rawFD else SchemaV4.DEFAULT_GEAR_RATIOS.FinalDrive,
		2.0,
		5.5
	)
	local rawTwoStep = if isFiniteNumber(slot.Tuning.TwoStepRPM) then math.floor(slot.Tuning.TwoStepRPM) else 0
	slot.Tuning.TwoStepRPM = if rawTwoStep >= 2500 then math.clamp(rawTwoStep, 2500, 10500) else 0

	slot.BestQuarterET = if isFiniteNumber(slot.BestQuarterET) and slot.BestQuarterET > 0 then slot.BestQuarterET else 99.999
	slot.BestEighthET = if isFiniteNumber(slot.BestEighthET) and slot.BestEighthET > 0 then slot.BestEighthET else 99.999
	slot.BestTrapMPH = if isFiniteNumber(slot.BestTrapMPH) and slot.BestTrapMPH >= 0 then slot.BestTrapMPH else 0

	return slot, repairs
end

---------------------------------------------------------------------
-- FIELD-LEVEL VALIDATION & IN-PLACE REPAIR (NEVER WIPES WHOLE PROFILE)
---------------------------------------------------------------------
function SchemaV4.ValidateAndRepair(profile: any): (boolean, number, string?, { string })
	local notes: { string } = {}
	if type(profile) ~= "table" then
		return false, 0, "Profile is not a table", notes
	end

	-- Catastrophic corruption check: no cash, no garage slots, no owned cars -> refuse to overwrite DataStore
	if type(profile.GarageSlots) ~= "table" and type(profile.OwnedCars) ~= "table" and not isFiniteNumber(profile.Cash) then
		return false, 0, "Catastrophic profile structure corruption (missing Cash, OwnedCars, and GarageSlots)", notes
	end

	local def = SchemaV4.CreateDefaultProfile()
	local repaired = 0

	local function noteRepair(msg: string)
		repaired += 1
		table.insert(notes, msg)
	end

	profile.SchemaVersion = SchemaV4.VERSION

	if not isFiniteNumber(profile.Cash) or profile.Cash < 0 then
		profile.Cash = math.max(0, math.floor(if isFiniteNumber(profile.Cash) then profile.Cash else def.Cash))
		noteRepair("Repaired Cash")
	else
		profile.Cash = math.floor(profile.Cash)
	end

	-- Ensure top-level subtables exist
	for _, key in ipairs({ "Stats", "Story", "PvP", "Retention", "Monetization", "Season", "Settings" }) do
		if type(profile[key]) ~= "table" then
			profile[key] = deepCopy((def :: any)[key])
			noteRepair("Repaired missing table " .. key)
		else
			fillMissing(profile[key], (def :: any)[key])
		end
	end

	-- Validate & repair Stats
	for _, numField in ipairs({ "Wins", "Losses", "TournamentsWon" }) do
		local v = profile.Stats[numField]
		if not isFiniteNumber(v) or v < 0 then
			profile.Stats[numField] = 0
			noteRepair("Repaired Stats." .. numField)
		else
			profile.Stats[numField] = math.floor(v)
		end
	end
	for _, etField in ipairs({ "BestQuarterET", "BestEighthET", "BestHalfET", "BestMileET" }) do
		local v = profile.Stats[etField]
		if not isFiniteNumber(v) or v <= 0 then
			profile.Stats[etField] = 99.999
			noteRepair("Repaired Stats." .. etField)
		end
	end
	if not isFiniteNumber(profile.Stats.BestTrapMPH) or profile.Stats.BestTrapMPH < 0 then
		profile.Stats.BestTrapMPH = 0
		noteRepair("Repaired Stats.BestTrapMPH")
	end

	-- Validate & repair PvP
	if not isFiniteNumber(profile.PvP.ELO) or profile.PvP.ELO < 100 then
		profile.PvP.ELO = math.max(100, math.floor(if isFiniteNumber(profile.PvP.ELO) then profile.PvP.ELO else 1000))
		noteRepair("Repaired PvP.ELO")
	else
		profile.PvP.ELO = math.floor(profile.PvP.ELO)
	end
	for _, pvpNum in ipairs({ "Wins", "Losses", "WinStreak", "ProvisionalMatches" }) do
		local v = profile.PvP[pvpNum]
		if not isFiniteNumber(v) or v < 0 then
			profile.PvP[pvpNum] = 0
			noteRepair("Repaired PvP." .. pvpNum)
		else
			profile.PvP[pvpNum] = math.floor(v)
		end
	end
	if not isFiniteNumber(profile.PvP.BestELO) or profile.PvP.BestELO < profile.PvP.ELO then
		profile.PvP.BestELO = math.max(1000, profile.PvP.ELO)
	end

	-- Validate & repair GarageSlots <-> OwnedCars
	local validSlots: { [string]: GarageSlotV4 } = {}
	if type(profile.GarageSlots) == "table" then
		for carId, rawSlot in pairs(profile.GarageSlots) do
			if type(carId) == "string" and CarsData.FindById(carId) then
				local cleanSlot, slotRepairs = SchemaV4.ReconcileCarSlot(carId, rawSlot)
				validSlots[carId] = cleanSlot
				if slotRepairs > 0 then
					noteRepair(string.format("Repaired slot %s (%d fields)", carId, slotRepairs))
				end
			else
				noteRepair("Removed unknown GarageSlot key " .. tostring(carId))
			end
		end
	else
		noteRepair("Repaired missing GarageSlots")
	end

	if type(profile.OwnedCars) == "table" then
		for carId, owned in pairs(profile.OwnedCars) do
			if owned == true and type(carId) == "string" and CarsData.FindById(carId) and not validSlots[carId] then
				validSlots[carId] = SchemaV4.CreateDefaultCarSlot(carId)
				noteRepair("Restored missing GarageSlot for owned car " .. carId)
			end
		end
	end

	if next(validSlots) == nil then
		validSlots.civic_92 = SchemaV4.CreateDefaultCarSlot("civic_92", "ducktail")
		noteRepair("Guaranteed starter car civic_92")
	end

	profile.GarageSlots = validSlots
	local cleanOwned: { [string]: boolean } = {}
	for carId in pairs(validSlots) do
		cleanOwned[carId] = true
	end
	profile.OwnedCars = cleanOwned

	if type(profile.SelectedCar) ~= "string" or not validSlots[profile.SelectedCar] then
		profile.SelectedCar = if validSlots.civic_92 then "civic_92" else (next(validSlots) or "civic_92")
		noteRepair("Repaired SelectedCar")
	end

	-- Story invariants
	if type(profile.Story.UnlockedTracks) ~= "table" then
		profile.Story.UnlockedTracks = { alpine_highway = true }
		noteRepair("Repaired Story.UnlockedTracks")
	end
	profile.Story.UnlockedTracks.alpine_highway = true
	if not isFiniteNumber(profile.Story.CurrentChapter) or profile.Story.CurrentChapter < 1 then
		profile.Story.CurrentChapter = 1
		noteRepair("Repaired Story.CurrentChapter")
	end
	if not isFiniteNumber(profile.Story.Reputation) or profile.Story.Reputation < 0 then
		profile.Story.Reputation = 0
		noteRepair("Repaired Story.Reputation")
	end
	for _, storyMap in ipairs({ "CompletedEvents", "ClaimedBossCars", "Choices", "Collectibles", "SeenCutscenes" }) do
		if type(profile.Story[storyMap]) ~= "table" then
			profile.Story[storyMap] = {}
			noteRepair("Repaired Story." .. storyMap)
		end
	end

	-- Retention / Monetization / Season invariants
	if not isFiniteNumber(profile.Retention.FirstJoinUnix) or profile.Retention.FirstJoinUnix <= 0 then
		profile.Retention.FirstJoinUnix = os.time()
	end
	profile.Monetization.CrateKeys = math.max(0, math.floor(if isFiniteNumber(profile.Monetization.CrateKeys) then profile.Monetization.CrateKeys else 0))
	profile.Monetization.CratesOpened = math.max(0, math.floor(if isFiniteNumber(profile.Monetization.CratesOpened) then profile.Monetization.CratesOpened else 0))
	profile.Season.XP = math.max(0, math.floor(if isFiniteNumber(profile.Season.XP) then profile.Season.XP else 0))
	if profile.Season.SeasonId ~= RetentionData.SEASON.Id then
		profile.Season.SeasonId = RetentionData.SEASON.Id
		profile.Season.XP = 0
		profile.Season.PremiumUnlocked = false
		profile.Season.ClaimedFree = {}
		profile.Season.ClaimedPremium = {}
	end

	-- Settings & TournamentReplays invariants
	profile.Settings.HapticsEnabled = profile.Settings.HapticsEnabled ~= false
	if type(profile.Settings.Keybinds) ~= "table" then
		profile.Settings.Keybinds = deepCopy(SchemaV4.DEFAULT_SETTINGS.Keybinds)
		noteRepair("Repaired Settings.Keybinds")
	end
	if type(profile.Settings.GamepadBinds) ~= "table" then
		profile.Settings.GamepadBinds = deepCopy(SchemaV4.DEFAULT_SETTINGS.GamepadBinds)
		noteRepair("Repaired Settings.GamepadBinds")
	end

	if type(profile.TournamentReplays) ~= "table" then
		profile.TournamentReplays = {}
		noteRepair("Repaired TournamentReplays")
	elseif #profile.TournamentReplays > SchemaV4.MAX_TOURNAMENT_REPLAYS then
		while #profile.TournamentReplays > SchemaV4.MAX_TOURNAMENT_REPLAYS do
			table.remove(profile.TournamentReplays, 1)
		end
		noteRepair("Trimmed TournamentReplays to cap")
	end

	return (repaired == 0), repaired, nil, notes
end

---------------------------------------------------------------------
-- CRITICAL-FIELD INTEGRITY CHECKSUM (FNV-1a 32-bit, deterministic)
---------------------------------------------------------------------
local FNV_OFFSET_BASIS = 2166136261
local FNV_PRIME = 16777619

local function fnv1aHex(str: string): string
	local hash = FNV_OFFSET_BASIS
	for i = 1, #str do
		hash = bit32.bxor(hash, string.byte(str, i))
		-- 32-bit unsigned multiply with FNV_PRIME (split to keep exact 53-bit float precision)
		local lo = bit32.band(hash, 0xFFFF) * FNV_PRIME
		local hi = bit32.rshift(hash, 16) * FNV_PRIME
		hash = bit32.band(lo + bit32.lshift(bit32.band(hi, 0xFFFF), 16), 0xFFFFFFFF)
	end
	return string.format("%08x", hash)
end

function SchemaV4.ComputeCriticalChecksum(profile: any): string
	if type(profile) ~= "table" then
		return "00000000"
	end

	local parts: { string } = {}
	table.insert(parts, "v4")
	table.insert(parts, "cash=" .. tostring(math.floor(tonumber(profile.Cash) or 0)))

	-- Sorted owned cars & per-car critical inventory/equipped state
	local carIds: { string } = {}
	if type(profile.GarageSlots) == "table" then
		for carId in pairs(profile.GarageSlots) do
			if type(carId) == "string" then
				table.insert(carIds, carId)
			end
		end
		table.sort(carIds)
	end

	for _, carId in ipairs(carIds) do
		local slot = profile.GarageSlots[carId]
		if type(slot) == "table" then
			local ownedCount = 0
			if type(slot.OwnedUpgrades) == "table" then
				for _, isOwned in pairs(slot.OwnedUpgrades) do
					if isOwned == true then
						ownedCount += 1
					end
				end
			end
			local eqParts: { string } = {}
			if type(slot.Equipped) == "table" then
				for _, cat in ipairs(UpgradesData.CATEGORIES) do
					table.insert(eqParts, tostring(slot.Equipped[cat] or ""))
				end
			end
			table.insert(parts, carId .. ":" .. tostring(ownedCount) .. ":" .. table.concat(eqParts, ","))
		end
	end

	local stats = if type(profile.Stats) == "table" then profile.Stats else {}
	table.insert(
		parts,
		string.format(
			"st=%d,%d,%d,%.3f",
			math.floor(tonumber(stats.Wins) or 0),
			math.floor(tonumber(stats.Losses) or 0),
			math.floor(tonumber(stats.TournamentsWon) or 0),
			tonumber(stats.BestQuarterET) or 99.999
		)
	)

	local mon = if type(profile.Monetization) == "table" then profile.Monetization else {}
	local passes = if type(mon.OwnedPasses) == "table" then mon.OwnedPasses else {}
	table.insert(
		parts,
		string.format(
			"mon=%d,%d,%d%d%d",
			math.floor(tonumber(mon.CrateKeys) or 0),
			math.floor(tonumber(mon.CratesOpened) or 0),
			if passes.DoubleCash == true then 1 else 0,
			if passes.VIPClub == true then 1 else 0,
			if passes.CustomFlex == true then 1 else 0
		)
	)

	return fnv1aHex(table.concat(parts, "|"))
end

function SchemaV4.VerifyChecksum(profile: any): (boolean, string, string)
	local expected = SchemaV4.ComputeCriticalChecksum(profile)
	local stored = if type(profile) == "table" and type(profile._Checksum) == "string" then profile._Checksum else ""
	if stored == "" then
		-- Legacy v1-v3 save without checksum yet -> treat as valid pre-v4
		return true, stored, expected
	end
	return (stored == expected), stored, expected
end

---------------------------------------------------------------------
-- COMPACT DATASTORE SERIALIZATION (BACKWARDS-COMPATIBLE WITH V1-V4)
---------------------------------------------------------------------
local function roundDec(v: any, decimals: number): number?
	if not isFiniteNumber(v) then
		return nil
	end
	local mult = 10 ^ decimals
	return math.floor(v * mult + 0.5) / mult
end

local function pruneFalseMap(tbl: any)
	if type(tbl) ~= "table" then
		return
	end
	for k, v in pairs(tbl) do
		if v == false then
			tbl[k] = nil
		end
	end
end

-- Packs a canonical Schema v4 profile into a leaner DataStore-ready blob:
-- rounds floats, strips redundant false flags, and encodes replay sample dicts into numeric tuples.
function SchemaV4.PackForStorage(profile: any): any
	local packed = deepCopy(profile)
	if type(packed) ~= "table" then
		return packed
	end

	-- 1. Round career ET/MPH floats
	if type(packed.Stats) == "table" then
		for _, k in ipairs({ "BestQuarterET", "BestEighthET", "BestHalfET", "BestMileET" }) do
			if isFiniteNumber(packed.Stats[k]) then
				packed.Stats[k] = roundDec(packed.Stats[k], 3)
			end
		end
		if isFiniteNumber(packed.Stats.BestTrapMPH) then
			packed.Stats.BestTrapMPH = roundDec(packed.Stats.BestTrapMPH, 1)
		end
	end

	-- 2. Round per-car floats & prune false OwnedUpgrades
	if type(packed.GarageSlots) == "table" then
		for _, slot in pairs(packed.GarageSlots) do
			if type(slot) == "table" then
				pruneFalseMap(slot.OwnedUpgrades)
				if isFiniteNumber(slot.BestQuarterET) then
					slot.BestQuarterET = roundDec(slot.BestQuarterET, 3)
				end
				if type(slot.Tuning) == "table" then
					if isFiniteNumber(slot.Tuning.FinalDrive) then
						slot.Tuning.FinalDrive = roundDec(slot.Tuning.FinalDrive, 2)
					end
					if isFiniteNumber(slot.Tuning.RideHeight) then
						slot.Tuning.RideHeight = roundDec(slot.Tuning.RideHeight, 2)
					end
					if type(slot.Tuning.Gears) == "table" then
						for gi = 1, #slot.Tuning.Gears do
							if isFiniteNumber(slot.Tuning.Gears[gi]) then
								slot.Tuning.Gears[gi] = roundDec(slot.Tuning.Gears[gi], 2)
							end
						end
					end
				end
			end
		end
	end

	-- 3. Prune false flags in Story / Retention / Monetization maps
	if type(packed.Story) == "table" then
		pruneFalseMap(packed.Story.CompletedEvents)
		pruneFalseMap(packed.Story.UnlockedTracks)
		pruneFalseMap(packed.Story.ClaimedBossCars)
		pruneFalseMap(packed.Story.Collectibles)
		pruneFalseMap(packed.Story.SeenCutscenes)
	end
	if type(packed.Retention) == "table" then
		pruneFalseMap(packed.Retention.RedeemedCodes)
		pruneFalseMap(packed.Retention.TestDrivesUsed)
	end
	if type(packed.Monetization) == "table" then
		pruneFalseMap(packed.Monetization.ProcessedReceipts)
	end

	-- 4. Compress TournamentReplays sample dicts -> numeric 7-tuples { t, pd, od, pm, om, pg, pn }
	if type(packed.TournamentReplays) == "table" then
		for _, rp in ipairs(packed.TournamentReplays) do
			if type(rp) == "table" and type(rp.Samples) == "table" then
				local tuples: { { number } } = {}
				for _, s in ipairs(rp.Samples) do
					if type(s) == "table" then
						if s.t ~= nil then
							table.insert(tuples, {
								roundDec(s.t, 2) or 0,
								roundDec(s.pd, 1) or 0,
								roundDec(s.od, 1) or 0,
								math.floor((tonumber(s.pm) or 0) + 0.5),
								math.floor((tonumber(s.om) or 0) + 0.5),
								math.floor(tonumber(s.pg) or 1),
								if s.pn == 1 or s.pn == true then 1 else 0,
							})
						elseif s[1] ~= nil then
							table.insert(tuples, s)
						end
					end
				end
				rp.Samples = tuples
			end
		end
	end

	packed._Packed = 1
	return packed
end

-- Unpacks a stored blob back into canonical Schema v4 shape.
-- Fully backwards-compatible: uncompressed v1-v4 saves pass through untouched.
function SchemaV4.UnpackFromStorage(blob: any): any
	if type(blob) ~= "table" then
		return blob
	end
	if blob._Packed ~= 1 then
		return blob
	end
	local unpacked = deepCopy(blob)
	unpacked._Packed = nil

	if type(unpacked.TournamentReplays) == "table" then
		for _, rp in ipairs(unpacked.TournamentReplays) do
			if type(rp) == "table" and type(rp.Samples) == "table" then
				local expanded: { any } = {}
				for _, s in ipairs(rp.Samples) do
					if type(s) == "table" then
						if s[1] ~= nil and s.t == nil then
							table.insert(expanded, {
								t = tonumber(s[1]) or 0,
								pd = tonumber(s[2]) or 0,
								od = tonumber(s[3]) or 0,
								pm = tonumber(s[4]) or 0,
								om = tonumber(s[5]) or 0,
								pg = tonumber(s[6]) or 1,
								pn = tonumber(s[7]) or 0,
							})
						else
							table.insert(expanded, s)
						end
					end
				end
				rp.Samples = expanded
			end
		end
	end

	return unpacked
end

return SchemaV4
