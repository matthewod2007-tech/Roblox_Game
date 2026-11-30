--!strict
-- Data/TracksData.luau
-- Track geometry constants and biome definitions for Pixel Drag Racer.

local TracksData = {}

TracksData.TRACK = {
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

TracksData.LIST = {
	{
		Id = "alpine_highway",
		Name = "Alpine Frost Highway",
		Description = "Crisp snowy 4-lane mountain highway framed by voxel pines and alpine peaks.",
		Weather = "Snow",
		GripMult = 1.0,
		AirDensity = 1.0,
		AeroMult = 1.0,
		Distances = { "1/8 Mile", "1/4 Mile" },
		UnlockChapter = 0,
	},
}

function TracksData.FindById(trackId: string): any?
	for _, trk in ipairs(TracksData.LIST) do
		if trk.Id == trackId then
			return trk
		end
	end
	return nil
end

function TracksData.GetById(trackId: string): any
	return TracksData.FindById(trackId) or TracksData.LIST[1]
end

return TracksData
