--!strict
-- GameConfig.luau
-- Backwards-compatible central facade over ReplicatedStorage/Modules/Data/*
-- plus shared gear ratio defaults and Schema v2 per-car GarageSlot constructors.

local DataFolder = script.Parent:WaitForChild("Data")

local CarsData = require(DataFolder:WaitForChild("CarsData"))
local UpgradesData = require(DataFolder:WaitForChild("UpgradesData"))
local CosmeticsData = require(DataFolder:WaitForChild("CosmeticsData"))
local TracksData = require(DataFolder:WaitForChild("TracksData"))
local OpponentsData = require(DataFolder:WaitForChild("OpponentsData"))
local StoryData = require(DataFolder:WaitForChild("StoryData"))
local AudioData = require(DataFolder:WaitForChild("AudioData"))
local RetentionData = require(DataFolder:WaitForChild("RetentionData"))
local MonetizationData = require(DataFolder:WaitForChild("MonetizationData"))
local PvPData = require(DataFolder:WaitForChild("PvPData"))
local AdminData = require(DataFolder:WaitForChild("AdminData"))

local GameConfig = {}

-- Direct access to modular data tables
GameConfig.Data = {
	Cars = CarsData,
	Upgrades = UpgradesData,
	Cosmetics = CosmeticsData,
	Tracks = TracksData,
	Opponents = OpponentsData,
	Story = StoryData,
	Audio = AudioData,
	Retention = RetentionData,
	Monetization = MonetizationData,
	PvP = PvPData,
	Admin = AdminData,
}

-- Backwards-compatible v1 exports
GameConfig.TRACK = TracksData.TRACK
GameConfig.TRACKS = TracksData.LIST
GameConfig.CARS = CarsData.LIST
GameConfig.UPGRADE_CATEGORIES = UpgradesData.CATEGORIES
GameConfig.UPGRADES = UpgradesData.PARTS
GameConfig.PAINTS = CosmeticsData.PAINTS
GameConfig.RIM_COLORS = CosmeticsData.RIM_COLORS
GameConfig.SPOILERS = CosmeticsData.SPOILERS
GameConfig.LIVERIES = CosmeticsData.LIVERIES
GameConfig.UNDERGLOW_COLORS = CosmeticsData.UNDERGLOW_COLORS
GameConfig.TIRE_LETTERING = CosmeticsData.TIRE_LETTERING
GameConfig.SMOKE_COLORS = CosmeticsData.SMOKE_COLORS
GameConfig.FLAME_COLORS = CosmeticsData.FLAME_COLORS
GameConfig.OPPONENTS = OpponentsData.LIST
GameConfig.LEAGUES = OpponentsData.LEAGUES
GameConfig.TOURNAMENTS = OpponentsData.TOURNAMENTS
GameConfig.STORY_CHAPTERS = StoryData.CHAPTERS
GameConfig.SOUND_IDS = AudioData.SOUND_IDS
GameConfig.RETENTION = RetentionData
GameConfig.MONETIZATION = MonetizationData
GameConfig.PVP = PvPData
GameConfig.ADMIN = AdminData

GameConfig.PROFILE_SCHEMA_VERSION = 3

GameConfig.DEFAULT_GEAR_RATIOS = {
	G1 = 3.25,
	G2 = 2.15,
	G3 = 1.55,
	G4 = 1.18,
	G5 = 0.94,
	G6 = 0.78,
	FinalDrive = 3.90,
	TwoStepRPM = 0, -- 0 = OFF; unlocked at ECU Stage 2+ (2500..9000 RPM)
}

-- Lookup helpers
function GameConfig.FindCarById(carId: string): any?
	return CarsData.FindById(carId)
end

function GameConfig.GetCarById(carId: string): any
	return CarsData.GetById(carId)
end

function GameConfig.FindUpgrade(category: string, upgradeId: string): any?
	return UpgradesData.FindPart(category, upgradeId)
end

function GameConfig.GetUpgrade(category: string, upgradeId: string): any?
	return UpgradesData.GetPart(category, upgradeId)
end

function GameConfig.FindOpponentById(oppId: string): any?
	return OpponentsData.FindById(oppId)
end

function GameConfig.GetOpponentById(oppId: string): any
	return OpponentsData.GetById(oppId)
end

function GameConfig.GetOpponentsByLeague(leagueId: string): { any }
	return OpponentsData.GetByLeague(leagueId)
end

function GameConfig.FindLeagueById(leagueId: string): any?
	return OpponentsData.FindLeagueById(leagueId)
end

function GameConfig.FindTournamentById(tourneyId: string): any?
	return OpponentsData.FindTournamentById(tourneyId)
end

function GameConfig.GetStorySpeaker(speakerKey: string): any
	return StoryData.GetSpeaker(speakerKey)
end

function GameConfig.FindStoryChapterById(chapterId: string): any?
	return StoryData.FindChapterById(chapterId)
end

function GameConfig.FindStoryEventById(eventId: string): (any?, any?)
	return StoryData.FindEventById(eventId)
end

function GameConfig.GetStoryTotalEvents(): number
	return StoryData.GetTotalEventCount()
end

function GameConfig.FindTrackById(trackId: string): any?
	return TracksData.FindById(trackId)
end

function GameConfig.GetTrackById(trackId: string): any
	return TracksData.GetById(trackId)
end

function GameConfig.TrackSupportsDistance(trackId: string, distanceName: string): boolean
	return TracksData.SupportsDistance(trackId, distanceName)
end

function GameConfig.GetTrackDefaultDistance(trackId: string): string
	return TracksData.GetDefaultDistance(trackId)
end

function GameConfig.FindSpoilerById(spoilerId: string): any?
	return CosmeticsData.FindSpoilerById(spoilerId)
end

function GameConfig.FindLiveryByCode(code: string): any?
	return CosmeticsData.FindLiveryByCode(code)
end

function GameConfig.FindTireLetteringByCode(code: string): any?
	return CosmeticsData.FindTireLetteringByCode(code)
end

function GameConfig.FindSmokeColorByCode(code: string): any?
	return CosmeticsData.FindSmokeColorByCode(code)
end

function GameConfig.FindFlameColorByCode(code: string): any?
	return CosmeticsData.FindFlameColorByCode(code)
end

function GameConfig.FindUpgradeAnyCategory(upgradeId: string): (any?, string?)
	return UpgradesData.FindPartAnyCategory(upgradeId)
end

-- Per-car GarageSlot factory (Schema v2)
function GameConfig.CreateDefaultCarSlot(carId: string, defaultSpoiler: string?): any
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
			G1 = GameConfig.DEFAULT_GEAR_RATIOS.G1,
			G2 = GameConfig.DEFAULT_GEAR_RATIOS.G2,
			G3 = GameConfig.DEFAULT_GEAR_RATIOS.G3,
			G4 = GameConfig.DEFAULT_GEAR_RATIOS.G4,
			G5 = GameConfig.DEFAULT_GEAR_RATIOS.G5,
			G6 = GameConfig.DEFAULT_GEAR_RATIOS.G6,
			FinalDrive = GameConfig.DEFAULT_GEAR_RATIOS.FinalDrive,
			TwoStepRPM = GameConfig.DEFAULT_GEAR_RATIOS.TwoStepRPM,
		},
		BestQuarterET = 99.999,
		BestEighthET = 99.999,
		BestTrapMPH = 0,
	}
end

-- Safe helper that resolves the active (or specified) car's GarageSlot on both v2 and legacy v1 tables
function GameConfig.GetCarSlot(profile: any, carId: string?): any
	local targetId = carId or (profile and profile.SelectedCar) or "civic_92"
	if type(profile) == "table" and type(profile.GarageSlots) == "table" then
		local slot = profile.GarageSlots[targetId]
		if type(slot) == "table" then
			return slot
		end
	end
	-- Legacy v1 fallback if an older/unmigrated table is passed
	if type(profile) == "table" and type(profile.Equipped) == "table" then
		return {
			OwnedUpgrades = profile.OwnedUpgrades or UpgradesData.CreateDefaultOwned(),
			Equipped = profile.Equipped,
			Cosmetics = profile.Cosmetics or GameConfig.CreateDefaultCarSlot(targetId).Cosmetics,
			Tuning = profile.Tuning or GameConfig.CreateDefaultCarSlot(targetId).Tuning,
			BestQuarterET = if profile.Stats then (profile.Stats.BestQuarterET or 99.999) else 99.999,
			BestEighthET = if profile.Stats then (profile.Stats.BestEighthET or 99.999) else 99.999,
			BestTrapMPH = if profile.Stats then (profile.Stats.BestTrapMPH or 0) else 0,
		}
	end
	return GameConfig.CreateDefaultCarSlot(targetId)
end

function GameConfig.CreateDefaultProfile(): any
	local starterId = "civic_92"
	return {
		SchemaVersion = GameConfig.PROFILE_SCHEMA_VERSION,
		Cash = 3500,
		SelectedCar = starterId,
		OwnedCars = { [starterId] = true },
		GarageSlots = {
			[starterId] = GameConfig.CreateDefaultCarSlot(starterId, "ducktail"),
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
		},
		PvP = {
			ELO = 1000,
			Wins = 0,
			Losses = 0,
			WinStreak = 0,
			BestELO = 1000,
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
	}
end

return GameConfig
