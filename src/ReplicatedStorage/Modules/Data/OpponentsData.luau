--!strict
-- Data/OpponentsData.luau
-- AI opponent roster for Pixel Drag Racer.

local OpponentsData = {}

OpponentsData.LIST = {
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

function OpponentsData.FindById(oppId: string): any?
	for _, opp in ipairs(OpponentsData.LIST) do
		if opp.Id == oppId then
			return opp
		end
	end
	return nil
end

function OpponentsData.GetById(oppId: string): any
	return OpponentsData.FindById(oppId) or OpponentsData.LIST[1]
end

return OpponentsData
