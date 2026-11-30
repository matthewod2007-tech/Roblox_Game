--!strict
-- GameConfig.luau
-- Central configuration for Pixel Drag Racer: cars, upgrades, paints, opponents, and track settings.

local GameConfig = {}

GameConfig.TRACK = {
	START_X = 0,
	LANE_PLAYER_Z = 5.2,
	LANE_AI_Z = -5.2,
	ROAD_Y = 0,
	STUDS_PER_FOOT = 1.0, -- 1 stud = 1 ft for crisp 1/8 (660) & 1/4 (1320) mile drag strips
	DISTANCES = {
		["1/8 Mile"] = 660,
		["1/4 Mile"] = 1320,
	},
}

GameConfig.DEFAULT_GEAR_RATIOS = {
	G1 = 3.25,
	G2 = 2.15,
	G3 = 1.55,
	G4 = 1.18,
	G5 = 0.94,
	G6 = 0.78,
	FinalDrive = 3.90,
}

GameConfig.CARS = {
	{
		Id = "civic_92",
		Name = "Civic Hatch '92",
		Class = "D",
		Price = 0,
		BaseHP = 175,
		BaseWeight = 2350, -- lbs
		BaseGrip = 0.78,
		Redline = 7800,
		IdleRPM = 950,
		Style = "Hatch",
		DefaultColor = { 225, 55, 55 },
		Description = "Lightweight JDM hatchback. High-revving starter build with huge tuning potential.",
	},
	{
		Id = "skyline_95",
		Name = "Skyline GT-95",
		Class = "B",
		Price = 12000,
		BaseHP = 340,
		BaseWeight = 3150,
		BaseGrip = 0.96,
		Redline = 8200,
		IdleRPM = 900,
		Style = "Coupe",
		DefaultColor = { 45, 115, 235 },
		Description = "AWD twin-turbo legend. Launches brutally off the line with minimal wheelspin.",
	},
	{
		Id = "charger_70",
		Name = "Charger R/T '70",
		Class = "A",
		Price = 28000,
		BaseHP = 520,
		BaseWeight = 3550,
		BaseGrip = 0.88,
		Redline = 6800,
		IdleRPM = 800,
		Style = "Muscle",
		DefaultColor = { 240, 125, 25 },
		Description = "Classic American muscle. Massive low-end torque and thunderous launches.",
	},
	{
		Id = "apex_gt",
		Name = "Apex V10 GT",
		Class = "S",
		Price = 65000,
		BaseHP = 780,
		BaseWeight = 2850,
		BaseGrip = 1.08,
		Redline = 9000,
		IdleRPM = 1100,
		Style = "Supercar",
		DefaultColor = { 245, 205, 35 },
		Description = "Exotic mid-engine drag weapon. Screaming 9,000 RPM redline and razor-sharp aero.",
	},
}

GameConfig.UPGRADE_CATEGORIES = { "Engine", "Turbo", "Tires", "ECU", "Weight", "NOS" }

GameConfig.UPGRADES = {
	Engine = {
		{ Id = "eng_0", Name = "Stock Block", Price = 0, HP = 0, Redline = 0, Weight = 0 },
		{ Id = "eng_1", Name = "Forged Pistons", Price = 2200, HP = 95, Redline = 300, Weight = -20 },
		{ Id = "eng_2", Name = "2JZ Swap", Price = 7500, HP = 260, Redline = 600, Weight = 40 },
		{ Id = "eng_3", Name = "LS7 V8 Swap", Price = 18500, HP = 520, Redline = 400, Weight = 80 },
		{ Id = "eng_4", Name = "F1X Billet V10", Price = 45000, HP = 980, Redline = 1100, Weight = -50 },
	},
	Turbo = {
		{ Id = "trb_0", Name = "Naturally Aspirated", Price = 0, HP = 0, MaxPSI = 0, Visual = "None" },
		{ Id = "trb_1", Name = "Street T3 Turbo", Price = 2600, HP = 115, MaxPSI = 14, Visual = "Intercooler" },
		{ Id = "trb_2", Name = "Twin Ball-Bearing", Price = 9200, HP = 320, MaxPSI = 26, Visual = "Intercooler" },
		{ Id = "trb_3", Name = "Roots Supercharger", Price = 21000, HP = 610, MaxPSI = 32, Visual = "Blower" },
		{ Id = "trb_4", Name = "24K Gold Big Turbo", Price = 52000, HP = 1120, MaxPSI = 45, Visual = "Blower" },
	},
	Tires = {
		{ Id = "tir_0", Name = "Street Radials", Price = 0, Grip = 0.0, Visual = "Street" },
		{ Id = "tir_1", Name = "Semi-Slicks", Price = 1800, Grip = 0.16, Visual = "Sport" },
		{ Id = "tir_2", Name = "Nitto Drag Radials", Price = 5800, Grip = 0.34, Visual = "Slick" },
		{ Id = "tir_3", Name = "Pro Hoosier Slicks", Price = 16000, Grip = 0.58, Visual = "ProSlick" },
	},
	ECU = {
		{ Id = "ecu_0", Name = "Factory ECU", Price = 0, HP = 0, Redline = 0, ShiftBonus = 0.0 },
		{ Id = "ecu_1", Name = "Stage 1 Flash", Price = 1500, HP = 45, Redline = 350, ShiftBonus = 0.04 },
		{ Id = "ecu_2", Name = "Standalone 2-Step", Price = 6200, HP = 140, Redline = 700, ShiftBonus = 0.08 },
		{ Id = "ecu_3", Name = "Pro Motec Race ECU", Price = 19000, HP = 310, Redline = 1000, ShiftBonus = 0.13 },
	},
	Weight = {
		{ Id = "wgt_0", Name = "Full Interior", Price = 0, Weight = 0 },
		{ Id = "wgt_1", Name = "Stripped Rear Seats", Price = 1400, Weight = -180 },
		{ Id = "wgt_2", Name = "Carbon Hood & Rollcage", Price = 5200, Weight = -420 },
		{ Id = "wgt_3", Name = "Full Carbon Tub", Price = 15500, Weight = -720 },
	},
	NOS = {
		{ Id = "nos_0", Name = "No Nitrous", Price = 0, ShotHP = 0, Duration = 0 },
		{ Id = "nos_1", Name = "75-Shot Dry NOS", Price = 2400, ShotHP = 120, Duration = 2.6 },
		{ Id = "nos_2", Name = "150-Shot Wet NOS", Price = 7800, ShotHP = 290, Duration = 3.4 },
		{ Id = "nos_3", Name = "Demon 300-Shot", Price = 22000, ShotHP = 620, Duration = 4.2 },
	},
}

GameConfig.PAINTS = {
	{ Name = "Crimson Red", RGB = { 225, 50, 50 } },
	{ Name = "Bayside Blue", RGB = { 35, 110, 235 } },
	{ Name = "Hemi Orange", RGB = { 245, 120, 25 } },
	{ Name = "Championship White", RGB = { 240, 242, 246 } },
	{ Name = "Midnight Black", RGB = { 32, 34, 40 } },
	{ Name = "Acid Lime", RGB = { 120, 230, 55 } },
	{ Name = "Sunset Yellow", RGB = { 248, 205, 35 } },
	{ Name = "Midnight Purple", RGB = { 118, 48, 195 } },
	{ Name = "Sakura Pink", RGB = { 245, 105, 175 } },
	{ Name = "Gunmetal Silver", RGB = { 130, 140, 152 } },
}

GameConfig.RIM_COLORS = {
	{ Name = "Alloy Silver", RGB = { 205, 210, 218 } },
	{ Name = "Matte Black", RGB = { 28, 30, 34 } },
	{ Name = "TE37 Bronze", RGB = { 168, 124, 66 } },
	{ Name = "24K Gold", RGB = { 235, 188, 52 } },
	{ Name = "Race White", RGB = { 245, 245, 248 } },
	{ Name = "Crimson Lip", RGB = { 215, 45, 55 } },
}

GameConfig.SPOILERS = {
	{ Id = "none", Name = "No Wing" },
	{ Id = "ducktail", Name = "Ducktail Lip" },
	{ Id = "gt_wing", Name = "GT Carbon Wing" },
	{ Id = "drag_chute", Name = "Pro Drag Wing" },
}

GameConfig.OPPONENTS = {
	{
		Id = "rookie",
		Name = "Street Rookie",
		CarId = "civic_92",
		Paint = { 130, 140, 152 },
		RimColor = { 205, 210, 218 },
		Spoiler = "none",
		TargetQuarterET = 13.6,
		Reward = 1400,
		DifficultyLabel = "EASY",
		BadgeColor = { 70, 210, 110 },
	},
	{
		Id = "tuner",
		Name = "Midnight Tuner",
		CarId = "skyline_95",
		Paint = { 118, 48, 195 },
		RimColor = { 168, 124, 66 },
		Spoiler = "gt_wing",
		TargetQuarterET = 10.9,
		Reward = 3800,
		DifficultyLabel = "MEDIUM",
		BadgeColor = { 245, 190, 45 },
	},
	{
		Id = "dragking",
		Name = "Drag Strip King",
		CarId = "charger_70",
		Paint = { 32, 34, 40 },
		RimColor = { 235, 188, 52 },
		Spoiler = "ducktail",
		TargetQuarterET = 8.8,
		Reward = 9500,
		DifficultyLabel = "HARD",
		BadgeColor = { 245, 115, 45 },
	},
	{
		Id = "boss",
		Name = "Pixel Apex Boss",
		CarId = "apex_gt",
		Paint = { 225, 50, 50 },
		RimColor = { 28, 30, 34 },
		Spoiler = "drag_chute",
		TargetQuarterET = 6.9,
		Reward = 24000,
		DifficultyLabel = "EXTREME",
		BadgeColor = { 235, 55, 95 },
	},
}

-- Verified Roblox Creator Store SoundIds (with automatic fallbacks in SoundController)
GameConfig.SOUND_IDS = {
	EngineLoop = "rbxassetid://6667206432",
	EngineV8Loop = "rbxassetid://338224404",
	EngineFallback = "rbxassetid://6593564565",
	ShiftPop = "rbxassetid://224565223",
	TurboBOV = "rbxassetid://8662732474",
	TireScreech = "rbxassetid://262353320",
	TireScreechFallback = "rbxassetid://6015314766",
	NosLoop = "rbxassetid://1772179915",
	CountdownBeep = "rbxassetid://1044630916",
	CountdownBeepFallback = "rbxassetid://9125387654",
	GreenGo = "rbxassetid://1044630916",
	GreenGoHorn = "rbxassetid://9120386436",
	RedFalseStart = "rbxassetid://9125387654",
	CashRegister = "rbxassetid://8950345483",
}

function GameConfig.GetCarById(carId: string)
	for _, car in ipairs(GameConfig.CARS) do
		if car.Id == carId then
			return car
		end
	end
	return GameConfig.CARS[1]
end

function GameConfig.GetUpgrade(category: string, upgradeId: string)
	local list = GameConfig.UPGRADES[category]
	if not list then
		return nil
	end
	for _, item in ipairs(list) do
		if item.Id == upgradeId then
			return item
		end
	end
	return list[1]
end

function GameConfig.GetOpponentById(oppId: string)
	for _, opp in ipairs(GameConfig.OPPONENTS) do
		if opp.Id == oppId then
			return opp
		end
	end
	return GameConfig.OPPONENTS[1]
end

function GameConfig.CreateDefaultProfile()
	return {
		Cash = 3500,
		SelectedCar = "civic_92",
		OwnedCars = { civic_92 = true },
		Equipped = {
			Engine = "eng_0",
			Turbo = "trb_0",
			Tires = "tir_0",
			ECU = "ecu_0",
			Weight = "wgt_0",
			NOS = "nos_0",
		},
		OwnedUpgrades = {
			eng_0 = true,
			trb_0 = true,
			tir_0 = true,
			ecu_0 = true,
			wgt_0 = true,
			nos_0 = true,
		},
		Cosmetics = {
			Paint = { 225, 55, 55 },
			RimColor = { 205, 210, 218 },
			Spoiler = "ducktail",
			RideHeight = 0.0, -- -0.45 (slammed) to 0.35 (lifted)
		},
		Tuning = {
			G1 = GameConfig.DEFAULT_GEAR_RATIOS.G1,
			G2 = GameConfig.DEFAULT_GEAR_RATIOS.G2,
			G3 = GameConfig.DEFAULT_GEAR_RATIOS.G3,
			G4 = GameConfig.DEFAULT_GEAR_RATIOS.G4,
			G5 = GameConfig.DEFAULT_GEAR_RATIOS.G5,
			G6 = GameConfig.DEFAULT_GEAR_RATIOS.G6,
			FinalDrive = GameConfig.DEFAULT_GEAR_RATIOS.FinalDrive,
		},
		Stats = {
			Wins = 0,
			Losses = 0,
			BestQuarterET = 99.999,
			BestEighthET = 99.999,
			BestTrapMPH = 0,
		},
	}
end

return GameConfig
