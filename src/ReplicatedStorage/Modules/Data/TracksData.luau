--!strict
-- Data/TracksData.luau
-- Track geometry constants and 6 dynamic biome tracks (lighting, weather, physics, distances).

local TracksData = {}

TracksData.TRACK = {
	START_X = 0,
	LANE_PLAYER_Z = 5.2,
	LANE_AI_Z = -5.2,
	ROAD_Y = 0,
	STUDS_PER_FOOT = 1.0, -- 1 stud = 1 ft (660 = 1/8, 1320 = 1/4, 2640 = 1/2, 5280 = 1 Mile)
	DISTANCES = {
		["1/8 Mile"] = 660,
		["1/4 Mile"] = 1320,
		["1/2 Mile"] = 2640,
		["1 Mile"] = 5280,
	},
	DISTANCE_ORDER = { "1/8 Mile", "1/4 Mile", "1/2 Mile", "1 Mile" },
	DISTANCE_REWARD_SCALE = {
		["1/8 Mile"] = 0.72,
		["1/4 Mile"] = 1.00,
		["1/2 Mile"] = 1.28,
		["1 Mile"] = 1.55,
	},
}

TracksData.LIST = {
	{
		Id = "alpine_highway",
		Name = "Alpine Frost Highway",
		ShortName = "ALPINE HWY",
		Biome = "Alpine",
		Description = "Crisp snowy 4-lane mountain highway framed by voxel pines, snowdrifts, and drifting snow.",
		Weather = "Snow",
		GripMult = 0.94,
		AirDensity = 1.04, -- Cold dense air boosts power slightly (+4% NA/turbo intake density)
		AeroMult = 1.02,
		Distances = { "1/8 Mile", "1/4 Mile" },
		UnlockChapter = 0,
		BadgeColor = { 130, 210, 255 },
		Lighting = {
			ClockTime = 11.6,
			Brightness = 2.65,
			Ambient = { 148, 158, 179 },
			OutdoorAmbient = { 184, 199, 224 },
			ColorShift_Top = { 242, 247, 255 },
			AtmosphereDensity = 0.20,
			AtmosphereOffset = 0.30,
			AtmosphereColor = { 219, 232, 250 },
			AtmosphereDecay = { 194, 214, 240 },
			BloomIntensity = 0.18,
			Contrast = 0.10,
			Saturation = 0.08,
			CCBrightness = 0.02,
		},
		Palette = {
			Asphalt = { 74, 78, 86 },
			LaneWear = { 62, 66, 74 },
			Shoulder = { 88, 93, 102 },
			Line = { 244, 248, 255 },
			Ground = { 226, 236, 248 },
			Rail = { 206, 216, 228 },
			Accent = { 45, 130, 215 },
		},
	},
	{
		Id = "harbor_docks",
		Name = "Midnight Rain Docks",
		ShortName = "RAIN DOCKS",
		Biome = "Harbor",
		Description = "Slick rain-soaked container port under sodium floodlights and towering dock cranes.",
		Weather = "Rain",
		GripMult = 0.85,
		AirDensity = 1.00,
		AeroMult = 1.00,
		Distances = { "1/8 Mile", "1/4 Mile" },
		UnlockChapter = 1,
		BadgeColor = { 85, 165, 235 },
		Lighting = {
			ClockTime = 22.8,
			Brightness = 1.15,
			Ambient = { 42, 52, 72 },
			OutdoorAmbient = { 54, 68, 96 },
			ColorShift_Top = { 135, 165, 215 },
			AtmosphereDensity = 0.34,
			AtmosphereOffset = 0.15,
			AtmosphereColor = { 44, 58, 82 },
			AtmosphereDecay = { 24, 32, 48 },
			BloomIntensity = 0.42,
			Contrast = 0.16,
			Saturation = -0.05,
			CCBrightness = -0.02,
		},
		Palette = {
			Asphalt = { 44, 48, 56 },
			LaneWear = { 34, 38, 46 },
			Shoulder = { 56, 60, 70 },
			Line = { 235, 200, 75 },
			Ground = { 36, 44, 58 },
			Rail = { 135, 145, 160 },
			Accent = { 255, 170, 55 },
		},
	},
	{
		Id = "tokyo_express",
		Name = "Neon Bay Expressway",
		ShortName = "NEON BAY",
		Biome = "Expressway",
		Description = "Elevated Wangan-style midnight highway flanked by neon billboards and a glowing skyline.",
		Weather = "Clear",
		GripMult = 1.00,
		AirDensity = 1.00,
		AeroMult = 1.00,
		Distances = { "1/8 Mile", "1/4 Mile", "1/2 Mile" },
		UnlockChapter = 2,
		BadgeColor = { 235, 85, 205 },
		Lighting = {
			ClockTime = 23.4,
			Brightness = 1.25,
			Ambient = { 48, 38, 76 },
			OutdoorAmbient = { 62, 52, 98 },
			ColorShift_Top = { 170, 115, 245 },
			AtmosphereDensity = 0.28,
			AtmosphereOffset = 0.20,
			AtmosphereColor = { 54, 38, 86 },
			AtmosphereDecay = { 26, 20, 48 },
			BloomIntensity = 0.55,
			Contrast = 0.18,
			Saturation = 0.16,
			CCBrightness = 0.0,
		},
		Palette = {
			Asphalt = { 48, 50, 58 },
			LaneWear = { 38, 40, 48 },
			Shoulder = { 64, 66, 76 },
			Line = { 242, 244, 252 },
			Ground = { 20, 24, 42 },
			Rail = { 145, 154, 172 },
			Accent = { 255, 65, 175 },
		},
	},
	{
		Id = "coastal_bridge",
		Name = "Sunset Pacific Bridge",
		ShortName = "SUNSET BRIDGE",
		Biome = "Bridge",
		Description = "Golden-hour suspension bridge soaring above sparkling ocean waters and red steel towers.",
		Weather = "Clear",
		GripMult = 1.02,
		AirDensity = 0.99,
		AeroMult = 0.99,
		Distances = { "1/4 Mile", "1/2 Mile" },
		UnlockChapter = 3,
		BadgeColor = { 255, 150, 75 },
		Lighting = {
			ClockTime = 17.6,
			Brightness = 2.45,
			Ambient = { 155, 112, 96 },
			OutdoorAmbient = { 205, 148, 115 },
			ColorShift_Top = { 255, 190, 125 },
			AtmosphereDensity = 0.24,
			AtmosphereOffset = 0.25,
			AtmosphereColor = { 248, 172, 120 },
			AtmosphereDecay = { 188, 96, 86 },
			BloomIntensity = 0.32,
			Contrast = 0.14,
			Saturation = 0.14,
			CCBrightness = 0.02,
		},
		Palette = {
			Asphalt = { 68, 70, 76 },
			LaneWear = { 56, 58, 64 },
			Shoulder = { 92, 88, 86 },
			Line = { 255, 224, 110 },
			Ground = { 32, 92, 138 },
			Rail = { 198, 64, 52 },
			Accent = { 255, 145, 65 },
		},
	},
	{
		Id = "pro_dragway",
		Name = "Apex Pro Dragway",
		ShortName = "PRO DRAGWAY",
		Biome = "Dragway",
		Description = "VHT-prepped championship drag strip with concrete walls, packed grandstands, and stadium lights.",
		Weather = "Clear",
		GripMult = 1.15,
		AirDensity = 1.00,
		AeroMult = 1.00,
		Distances = { "1/8 Mile", "1/4 Mile" },
		UnlockChapter = 4,
		BadgeColor = { 90, 235, 130 },
		Lighting = {
			ClockTime = 14.2,
			Brightness = 2.85,
			Ambient = { 142, 146, 156 },
			OutdoorAmbient = { 185, 190, 200 },
			ColorShift_Top = { 255, 250, 238 },
			AtmosphereDensity = 0.14,
			AtmosphereOffset = 0.35,
			AtmosphereColor = { 195, 220, 250 },
			AtmosphereDecay = { 145, 175, 215 },
			BloomIntensity = 0.22,
			Contrast = 0.12,
			Saturation = 0.10,
			CCBrightness = 0.02,
		},
		Palette = {
			Asphalt = { 42, 44, 50 },
			LaneWear = { 26, 28, 34 }, -- Heavy VHT rubber grooves!
			Shoulder = { 150, 154, 162 },
			Line = { 250, 250, 255 },
			Ground = { 76, 122, 68 },
			Rail = { 215, 218, 224 },
			Accent = { 230, 52, 68 },
		},
	},
	{
		Id = "salt_flats",
		Name = "Mirage Salt Flats",
		ShortName = "SALT FLATS",
		Biome = "SaltFlats",
		Description = "Endless blinding-white Bonneville salt pan built for 1/2 Mile & 1 Mile top-speed runs.",
		Weather = "Dust",
		GripMult = 0.90,
		AirDensity = 0.96, -- Thin hot desert air lowers aero drag for crazy trap speeds!
		AeroMult = 0.93,
		Distances = { "1/2 Mile", "1 Mile" },
		UnlockChapter = 5,
		BadgeColor = { 245, 220, 130 },
		Lighting = {
			ClockTime = 13.0,
			Brightness = 3.10,
			Ambient = { 188, 176, 156 },
			OutdoorAmbient = { 232, 218, 192 },
			ColorShift_Top = { 255, 244, 218 },
			AtmosphereDensity = 0.22,
			AtmosphereOffset = 0.22,
			AtmosphereColor = { 246, 232, 204 },
			AtmosphereDecay = { 218, 185, 145 },
			BloomIntensity = 0.28,
			Contrast = 0.12,
			Saturation = 0.06,
			CCBrightness = 0.04,
		},
		Palette = {
			Asphalt = { 226, 222, 212 }, -- Packed white salt track!
			LaneWear = { 205, 198, 184 },
			Shoulder = { 238, 234, 224 },
			Line = { 220, 62, 45 }, -- High-visibility red/orange course guide lines
			Ground = { 242, 238, 228 },
			Rail = { 225, 115, 45 },
			Accent = { 235, 90, 45 },
		},
	},
}

TracksData.WEATHER_OVERRIDES = { "Default", "Clear", "Rain", "Night" }

-- Resolves an effective track table with an optional WeatherOverride ("Default" | "Clear" | "Rain" | "Night").
-- Rain applies -15% grip (GripMult * 0.85) WITHOUT double-penalizing tracks whose native weather is already Rain.
function TracksData.ResolveWithWeather(track: any, weatherOverride: string?): any
	local ov = if type(weatherOverride) == "string" then weatherOverride else "Default"
	if ov == "Default" or (ov ~= "Clear" and ov ~= "Rain" and ov ~= "Night") then
		return track
	end
	local copy: { [string]: any } = {}
	for k, v in pairs(track) do
		copy[k] = v
	end
	copy.WeatherOverride = ov
	local nativeWeather = tostring(track.Weather or "Clear")
	local baseGrip = tonumber(track.GripMult) or 1.0
	if ov == "Clear" then
		copy.Weather = "Clear"
		copy.IsNightOverride = false
		if nativeWeather == "Rain" then
			copy.GripMult = math.min(1.0, math.floor((baseGrip / 0.85) * 100 + 0.5) / 100)
		end
	elseif ov == "Rain" then
		copy.Weather = "Rain"
		copy.IsNightOverride = false
		if nativeWeather ~= "Rain" then
			copy.GripMult = math.floor((baseGrip * 0.85) * 1000 + 0.5) / 1000
		end
	elseif ov == "Night" then
		copy.Weather = if nativeWeather == "Rain" or nativeWeather == "Snow" then nativeWeather else "Clear"
		copy.IsNightOverride = true
	end
	return copy
end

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

function TracksData.SupportsDistance(trackId: string, distanceName: string): boolean
	local trk = TracksData.GetById(trackId)
	for _, d in ipairs(trk.Distances) do
		if d == distanceName then
			return true
		end
	end
	return false
end

function TracksData.GetDefaultDistance(trackId: string): string
	local trk = TracksData.GetById(trackId)
	for _, d in ipairs(trk.Distances) do
		if d == "1/4 Mile" then
			return d
		end
	end
	return trk.Distances[1] or "1/4 Mile"
end

return TracksData
