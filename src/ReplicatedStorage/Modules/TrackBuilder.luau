--!strict
-- TrackBuilder.luau
-- Client-side procedural biome track builder supporting all 6 tracks (up to 5,280 studs / 1 Mile),
-- dynamic Lighting/Atmosphere presets, weather particles, burnout box pad, finish gantries, and Garage bay.

local Lighting = game:GetService("Lighting")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))

local TrackBuilder = {}

local activeFolder: Folder? = nil
local currentTrackId: string = ""
local weatherPart: Part? = nil
local weatherEmitter: ParticleEmitter? = nil

local function rgb(arr: { number }?, fallback: Color3): Color3
	if arr and #arr >= 3 then
		return Color3.fromRGB(arr[1], arr[2], arr[3])
	end
	return fallback
end

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	canCollide: boolean?,
	transparency: number?,
	reflectance: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = if canCollide ~= nil then canCollide else false
	p.CastShadow = false
	p.Transparency = transparency or 0
	p.Reflectance = reflectance or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Safely tiles long horizontal spans in <= 1800-stud chunks (respects Roblox 2048-stud Part size limit)
local function makeTiledSpan(
	parent: Instance,
	baseName: string,
	startX: number,
	endX: number,
	height: number,
	depth: number,
	y: number,
	z: number,
	color: Color3,
	material: Enum.Material?,
	canCollide: boolean?,
	reflectance: number?
)
	local CHUNK = 1600
	local cursor = startX
	local idx = 1
	while cursor < endX do
		local segEnd = math.min(endX, cursor + CHUNK)
		local segLen = segEnd - cursor
		local centerX = cursor + segLen * 0.5
		makePart(
			parent,
			baseName .. "_" .. tostring(idx),
			Vector3.new(segLen, height, depth),
			CFrame.new(centerX, y, z),
			color,
			material,
			canCollide,
			0,
			reflectance
		)
		cursor = segEnd
		idx += 1
	end
end

local function addSign(parent: BasePart, text: string, textColor: Color3, bgColor: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(320, 120)
	gui.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = bgColor
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = textColor
	lbl.Font = Enum.Font.Code
	lbl.TextScaled = true
	lbl.Parent = bg
end

---------------------------------------------------------------------
-- LIGHTING & WEATHER
---------------------------------------------------------------------
local function applyLighting(track: any)
	local L = track.Lighting
	if not L then
		return
	end
	Lighting.ClockTime = L.ClockTime or 12
	Lighting.Brightness = L.Brightness or 2.2
	Lighting.GlobalShadows = true
	Lighting.Ambient = rgb(L.Ambient, Color3.fromRGB(140, 145, 160))
	Lighting.OutdoorAmbient = rgb(L.OutdoorAmbient, Color3.fromRGB(170, 180, 198))
	Lighting.ColorShift_Top = rgb(L.ColorShift_Top, Color3.fromRGB(255, 255, 255))

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	atmo.Density = L.AtmosphereDensity or 0.2
	atmo.Offset = L.AtmosphereOffset or 0.25
	atmo.Color = rgb(L.AtmosphereColor, Color3.fromRGB(210, 225, 245))
	atmo.Decay = rgb(L.AtmosphereDecay, Color3.fromRGB(180, 200, 230))

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "TrackBloom"
		bloom.Parent = Lighting
	end
	bloom.Enabled = true
	bloom.Intensity = L.BloomIntensity or 0.22
	bloom.Size = 18
	bloom.Threshold = 1.25

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "TrackColorGrade"
		cc.Parent = Lighting
	end
	cc.Enabled = true
	cc.Brightness = L.CCBrightness or 0.0
	cc.Contrast = L.Contrast or 0.1
	cc.Saturation = L.Saturation or 0.08
end

local function buildWeatherVolume(parent: Instance, weatherType: string)
	local p = Instance.new("Part")
	p.Name = "TrackWeatherVolume"
	p.Size = Vector3.new(120, 2, 58)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.CFrame = CFrame.new(12, 24, 0)
	p.Parent = parent
	weatherPart = p

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "WeatherParticles"
	emitter.Enabled = false
	emitter.EmissionDirection = Enum.NormalId.Bottom

	if weatherType == "Snow" then
		emitter.Color = ColorSequence.new(Color3.fromRGB(246, 250, 255))
		emitter.LightEmission = 0.25
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.24),
			NumberSequenceKeypoint.new(1, 0.16),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.85, 0.22),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Lifetime = NumberRange.new(2.0, 3.2)
		emitter.Speed = NumberRange.new(4, 7)
		emitter.Acceleration = Vector3.new(-16, -8, 0)
		emitter.Rate = 68
	elseif weatherType == "Rain" then
		emitter.Color = ColorSequence.new(Color3.fromRGB(165, 205, 255))
		emitter.LightEmission = 0.35
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(1, 0.10),
		})
		emitter.Squash = NumberSequence.new(-2.4) -- Stretched vertical rain streaks!
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(1, 0.85),
		})
		emitter.Lifetime = NumberRange.new(0.55, 0.9)
		emitter.Speed = NumberRange.new(38, 52)
		emitter.Acceleration = Vector3.new(-14, -45, 0)
		emitter.Rate = 175
	elseif weatherType == "Dust" then
		emitter.Color = ColorSequence.new(Color3.fromRGB(245, 232, 205))
		emitter.LightEmission = 0.05
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 1.25),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.72),
			NumberSequenceKeypoint.new(0.5, 0.82),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Lifetime = NumberRange.new(1.8, 3.0)
		emitter.Speed = NumberRange.new(6, 12)
		emitter.Acceleration = Vector3.new(-22, 1.5, 0)
		emitter.Rate = 36
	else
		emitter.Rate = 0
	end

	emitter.Parent = p
	weatherEmitter = emitter
end

---------------------------------------------------------------------
-- BIOME SCENERY GENERATORS
---------------------------------------------------------------------
local function buildAlpineBiome(folder: Folder, startX: number, endX: number, pal: any)
	-- Layered North & South snowbanks + steel guardrails
	makeTiledSpan(folder, "SnowShoulderN", startX, endX, 0.45, 4.2, 0.22, -23.1, Color3.fromRGB(234, 241, 250), Enum.Material.SmoothPlastic, true)
	makeTiledSpan(folder, "SnowCurbN", startX, endX, 1.0, 1.8, 0.5, -25.5, Color3.fromRGB(200, 213, 232), Enum.Material.SmoothPlastic, true)
	makeTiledSpan(folder, "BackRailBase", startX, endX, 1.5, 1.4, 0.75, -26.8, Color3.fromRGB(168, 180, 196), Enum.Material.Concrete, true)
	makeTiledSpan(folder, "BackRailBeam", startX, endX, 0.95, 0.45, 1.95, -25.9, rgb(pal.Rail, Color3.fromRGB(206, 216, 228)), Enum.Material.Metal, false)
	makeTiledSpan(folder, "BackRailCap", startX, endX, 0.65, 1.9, 2.65, -26.9, Color3.fromRGB(246, 250, 255), Enum.Material.SmoothPlastic, false)
	makeTiledSpan(folder, "SnowBankNMid", startX, endX, 3.2, 11.0, 1.6, -33.0, Color3.fromRGB(238, 244, 252), Enum.Material.SmoothPlastic, false)
	makeTiledSpan(folder, "SnowBankNShadow", startX, endX, 4.2, 3.0, 2.1, -39.5, Color3.fromRGB(196, 211, 232), Enum.Material.SmoothPlastic, false)
	makeTiledSpan(folder, "GroundNorthSnow", startX, endX, 4.0, 220, 0.5, -148, rgb(pal.Ground, Color3.fromRGB(226, 236, 248)), Enum.Material.SmoothPlastic, false)

	makeTiledSpan(folder, "SnowShoulderS", startX, endX, 0.36, 4.4, 0.18, 23.2, Color3.fromRGB(236, 243, 252), Enum.Material.SmoothPlastic, false)
	makeTiledSpan(folder, "FrontRailBeam", startX, endX, 0.72, 0.4, 1.02, 24.9, Color3.fromRGB(196, 206, 220), Enum.Material.Metal, false)
	makeTiledSpan(folder, "SnowBankSFront", startX, endX, 1.45, 7.6, 0.72, 28.8, Color3.fromRGB(246, 250, 255), Enum.Material.SmoothPlastic, false)
	makeTiledSpan(folder, "GroundSouthSnow", startX, endX, 2.0, 90, -0.1, 78, rgb(pal.Ground, Color3.fromRGB(226, 236, 248)), Enum.Material.SmoothPlastic, false)

	local rng = Random.new(42069)
	for x = -72, endX - 60, 28 do
		makePart(folder, "NPost_" .. x, Vector3.new(0.45, 2.3, 0.45), CFrame.new(x, 1.25, -26.3), Color3.fromRGB(145, 156, 172), Enum.Material.Metal)
		if x % 56 == 0 then
			makePart(folder, "NRefl_" .. x, Vector3.new(0.55, 0.35, 0.2), CFrame.new(x, 2.05, -25.6), Color3.fromRGB(255, 232, 140), Enum.Material.Neon)
		end
	end

	for x = -60, endX - 80, 96 do
		makePart(folder, "Pole_" .. x, Vector3.new(0.65, 21, 0.65), CFrame.new(x, 11, -30.5), Color3.fromRGB(172, 182, 196), Enum.Material.Metal)
		makePart(folder, "PoleArm_" .. x, Vector3.new(0.5, 0.5, 6.2), CFrame.new(x, 21.2, -27.6), Color3.fromRGB(172, 182, 196), Enum.Material.Metal)
		makePart(folder, "Lamp_" .. x, Vector3.new(2.8, 0.55, 1.2), CFrame.new(x, 20.8, -24.8), Color3.fromRGB(245, 250, 255), Enum.Material.Neon)
	end

	-- Voxel snow-capped pines
	for x = -80, endX - 40, 38 do
		if rng:NextNumber() > 0.25 then
			local tx = x + rng:NextInteger(-8, 8)
			local tz = -rng:NextInteger(36, 56)
			local scale = rng:NextNumber(0.85, 1.45)
			local baseY = 2.6
			makePart(folder, "PineTrunk_" .. x, Vector3.new(1.1 * scale, 4.0 * scale, 1.1 * scale), CFrame.new(tx, baseY + 2.0 * scale, tz), Color3.fromRGB(84, 66, 56))
			local tiers = {
				{ W = 6.2, H = 3.2, Y = 4.6 },
				{ W = 4.6, H = 3.0, Y = 7.4 },
				{ W = 2.8, H = 2.6, Y = 9.9 },
			}
			for ti, tier in ipairs(tiers) do
				local tw = tier.W * scale
				local th = tier.H * scale
				local ty = baseY + tier.Y * scale
				makePart(folder, ("PineLeaf_%d_%d"):format(x, ti), Vector3.new(tw, th, tw * 0.85), CFrame.new(tx, ty, tz), Color3.fromRGB(48, 78, 74))
				makePart(folder, ("PineSnow_%d_%d"):format(x, ti), Vector3.new(tw * 0.96, 0.75 * scale, tw * 0.88), CFrame.new(tx, ty + th * 0.5 + 0.15 * scale, tz), Color3.fromRGB(242, 247, 255))
			end
		end
	end

	-- Distant snow-capped alpine peaks
	for x = -220, endX + 120, 96 do
		local h = rng:NextInteger(38, 96)
		local w = rng:NextInteger(68, 112)
		local z = -rng:NextInteger(115, 165)
		local shade = rng:NextInteger(168, 192)
		makePart(folder, "Peak_" .. x, Vector3.new(w, h, 26), CFrame.new(x, h * 0.5 - 2, z), Color3.fromRGB(shade, shade + 12, shade + 28))
		local capH = math.floor(h * 0.34)
		makePart(folder, "PeakCap_" .. x, Vector3.new(w * 0.78, capH, 27), CFrame.new(x, h - capH * 0.5 - 1.5, z + 0.5), Color3.fromRGB(238, 245, 255))
	end
end

local function buildHarborBiome(folder: Folder, startX: number, endX: number)
	-- Concrete port deck & dark harbor water
	makeTiledSpan(folder, "DockDeckN", startX, endX, 1.0, 54, -0.4, -48, Color3.fromRGB(62, 66, 74), Enum.Material.Concrete, false, 0.18)
	makeTiledSpan(folder, "HarborWaterN", startX, endX, 1.0, 220, -2.2, -185, Color3.fromRGB(16, 26, 44), Enum.Material.Glass, false, 0.45)
	makeTiledSpan(folder, "DockDeckS", startX, endX, 1.0, 70, -0.4, 56, Color3.fromRGB(54, 58, 66), Enum.Material.Concrete, false, 0.16)

	-- Yellow/black hazard curbs & concrete jersey barriers
	makeTiledSpan(folder, "HazardCurbN", startX, endX, 1.6, 1.8, 0.8, -22.8, Color3.fromRGB(98, 102, 112), Enum.Material.Concrete, true)
	makeTiledSpan(folder, "HazardTopN", startX, endX, 0.32, 1.85, 1.72, -22.8, Color3.fromRGB(240, 185, 38), Enum.Material.SmoothPlastic, false)
	makeTiledSpan(folder, "HazardCurbS", startX, endX, 1.1, 1.5, 0.55, 22.8, Color3.fromRGB(86, 90, 100), Enum.Material.Concrete, false)

	local containerPalette = {
		Color3.fromRGB(185, 52, 46),
		Color3.fromRGB(40, 95, 165),
		Color3.fromRGB(210, 112, 34),
		Color3.fromRGB(42, 132, 108),
		Color3.fromRGB(132, 138, 150),
	}
	local rng = Random.new(88101)

	-- Stacked shipping containers along the north dock
	for x = -40, endX - 60, 44 do
		if rng:NextNumber() > 0.18 then
			local col1 = containerPalette[rng:NextInteger(1, #containerPalette)]
			makePart(folder, "Cont1_" .. x, Vector3.new(26, 8.5, 10), CFrame.new(x, 4.3, -36), col1, Enum.Material.CorrugatedMetal)
			if rng:NextNumber() > 0.35 then
				local col2 = containerPalette[rng:NextInteger(1, #containerPalette)]
				makePart(folder, "Cont2_" .. x, Vector3.new(26, 8.5, 10), CFrame.new(x + rng:NextInteger(-2, 2), 12.8, -36), col2, Enum.Material.CorrugatedMetal)
			end
		end
	end

	-- Sodium floodlight towers + towering port cranes
	for x = -20, endX - 60, 110 do
		makePart(folder, "FloodPole_" .. x, Vector3.new(1.1, 28, 1.1), CFrame.new(x, 14, -27.5), Color3.fromRGB(115, 122, 134), Enum.Material.Metal)
		makePart(folder, "FloodLamp_" .. x, Vector3.new(5.5, 1.4, 2.2), CFrame.new(x, 28.2, -26.2), Color3.fromRGB(255, 198, 96), Enum.Material.Neon)
	end

	for x = 80, endX, 260 do
		local craneCol = Color3.fromRGB(210, 72, 42)
		makePart(folder, "CraneLegL_" .. x, Vector3.new(3.5, 62, 3.5), CFrame.new(x - 16, 31, -68), craneCol, Enum.Material.Metal)
		makePart(folder, "CraneLegR_" .. x, Vector3.new(3.5, 62, 3.5), CFrame.new(x + 16, 31, -68), craneCol, Enum.Material.Metal)
		makePart(folder, "CraneBoom_" .. x, Vector3.new(78, 3.8, 5.2), CFrame.new(x + 6, 56, -64), craneCol, Enum.Material.Metal)
		makePart(folder, "CraneBeacon_" .. x, Vector3.new(2.2, 2.2, 2.2), CFrame.new(x - 16, 63, -68), Color3.fromRGB(255, 55, 55), Enum.Material.Neon)
	end
end

local function buildExpresswayBiome(folder: Folder, startX: number, endX: number)
	-- Elevated Wangan concrete highway deck, neon edge rails, and deep night bay below
	makeTiledSpan(folder, "BayWater", startX, endX, 1.0, 320, -18, -140, Color3.fromRGB(12, 18, 38), Enum.Material.Glass, false, 0.35)
	makeTiledSpan(folder, "ExpWallN", startX, endX, 2.8, 1.8, 1.4, -22.6, Color3.fromRGB(76, 82, 98), Enum.Material.Concrete, true)
	makeTiledSpan(folder, "ExpNeonN", startX, endX, 0.35, 0.25, 2.35, -21.6, Color3.fromRGB(65, 220, 255), Enum.Material.Neon, false)
	makeTiledSpan(folder, "ExpWallS", startX, endX, 1.6, 1.6, 0.8, 22.6, Color3.fromRGB(66, 72, 86), Enum.Material.Concrete, false)
	makeTiledSpan(folder, "ExpNeonS", startX, endX, 0.3, 0.25, 1.45, 21.7, Color3.fromRGB(255, 65, 185), Enum.Material.Neon, false)

	local neonColors = {
		Color3.fromRGB(255, 65, 185),
		Color3.fromRGB(60, 225, 255),
		Color3.fromRGB(255, 195, 55),
		Color3.fromRGB(115, 255, 145),
	}
	local rng = Random.new(90909)

	-- Highway arches & glowing neon billboards
	for x = 0, endX - 60, 140 do
		local nCol = neonColors[(math.floor(x / 140) % #neonColors) + 1]
		makePart(folder, "ExpPole_" .. x, Vector3.new(0.8, 22, 0.8), CFrame.new(x, 11, -24.5), Color3.fromRGB(125, 134, 152), Enum.Material.Metal)
		makePart(folder, "ExpLamp_" .. x, Vector3.new(3.2, 0.5, 1.6), CFrame.new(x, 22, -21.2), Color3.fromRGB(215, 235, 255), Enum.Material.Neon)
		-- Glowing roadside billboard
		makePart(folder, "BillFrame_" .. x, Vector3.new(26, 11, 1.2), CFrame.new(x + 48, 12.5, -30), Color3.fromRGB(24, 26, 40), Enum.Material.Metal)
		makePart(folder, "BillGlow_" .. x, Vector3.new(24, 9, 0.6), CFrame.new(x + 48, 12.5, -29.2), nCol, Enum.Material.Neon)
	end

	-- Towering midnight Tokyo skyline silhouettes with lit neon window strips
	local bldgStep = if endX > 2200 then 72 else 54
	for x = -180, endX + 120, bldgStep do
		local h = rng:NextInteger(48, 135)
		local w = rng:NextInteger(30, 52)
		local z = -rng:NextInteger(78, 140)
		local shade = rng:NextInteger(20, 34)
		makePart(folder, "Tower_" .. x, Vector3.new(w, h, 24), CFrame.new(x, h * 0.5 - 16, z), Color3.fromRGB(shade, shade + 4, shade + 18))
		local winCol = neonColors[rng:NextInteger(1, #neonColors)]
		makePart(folder, "TowerCrown_" .. x, Vector3.new(w * 0.88, 1.8, 24.6), CFrame.new(x, h - 17, z), winCol, Enum.Material.Neon)
		makePart(folder, "TowerStrip_" .. x, Vector3.new(w * 0.72, 1.4, 24.4), CFrame.new(x, h * 0.58 - 16, z), Color3.fromRGB(255, 230, 165), Enum.Material.Neon)
	end
end

local function buildBridgeBiome(folder: Folder, startX: number, endX: number)
	-- Pacific Ocean surface far below & warm golden-hour suspension bridge deck
	makeTiledSpan(folder, "OceanN", startX, endX, 1.0, 360, -16, -155, Color3.fromRGB(28, 78, 118), Enum.Material.Glass, false, 0.42)
	makeTiledSpan(folder, "OceanS", startX, endX, 1.0, 180, -16, 110, Color3.fromRGB(24, 68, 108), Enum.Material.Glass, false, 0.42)
	makeTiledSpan(folder, "BridgeDeckSideN", startX, endX, 2.4, 2.2, -0.4, -22.8, Color3.fromRGB(142, 62, 52), Enum.Material.Metal, true)
	makeTiledSpan(folder, "BridgeRailN", startX, endX, 2.2, 0.6, 2.0, -22.4, Color3.fromRGB(198, 64, 52), Enum.Material.Metal, false)
	makeTiledSpan(folder, "BridgeDeckSideS", startX, endX, 2.0, 2.0, -0.4, 22.8, Color3.fromRGB(142, 62, 52), Enum.Material.Metal, false)
	makeTiledSpan(folder, "BridgeRailS", startX, endX, 1.4, 0.5, 1.2, 22.4, Color3.fromRGB(198, 64, 52), Enum.Material.Metal, false)

	local towerCol = Color3.fromRGB(198, 62, 48)
	local cableCol = Color3.fromRGB(225, 120, 88)

	-- Iconic suspension towers & sweeping cables every 420 studs
	for x = 140, endX, 420 do
		makePart(folder, "BridgeTowerN_" .. x, Vector3.new(7.5, 92, 6.5), CFrame.new(x, 34, -26.5), towerCol, Enum.Material.Metal)
		makePart(folder, "BridgeTowerCross1_" .. x, Vector3.new(6.5, 4.5, 56), CFrame.new(x, 32, 0), towerCol, Enum.Material.Metal)
		makePart(folder, "BridgeTowerCross2_" .. x, Vector3.new(6.5, 4.5, 56), CFrame.new(x, 66, 0), towerCol, Enum.Material.Metal)
		makePart(folder, "BridgeBeacon_" .. x, Vector3.new(2.2, 2.2, 2.2), CFrame.new(x, 81, -26.5), Color3.fromRGB(255, 220, 120), Enum.Material.Neon)

		-- Sweeping diagonal suspension cables to left & right of tower
		for _, dir in ipairs({ -1, 1 }) do
			for step = 1, 5 do
				local cx = x + dir * (step * 34)
				local topY = 76 - step * 11
				makePart(folder, ("Suspender_%d_%d_%d"):format(x, dir, step), Vector3.new(0.45, topY, 0.45), CFrame.new(cx, topY * 0.5, -24.2), cableCol, Enum.Material.Metal)
			end
		end
	end

	-- Warm sunset bridge lamps
	for x = -60, endX - 60, 105 do
		makePart(folder, "BridgeLampPost_" .. x, Vector3.new(0.6, 18, 0.6), CFrame.new(x, 9, -23.5), towerCol, Enum.Material.Metal)
		makePart(folder, "BridgeLampBulb_" .. x, Vector3.new(2.4, 0.65, 1.2), CFrame.new(x, 18.2, -22.2), Color3.fromRGB(255, 215, 145), Enum.Material.Neon)
	end

	-- Distant coastal sunset hills
	local rng = Random.new(77412)
	for x = -200, endX + 200, 160 do
		local h = rng:NextInteger(32, 72)
		local w = rng:NextInteger(110, 180)
		makePart(folder, "CoastHill_" .. x, Vector3.new(w, h, 35), CFrame.new(x, h * 0.5 - 18, -175), Color3.fromRGB(112, 74, 88))
	end
end

local function buildDragwayBiome(folder: Folder, startX: number, endX: number)
	-- Lush outfield turf + concrete NHRA safety walls + red/white race curbing
	makeTiledSpan(folder, "TurfNorth", startX, endX, 1.0, 220, -0.5, -135, Color3.fromRGB(72, 118, 64), Enum.Material.Grass, false)
	makeTiledSpan(folder, "TurfSouth", startX, endX, 1.0, 95, -0.5, 72, Color3.fromRGB(72, 118, 64), Enum.Material.Grass, false)
	makeTiledSpan(folder, "WallNorth", startX, endX, 2.8, 1.8, 1.4, -22.6, Color3.fromRGB(218, 222, 228), Enum.Material.Concrete, true)
	makeTiledSpan(folder, "WallStripeN", startX, endX, 0.55, 0.15, 2.2, -21.65, Color3.fromRGB(225, 48, 62), Enum.Material.SmoothPlastic, false)
	makeTiledSpan(folder, "WallSouth", startX, endX, 1.5, 1.5, 0.75, 22.6, Color3.fromRGB(210, 214, 222), Enum.Material.Concrete, false)

	-- Dark sticky VHT rubber launch pad (X = 0..330)
	makePart(folder, "VHTLaunchPad", Vector3.new(330, 0.05, 28), CFrame.new(165, 0.03, 0), Color3.fromRGB(20, 22, 26), Enum.Material.SmoothPlastic, false, 0, 0.15)

	-- Timing Tower & Giant Jumbotron near Start Line
	makePart(folder, "TimingTower", Vector3.new(24, 34, 14), CFrame.new(-10, 17, -42), Color3.fromRGB(42, 48, 62), Enum.Material.Concrete)
	makePart(folder, "TimingGlass", Vector3.new(20, 8, 14.5), CFrame.new(-10, 24, -42), Color3.fromRGB(68, 112, 155), Enum.Material.Glass, false, 0.15)
	local jumbo = makePart(folder, "Jumbotron", Vector3.new(34, 14, 1.4), CFrame.new(58, 22, -40) * CFrame.Angles(0, math.rad(180), 0), Color3.fromRGB(16, 20, 30))
	addSign(jumbo, "APEX PRO DRAGWAY\nVHT PREPPED STRIP", Color3.fromRGB(255, 220, 65), Color3.fromRGB(16, 20, 30))

	-- Multi-tier spectator grandstands with pixel crowd blocks!
	local crowdColors = {
		Color3.fromRGB(235, 65, 75),
		Color3.fromRGB(65, 145, 240),
		Color3.fromRGB(250, 210, 55),
		Color3.fromRGB(240, 244, 250),
		Color3.fromRGB(70, 205, 120),
	}
	local rng = Random.new(31337)
	for x = 120, endX - 180, 160 do
		makePart(folder, "StandBase_" .. x, Vector3.new(112, 14, 18), CFrame.new(x, 7, -46), Color3.fromRGB(145, 152, 165), Enum.Material.Metal)
		for tier = 1, 4 do
			makePart(folder, ("StandBench_%d_%d"):format(x, tier), Vector3.new(110, 1.2, 2.6), CFrame.new(x, 3.2 + tier * 2.8, -37 - tier * 3.4), Color3.fromRGB(185, 192, 204), Enum.Material.Metal)
			for cx = -44, 44, 14 do
				local col = crowdColors[rng:NextInteger(1, #crowdColors)]
				makePart(folder, ("Crowd_%d_%d_%d"):format(x, tier, cx), Vector3.new(8.5, 1.8, 1.6), CFrame.new(x + cx, 4.8 + tier * 2.8, -37 - tier * 3.4), col)
			end
		end
	end

	-- Stadium floodlight towers
	for x = 40, endX - 60, 180 do
		makePart(folder, "StadPole_" .. x, Vector3.new(1.4, 38, 1.4), CFrame.new(x, 19, -32), Color3.fromRGB(165, 172, 185), Enum.Material.Metal)
		makePart(folder, "StadHead_" .. x, Vector3.new(9, 4.2, 1.6), CFrame.new(x, 38, -31), Color3.fromRGB(255, 252, 238), Enum.Material.Neon)
	end
end

local function buildSaltFlatsBiome(folder: Folder, startX: number, endX: number)
	-- Expansive white Bonneville salt desert floor to the horizon
	makeTiledSpan(folder, "SaltPanNorth", startX, endX, 1.0, 260, -0.45, -150, Color3.fromRGB(242, 238, 228), Enum.Material.Sand, false)
	makeTiledSpan(folder, "SaltPanSouth", startX, endX, 1.0, 140, -0.45, 92, Color3.fromRGB(242, 238, 228), Enum.Material.Sand, false)

	-- High-visibility Bonneville course cones & speed-trap marker poles every 160 studs
	for x = -40, endX - 80, 160 do
		makePart(folder, "SaltPostN_" .. x, Vector3.new(0.8, 4.5, 0.8), CFrame.new(x, 2.25, -23.5), Color3.fromRGB(235, 90, 35), Enum.Material.SmoothPlastic)
		makePart(folder, "SaltFlagN_" .. x, Vector3.new(2.2, 1.4, 0.2), CFrame.new(x + 1.1, 3.8, -23.5), Color3.fromRGB(255, 215, 55), Enum.Material.SmoothPlastic)
		makePart(folder, "SaltConeS_" .. x, Vector3.new(1.0, 2.2, 1.0), CFrame.new(x, 1.1, 23.5), Color3.fromRGB(235, 90, 35), Enum.Material.SmoothPlastic)
	end

	-- Distant sun-bleached desert mountain mesas (spaced cleanly across the 1-Mile horizon)
	local rng = Random.new(55123)
	for x = -240, endX + 240, 260 do
		local h = rng:NextInteger(26, 62)
		local w = rng:NextInteger(140, 240)
		local z = -rng:NextInteger(155, 215)
		makePart(folder, "Mesa_" .. x, Vector3.new(w, h, 36), CFrame.new(x, h * 0.5 - 2, z), Color3.fromRGB(202, 174, 142))
		makePart(folder, "MesaCap_" .. x, Vector3.new(w * 0.72, h * 0.25, 37), CFrame.new(x, h - h * 0.12 - 2, z), Color3.fromRGB(224, 198, 168))
	end
end

---------------------------------------------------------------------
-- SHARED GARAGE BAY (X = -120)
---------------------------------------------------------------------
local function buildGarageBay(folder: Folder)
	local gx = -120
	local gz = GameConfig.TRACK.LANE_PLAYER_Z
	makePart(folder, "GarageFloor", Vector3.new(48, 1, 36), CFrame.new(gx, -0.45, 0), Color3.fromRGB(155, 162, 174), Enum.Material.Concrete, true)
	makePart(folder, "GarageDynoRoller1", Vector3.new(3.2, 0.32, 9.6), CFrame.new(gx - 4.8, 0.06, gz), Color3.fromRGB(205, 52, 52), Enum.Material.DiamondPlate)
	makePart(folder, "GarageDynoRoller2", Vector3.new(3.2, 0.32, 9.6), CFrame.new(gx + 4.8, 0.06, gz), Color3.fromRGB(205, 52, 52), Enum.Material.DiamondPlate)
	makePart(folder, "GarageBackWall", Vector3.new(48, 22, 2), CFrame.new(gx, 10.5, -13), Color3.fromRGB(220, 226, 236))
	makePart(folder, "GarageLowerWall", Vector3.new(48.2, 6.5, 2.1), CFrame.new(gx, 3.25, -12.95), Color3.fromRGB(72, 78, 92))
	makePart(folder, "GarageStripeRed", Vector3.new(48.3, 1.1, 2.2), CFrame.new(gx, 6.8, -12.9), Color3.fromRGB(225, 52, 62))
	makePart(folder, "GarageStripeBlue", Vector3.new(48.3, 0.65, 2.2), CFrame.new(gx, 7.7, -12.9), Color3.fromRGB(45, 125, 230))
	makePart(folder, "GarageLightBar", Vector3.new(36, 0.65, 0.9), CFrame.new(gx, 17.8, -11.6), Color3.fromRGB(245, 250, 255), Enum.Material.Neon)

	local garageSign = makePart(
		folder,
		"GarageSignBoard",
		Vector3.new(21, 4.2, 0.6),
		CFrame.new(gx, 13.6, -11.7) * CFrame.Angles(0, math.rad(180), 0),
		Color3.fromRGB(24, 30, 42)
	)
	addSign(garageSign, "PIXEL TUNING GARAGE", Color3.fromRGB(255, 220, 75), Color3.fromRGB(24, 30, 42))

	makePart(folder, "ToolChest1", Vector3.new(6.5, 4.8, 2.8), CFrame.new(gx - 15.5, 2.4, -10.0), Color3.fromRGB(215, 48, 48), Enum.Material.Metal)
	makePart(folder, "ToolChest2", Vector3.new(5.5, 3.6, 2.8), CFrame.new(gx + 15.5, 1.8, -10.0), Color3.fromRGB(45, 122, 220), Enum.Material.Metal)
end

---------------------------------------------------------------------
-- PUBLIC API
---------------------------------------------------------------------
function TrackBuilder.LoadTrack(trackId: string): any
	local track = GameConfig.GetTrackById(trackId)

	-- Hide/remove static Studio preview folder locally on the client so TrackBuilder owns the world
	local staticBase = workspace:FindFirstChild("DragStripBase")
	if staticBase then
		staticBase:Destroy()
	end
	local legacyScenery = workspace:FindFirstChild("DragStripScenery")
	if legacyScenery then
		legacyScenery:Destroy()
	end

	if activeFolder then
		activeFolder:Destroy()
		activeFolder = nil
	end
	weatherPart = nil
	weatherEmitter = nil

	local folder = Instance.new("Folder")
	folder.Name = "ActiveTrack_" .. track.Id
	folder.Parent = workspace
	activeFolder = folder
	currentTrackId = track.Id

	-- Compute required track length from supported distances (up to 5280 studs for 1 Mile!)
	local maxDist = 1320
	for _, distName in ipairs(track.Distances) do
		local d = GameConfig.TRACK.DISTANCES[distName] or 1320
		if d > maxDist then
			maxDist = d
		end
	end
	local startX = -220
	local endX = maxDist + 520

	local pal = track.Palette
	local asphaltCol = rgb(pal.Asphalt, Color3.fromRGB(74, 78, 86))
	local wearCol = rgb(pal.LaneWear, Color3.fromRGB(62, 66, 74))
	local shoulderCol = rgb(pal.Shoulder, Color3.fromRGB(88, 93, 102))
	local lineCol = rgb(pal.Line, Color3.fromRGB(244, 248, 255))
	local accentCol = rgb(pal.Accent, Color3.fromRGB(45, 130, 215))

	local roadMat = if track.Biome == "SaltFlats" then Enum.Material.Sand else Enum.Material.Concrete
	local roadRefl = if track.Biome == "Harbor" then 0.24 else 0

	-- 4-lane roadbed (tiled safely for 1/2 Mile & 1 Mile distances!)
	makeTiledSpan(folder, "AsphaltTrack", startX, endX, 1, 42, -0.5, 0, asphaltCol, roadMat, true, roadRefl)
	for _, lz in ipairs({ -15.2, -5.2, 5.2, 15.2 }) do
		makeTiledSpan(folder, "LaneWear_" .. tostring(math.floor(lz)), startX, endX, 0.04, 5.8, 0.02, lz, wearCol, Enum.Material.SmoothPlastic, false, roadRefl * 0.7)
	end
	makeTiledSpan(folder, "ShoulderN", startX, endX, 0.04, 2.0, 0.02, -19.8, shoulderCol)
	makeTiledSpan(folder, "ShoulderS", startX, endX, 0.04, 2.0, 0.02, 19.8, shoulderCol)
	makeTiledSpan(folder, "EdgeN", startX, endX, 0.06, 0.7, 0.04, -20.2, lineCol)
	makeTiledSpan(folder, "EdgeS", startX, endX, 0.06, 0.7, 0.04, 20.2, lineCol)

	-- Dashed lane dividers (wider spacing on 1-Mile tracks to keep part counts lean & fast)
	local dashStep = if maxDist >= 5000 then 76 elseif maxDist >= 2600 then 52 else 40
	local dashRows = { -10.2, 0.0, 10.2 }
	for dx = -40, endX - 60, dashStep do
		for _, dz in ipairs(dashRows) do
			makePart(folder, ("Dash_%d_%d"):format(dx, math.floor(dz)), Vector3.new(13.5, 0.06, 0.55), CFrame.new(dx, 0.045, dz), lineCol)
		end
	end

	-- Pre-Stage Burnout Box water/rubber pad behind start line (X = -26..-8)
	makePart(folder, "BurnoutBoxPad", Vector3.new(18, 0.055, 18), CFrame.new(-17, 0.035, 0), Color3.fromRGB(34, 42, 54), Enum.Material.Glass, false, 0.15, 0.35)
	makePart(folder, "BurnoutLineRear", Vector3.new(0.8, 0.06, 20), CFrame.new(-26, 0.048, 0), Color3.fromRGB(255, 185, 45))
	makePart(folder, "BurnoutLineFront", Vector3.new(0.8, 0.06, 20), CFrame.new(-8, 0.048, 0), Color3.fromRGB(255, 185, 45))

	-- Start Line Pad & Trackside Christmas Tree
	makePart(folder, "StartLinePad", Vector3.new(2.2, 0.08, 40.4), CFrame.new(0, 0.05, 0), Color3.fromRGB(248, 250, 255))
	makePart(folder, "TreePole", Vector3.new(0.65, 11.5, 0.65), CFrame.new(11, 5.75, -22.2), Color3.fromRGB(110, 118, 132), Enum.Material.Metal)
	makePart(folder, "TreeHead", Vector3.new(1.2, 5.2, 1.8), CFrame.new(11, 9.6, -22.2), Color3.fromRGB(38, 42, 52), Enum.Material.Metal)

	-- Distance milestone signs along far shoulder
	local milestones = {
		{ X = 0, Label = "START", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(22, 125, 72), Line = Color3.fromRGB(246, 250, 255) },
		{ X = 60, Label = "60 FT", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(26, 112, 74), Line = Color3.fromRGB(228, 236, 248) },
		{ X = 330, Label = "330 FT", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(26, 112, 74), Line = Color3.fromRGB(228, 236, 248) },
		{ X = 660, Label = "1/8 MILE", Color = Color3.fromRGB(255, 240, 120), Bg = Color3.fromRGB(24, 88, 152), Line = Color3.fromRGB(115, 205, 255) },
		{ X = 1000, Label = "1000 FT", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(26, 112, 74), Line = Color3.fromRGB(228, 236, 248) },
		{ X = 1320, Label = "1/4 MILE", Color = Color3.fromRGB(255, 240, 120), Bg = Color3.fromRGB(185, 38, 52), Line = Color3.fromRGB(255, 95, 110) },
		{ X = 2640, Label = "1/2 MILE", Color = Color3.fromRGB(255, 240, 120), Bg = Color3.fromRGB(145, 48, 175), Line = Color3.fromRGB(215, 115, 255) },
		{ X = 3960, Label = "3/4 MILE", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(48, 96, 148), Line = Color3.fromRGB(228, 236, 248) },
		{ X = 5280, Label = "1 MILE", Color = Color3.fromRGB(255, 235, 90), Bg = Color3.fromRGB(215, 72, 32), Line = Color3.fromRGB(255, 140, 60) },
	}
	for _, m in ipairs(milestones) do
		if m.X <= maxDist then
			makePart(folder, "MPostL_" .. m.Label, Vector3.new(0.55, 7.5, 0.55), CFrame.new(m.X - 3.2, 4.2, -28.2), Color3.fromRGB(165, 174, 188), Enum.Material.Metal)
			makePart(folder, "MPostR_" .. m.Label, Vector3.new(0.55, 7.5, 0.55), CFrame.new(m.X + 3.2, 4.2, -28.2), Color3.fromRGB(165, 174, 188), Enum.Material.Metal)
			makePart(folder, "MFrame_" .. m.Label, Vector3.new(10.2, 3.8, 0.35), CFrame.new(m.X, 8.2, -27.9), Color3.fromRGB(242, 246, 252))
			local board = makePart(folder, "MBoard_" .. m.Label, Vector3.new(9.6, 3.2, 0.45), CFrame.new(m.X, 8.2, -27.75) * CFrame.Angles(0, math.rad(180), 0), m.Bg)
			addSign(board, m.Label, m.Color, m.Bg)
			makePart(folder, "MLine_" .. m.Label, Vector3.new(1.15, 0.06, 40.4), CFrame.new(m.X, 0.05, 0), m.Line)
		end
	end

	-- Overhead finish gantries for every distance supported by this track
	local function buildGantry(xPos: number, bannerColor: Color3)
		makePart(folder, "GantryPL_" .. xPos, Vector3.new(2.0, 23, 2.0), CFrame.new(xPos, 11.5, -25.5), Color3.fromRGB(168, 178, 192), Enum.Material.Metal)
		makePart(folder, "GantryPR_" .. xPos, Vector3.new(2.0, 23, 2.0), CFrame.new(xPos, 11.5, 25.5), Color3.fromRGB(168, 178, 192), Enum.Material.Metal)
		makePart(folder, "GantryBeam_" .. xPos, Vector3.new(3.0, 3.6, 53), CFrame.new(xPos, 21.8, 0), Color3.fromRGB(185, 194, 208), Enum.Material.Metal)
		makePart(folder, "GantryTrim_" .. xPos, Vector3.new(3.3, 0.7, 51), CFrame.new(xPos, 19.7, 0), bannerColor, Enum.Material.Neon)
		for ci = -9, 9 do
			local checkCol = if (ci % 2 == 0) then Color3.fromRGB(245, 248, 255) else Color3.fromRGB(34, 38, 46)
			makePart(folder, ("FinishCheck_%d_%d"):format(xPos, ci), Vector3.new(2.4, 0.06, 2.0), CFrame.new(xPos, 0.055, ci * 2.05), checkCol)
		end
	end

	for _, distName in ipairs(track.Distances) do
		local xPos = GameConfig.TRACK.DISTANCES[distName]
		if xPos then
			buildGantry(xPos, accentCol)
		end
	end

	-- Biome-specific landmarks & backdrops
	if track.Biome == "Alpine" then
		buildAlpineBiome(folder, startX, endX, pal)
	elseif track.Biome == "Harbor" then
		buildHarborBiome(folder, startX, endX)
	elseif track.Biome == "Expressway" then
		buildExpresswayBiome(folder, startX, endX)
	elseif track.Biome == "Bridge" then
		buildBridgeBiome(folder, startX, endX)
	elseif track.Biome == "Dragway" then
		buildDragwayBiome(folder, startX, endX)
	elseif track.Biome == "SaltFlats" then
		buildSaltFlatsBiome(folder, startX, endX)
	end

	-- Consistent Garage Bay at X = -120
	buildGarageBay(folder)

	-- Lighting & weather emitter
	applyLighting(track)
	buildWeatherVolume(folder, track.Weather or "Clear")

	return track
end

function TrackBuilder.GetCurrentTrackId(): string
	return currentTrackId
end

function TrackBuilder.UpdateWeather(camX: number, enabled: boolean)
	if weatherPart and weatherEmitter then
		weatherPart.CFrame = CFrame.new(camX + 8, 24, 0)
		weatherEmitter.Enabled = enabled and (weatherEmitter.Rate > 0)
	end
end

return TrackBuilder
