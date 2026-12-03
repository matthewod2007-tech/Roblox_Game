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
local SchemaV4 = require(DataFolder:WaitForChild("SchemaV4"))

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
	SchemaV4 = SchemaV4,
}

-- Backwards-compatible v1 exports
GameConfig.TRACK = TracksData.TRACK
GameConfig.TRACKS = TracksData.LIST
GameConfig.WEATHER_PRESETS = TracksData.WEATHER_OVERRIDES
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
GameConfig.STORY_CHOICES = StoryData.CHOICES
GameConfig.STORY_COLLECTIBLES = StoryData.COLLECTIBLES
GameConfig.SOUND_IDS = AudioData.SOUND_IDS
GameConfig.RETENTION = RetentionData
GameConfig.MONETIZATION = MonetizationData
GameConfig.PVP = PvPData
GameConfig.ADMIN = AdminData
GameConfig.SCHEMA = SchemaV4

GameConfig.PROFILE_SCHEMA_VERSION = SchemaV4.VERSION

GameConfig.ECONOMY = {
	JUMP_START_FINE = 200,
	MAX_BASE_RACE_REWARD = 25000, -- Cap applied BEFORE Gamepass/Boost multipliers
	FARM_RATING_GAP = 80, -- Car rating gap above opponent before farming taper kicks in
	FARM_STEPS = { 1.0, 1.0, 1.0, 0.75, 0.55, 0.40 },
}

function GameConfig.ComputeQuickRaceBaseReward(rating: number): number
	local r = math.max(50, tonumber(rating) or 100)
	local raw = math.max(1200, math.floor((r ^ 1.25) * 3.1 / 50 + 0.5) * 50)
	return math.min(raw, GameConfig.ECONOMY.MAX_BASE_RACE_REWARD)
end

function GameConfig.ComputeFarmScale(priorWinsVsOpp: number, playerRating: number, oppRating: number): number
	if (playerRating - oppRating) < GameConfig.ECONOMY.FARM_RATING_GAP then
		return 1.0
	end
	local steps = GameConfig.ECONOMY.FARM_STEPS
	local idx = math.clamp(math.floor(priorWinsVsOpp) + 1, 1, #steps)
	return steps[idx]
end

GameConfig.DEFAULT_GEAR_RATIOS = SchemaV4.DEFAULT_GEAR_RATIOS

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

function GameConfig.GetStoryChoiceForEvent(eventId: string): any?
	return StoryData.GetChoiceForEvent(eventId)
end

function GameConfig.FindStoryChoiceById(choiceId: string): any?
	return StoryData.FindChoiceById(choiceId)
end

function GameConfig.FindStoryCollectibleById(colId: string): any?
	return StoryData.FindCollectibleById(colId)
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

function GameConfig.ResolveTrackWithWeather(track: any, weatherOverride: string?): any
	return TracksData.ResolveWithWeather(track, weatherOverride)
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

-- Per-car GarageSlot factory (Schema v4)
function GameConfig.CreateDefaultCarSlot(carId: string, defaultSpoiler: string?): any
	return SchemaV4.CreateDefaultCarSlot(carId, defaultSpoiler)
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
	return SchemaV4.CreateDefaultProfile()
end

return GameConfig
