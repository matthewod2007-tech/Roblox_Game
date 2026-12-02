--!strict
-- CarBuilder.luau
-- Builds stylized 2.5D voxel/pixel-inspired 3D cars facing +X across 9 distinct body styles
-- (Hatch, Coupe, Muscle, Supercar, Wagon, Truck, Roadster, JDM_Widebody, ProMod)
-- with dynamic performance visuals, liveries, neon underglow, tire lettering, rotating spoked wheels,
-- launch squat, tire smoke, and scaled exhaust/NOS flames.

local GameConfig = require(script.Parent.GameConfig)

local CarBuilder = {}

export type CarVisualConfig = {
	CarId: string,
	Paint: { number }?,
	RimColor: { number }?,
	Spoiler: string?,
	RideHeight: number?,
	TurboVisual: string?, -- "None" | "Intercooler" | "Blower"
	TireVisual: string?, -- "Street" | "Sport" | "Slick" | "ProSlick"
	ExhaustFlameScale: number?, -- 1.0 .. 1.9 from Exhaust upgrade
	Livery: string?, -- "none" | "racing_stripes" | "side_bolt" | "two_tone" | "carbon_hood" | "apex_checker"
	UnderglowEnabled: boolean?,
	UnderglowColor: { number }?,
	TireLettering: string?, -- "none" | "white" | "yellow" | "red"
}

export type CarRig = {
	Model: Model,
	BodyParts: { { Part: BasePart, Offset: CFrame } },
	WheelGroups: { { Parts: { { Part: BasePart, LocalOffset: CFrame } }, CenterOffset: Vector3 } },
	SmokeEmitter: ParticleEmitter,
	ExhaustFlame: ParticleEmitter,
	NosFlame: ParticleEmitter,
	BrakeLights: { BasePart },
	RideHeight: number,
	WheelRadius: number,
	UpdatePose: (self: CarRig, x: number, roadY: number, z: number, pitchDeg: number, wheelSpinRad: number) -> (),
	SetEffects: (self: CarRig, wheelspin: number, backfire: boolean, nosActive: boolean, braking: boolean) -> (),
	Destroy: (self: CarRig) -> (),
}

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
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- 9 distinct voxel car body silhouettes (all facing +X, centered around X=0)
local BODY_PRESETS = {
	Hatch = {
		Length = 13.6,
		Width = 6.2,
		WheelBase = 4.3,
		LowerHeight = 1.9,
		CabinLen = 6.8,
		CabinHeight = 1.85,
		CabinOffsetX = -1.2,
		HoodLen = 4.2,
		HoodHeight = 0.45,
		WheelRadius = 1.45,
	},
	Coupe = {
		Length = 15.2,
		Width = 6.5,
		WheelBase = 4.8,
		LowerHeight = 1.85,
		CabinLen = 6.0,
		CabinHeight = 1.65,
		CabinOffsetX = -0.7,
		HoodLen = 5.2,
		HoodHeight = 0.4,
		WheelRadius = 1.5,
	},
	Muscle = {
		Length = 16.4,
		Width = 6.8,
		WheelBase = 5.2,
		LowerHeight = 2.05,
		CabinLen = 5.6,
		CabinHeight = 1.55,
		CabinOffsetX = -1.0,
		HoodLen = 6.2,
		HoodHeight = 0.55,
		WheelRadius = 1.58,
	},
	Supercar = {
		Length = 15.8,
		Width = 7.0,
		WheelBase = 5.0,
		LowerHeight = 1.55,
		CabinLen = 5.4,
		CabinHeight = 1.25,
		CabinOffsetX = 0.2,
		HoodLen = 5.0,
		HoodHeight = 0.25,
		WheelRadius = 1.55,
	},
	Wagon = {
		Length = 15.8,
		Width = 6.4,
		WheelBase = 5.0,
		LowerHeight = 1.95,
		CabinLen = 9.2,
		CabinHeight = 1.85,
		CabinOffsetX = -2.1,
		HoodLen = 4.6,
		HoodHeight = 0.45,
		WheelRadius = 1.5,
	},
	Truck = {
		Length = 16.2,
		Width = 6.7,
		WheelBase = 5.2,
		LowerHeight = 2.15,
		CabinLen = 4.6,
		CabinHeight = 2.1,
		CabinOffsetX = 1.1,
		HoodLen = 4.4,
		HoodHeight = 0.55,
		WheelRadius = 1.62,
	},
	Roadster = {
		Length = 13.8,
		Width = 6.3,
		WheelBase = 4.5,
		LowerHeight = 1.62,
		CabinLen = 4.2,
		CabinHeight = 1.15,
		CabinOffsetX = -0.8,
		HoodLen = 5.2,
		HoodHeight = 0.32,
		WheelRadius = 1.42,
	},
	JDM_Widebody = {
		Length = 15.6,
		Width = 7.2,
		WheelBase = 4.9,
		LowerHeight = 1.78,
		CabinLen = 5.9,
		CabinHeight = 1.52,
		CabinOffsetX = -0.75,
		HoodLen = 5.5,
		HoodHeight = 0.42,
		WheelRadius = 1.52,
	},
	ProMod = {
		Length = 18.8,
		Width = 6.9,
		WheelBase = 6.4,
		LowerHeight = 1.42,
		CabinLen = 4.6,
		CabinHeight = 1.18,
		CabinOffsetX = -2.2,
		HoodLen = 8.4,
		HoodHeight = 0.35,
		WheelRadius = 1.45,
	},
	Euro_GT = {
		Length = 15.6,
		Width = 7.1,
		WheelBase = 5.0,
		LowerHeight = 1.76,
		CabinLen = 6.0,
		CabinHeight = 1.50,
		CabinOffsetX = -0.8,
		HoodLen = 5.6,
		HoodHeight = 0.40,
		WheelRadius = 1.52,
	},
}

local LETTERING_COLORS = {
	white = Color3.fromRGB(244, 246, 250),
	yellow = Color3.fromRGB(255, 212, 55),
	red = Color3.fromRGB(238, 62, 68),
}

function CarBuilder.Build(config: CarVisualConfig, parent: Instance): CarRig
	local carDef = GameConfig.GetCarById(config.CarId)
	local style = carDef.Style or "Coupe"
	local preset = BODY_PRESETS[style] or BODY_PRESETS.Coupe

	local paintColor = rgb(config.Paint, rgb(carDef.DefaultColor, Color3.fromRGB(220, 50, 50)))
	local rimColor = rgb(config.RimColor, Color3.fromRGB(210, 215, 220))
	local darkTrim = Color3.fromRGB(28, 30, 36)
	local carbonColor = Color3.fromRGB(36, 39, 46)
	local glassColor = Color3.fromRGB(38, 52, 70)
	local chromeColor = Color3.fromRGB(215, 222, 232)
	local rideHeight = math.clamp(config.RideHeight or 0, -0.75, 0.55)
	local livery = config.Livery or "none"

	local model = Instance.new("Model")
	model.Name = "Car_" .. carDef.Id
	model.Parent = parent

	local bodyParts: { { Part: BasePart, Offset: CFrame } } = {}
	local brakeLights: { BasePart } = {}

	local function addBody(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material?,
		shape: Enum.PartType?,
		transparency: number?
	): Part
		local p = makePart(model, name, size, color, material, shape)
		if transparency then
			p.Transparency = transparency
		end
		table.insert(bodyParts, { Part = p, Offset = offset })
		return p
	end

	local L = preset.Length
	local W = preset.Width
	local lowerH = preset.LowerHeight
	local baseY = preset.WheelRadius + 0.35 + rideHeight
	local deckY = baseY + lowerH

	-- Main lower chassis body
	addBody("MainBody", Vector3.new(L, lowerH, W), CFrame.new(0, baseY + lowerH * 0.5, 0), paintColor)

	-- Side skirts / dark pixel rocker trim
	addBody("RockerTrim", Vector3.new(L * 0.92, 0.38, W + 0.14), CFrame.new(0, baseY + 0.15, 0), darkTrim)

	-- Front & Rear Bumpers
	addBody("FrontBumper", Vector3.new(0.75, lowerH * 0.62, W + 0.14), CFrame.new(L * 0.5 + 0.22, baseY + lowerH * 0.32, 0), darkTrim)
	addBody("FrontLip", Vector3.new(1.05, 0.28, W + 0.28), CFrame.new(L * 0.5 + 0.38, baseY + 0.05, 0), Color3.fromRGB(22, 24, 28))
	addBody("RearBumper", Vector3.new(0.65, lowerH * 0.58, W + 0.14), CFrame.new(-L * 0.5 - 0.18, baseY + lowerH * 0.30, 0), darkTrim)

	-- Cabin / Roof (style-specific!)
	local cabY = deckY + preset.CabinHeight * 0.5
	if style == "Roadster" then
		-- Open-top cockpit: angled windshield + twin bucket seats + roll hoops!
		local wsX = preset.CabinOffsetX + preset.CabinLen * 0.45
		addBody("RoadsterWindshieldFrame", Vector3.new(0.32, 1.35, W - 0.7), CFrame.new(wsX, deckY + 0.65, 0) * CFrame.Angles(0, 0, math.rad(28)), darkTrim)
		addBody("RoadsterWindshieldGlass", Vector3.new(0.22, 1.15, W - 1.0), CFrame.new(wsX - 0.03, deckY + 0.65, 0) * CFrame.Angles(0, 0, math.rad(28)), glassColor, Enum.Material.Glass, nil, 0.2)
		addBody("CockpitTub", Vector3.new(preset.CabinLen * 0.85, 0.32, W - 1.1), CFrame.new(preset.CabinOffsetX - 0.15, deckY + 0.08, 0), Color3.fromRGB(26, 28, 34))
		addBody("SeatL", Vector3.new(1.0, 1.1, 1.5), CFrame.new(preset.CabinOffsetX - 0.9, deckY + 0.55, W * 0.22), Color3.fromRGB(165, 36, 42))
		addBody("SeatR", Vector3.new(1.0, 1.1, 1.5), CFrame.new(preset.CabinOffsetX - 0.9, deckY + 0.55, -W * 0.22), Color3.fromRGB(165, 36, 42))
		addBody("RollHoopL", Vector3.new(0.32, 0.85, 1.1), CFrame.new(preset.CabinOffsetX - 1.55, deckY + 0.75, W * 0.22), chromeColor, Enum.Material.Metal)
		addBody("RollHoopR", Vector3.new(0.32, 0.85, 1.1), CFrame.new(preset.CabinOffsetX - 1.55, deckY + 0.75, -W * 0.22), chromeColor, Enum.Material.Metal)
	else
		local roofColor = if livery == "two_tone" then darkTrim else paintColor
		addBody("Cabin", Vector3.new(preset.CabinLen, preset.CabinHeight, W - 0.65), CFrame.new(preset.CabinOffsetX, cabY, 0), roofColor)
		addBody(
			"SideGlass",
			Vector3.new(preset.CabinLen - 1.0, preset.CabinHeight - 0.42, W - 0.48),
			CFrame.new(preset.CabinOffsetX, cabY - 0.05, 0),
			glassColor,
			Enum.Material.Glass,
			nil,
			0.15
		)
		addBody(
			"Windshields",
			Vector3.new(preset.CabinLen + 0.14, preset.CabinHeight - 0.44, W - 1.15),
			CFrame.new(preset.CabinOffsetX, cabY - 0.06, 0),
			glassColor,
			Enum.Material.Glass,
			nil,
			0.15
		)
	end

	-- Style-specific body details!
	if style == "Truck" then
		-- Recessed pickup truck bed with bed rails & dark tonneau floor
		local bedLen = 6.2
		local bedX = -L * 0.5 + bedLen * 0.5 + 0.35
		addBody("TruckBedFloor", Vector3.new(bedLen, 0.26, W - 0.9), CFrame.new(bedX, deckY + 0.05, 0), Color3.fromRGB(28, 30, 34), Enum.Material.DiamondPlate)
		addBody("TruckBedWallL", Vector3.new(bedLen, 0.65, 0.42), CFrame.new(bedX, deckY + 0.32, W * 0.5 - 0.25), paintColor)
		addBody("TruckBedWallR", Vector3.new(bedLen, 0.65, 0.42), CFrame.new(bedX, deckY + 0.32, -(W * 0.5 - 0.25)), paintColor)
		addBody("TruckTailgate", Vector3.new(0.42, 0.65, W - 0.1), CFrame.new(-L * 0.5 + 0.25, deckY + 0.32, 0), paintColor)
		addBody("TruckRollBar", Vector3.new(0.42, 1.85, W - 1.1), CFrame.new(bedX + bedLen * 0.45, deckY + 0.95, 0), darkTrim, Enum.Material.Metal)
	elseif style == "Wagon" then
		-- Sport roof rails + rear hatch glass accent
		addBody("RoofRailL", Vector3.new(preset.CabinLen - 1.2, 0.24, 0.24), CFrame.new(preset.CabinOffsetX, deckY + preset.CabinHeight + 0.14, W * 0.36), chromeColor, Enum.Material.Metal)
		addBody("RoofRailR", Vector3.new(preset.CabinLen - 1.2, 0.24, 0.24), CFrame.new(preset.CabinOffsetX, deckY + preset.CabinHeight + 0.14, -W * 0.36), chromeColor, Enum.Material.Metal)
		addBody("WagonRoofLip", Vector3.new(0.85, 0.22, W - 0.7), CFrame.new(preset.CabinOffsetX - preset.CabinLen * 0.5 - 0.25, deckY + preset.CabinHeight - 0.08, 0), darkTrim)
	elseif style == "JDM_Widebody" then
		-- Bolt-on widebody fender flares, aggressive front canards, & rear diffuser
		for _, fx in ipairs({ preset.WheelBase, -preset.WheelBase }) do
			addBody("FlareL_" .. math.floor(fx), Vector3.new(3.9, 1.35, 0.48), CFrame.new(fx, baseY + lowerH * 0.48, W * 0.5 + 0.18), paintColor)
			addBody("FlareR_" .. math.floor(fx), Vector3.new(3.9, 1.35, 0.48), CFrame.new(fx, baseY + lowerH * 0.48, -(W * 0.5 + 0.18)), paintColor)
		end
		addBody("FrontSplitter", Vector3.new(1.5, 0.18, W + 0.7), CFrame.new(L * 0.5 + 0.55, baseY - 0.02, 0), carbonColor)
		addBody("RearDiffuser", Vector3.new(0.9, 0.65, W - 0.6), CFrame.new(-L * 0.5 - 0.25, baseY + 0.25, 0), carbonColor)
	elseif style == "ProMod" then
		-- Extended funny-car/Pro-Mod nose cone, built-in dual parachutes, long wheelie bars, & side zoomie pipes!
		addBody("ProModNose", Vector3.new(3.2, lowerH * 0.58, W - 0.5), CFrame.new(L * 0.5 + 1.1, baseY + lowerH * 0.32, 0), paintColor)
		addBody("ProModSplitter", Vector3.new(2.2, 0.16, W + 0.3), CFrame.new(L * 0.5 + 1.8, baseY - 0.02, 0), carbonColor)
		addBody("ZoomiePipesL", Vector3.new(2.6, 0.52, 0.48), CFrame.new(preset.WheelBase - 1.6, baseY + 0.45, W * 0.5 + 0.22), chromeColor, Enum.Material.Metal)
		addBody("ZoomiePipesR", Vector3.new(2.6, 0.52, 0.48), CFrame.new(preset.WheelBase - 1.6, baseY + 0.45, -(W * 0.5 + 0.22)), chromeColor, Enum.Material.Metal)
		addBody("ProModWheelieBarL", Vector3.new(4.8, 0.2, 0.24), CFrame.new(-L * 0.5 - 2.4, baseY - 0.15, W * 0.24), chromeColor, Enum.Material.Metal)
		addBody("ProModWheelieBarR", Vector3.new(4.8, 0.2, 0.24), CFrame.new(-L * 0.5 - 2.4, baseY - 0.15, -W * 0.24), chromeColor, Enum.Material.Metal)
		addBody("ProModChuteL", Vector3.new(0.95, 0.9, 1.0), CFrame.new(-L * 0.5 - 0.72, baseY + 0.85, 0.85), Color3.fromRGB(230, 48, 52))
		addBody("ProModChuteR", Vector3.new(0.95, 0.9, 1.0), CFrame.new(-L * 0.5 - 0.72, baseY + 0.85, -0.85), Color3.fromRGB(230, 48, 52))
	end

	-- Hood accent / power bulge (carbon if carbon_hood livery!)
	local hoodX = preset.CabinOffsetX + preset.CabinLen * 0.5 + preset.HoodLen * 0.42
	local hoodColor = if livery == "carbon_hood" then carbonColor else paintColor
	addBody(
		"HoodBulge",
		Vector3.new(preset.HoodLen * 0.85, preset.HoodHeight, W * 0.66),
		CFrame.new(math.min(L * 0.5 - preset.HoodLen * 0.45, hoodX), deckY + preset.HoodHeight * 0.32, 0),
		hoodColor
	)

	-- Liveries & racing stripes!
	local stripeColor = Color3.fromRGB(246, 248, 255)
	if livery == "racing_stripes" then
		addBody("RaceStripeL", Vector3.new(L * 0.96, 0.08, 0.75), CFrame.new(0, deckY + 0.04, 0.95), stripeColor)
		addBody("RaceStripeR", Vector3.new(L * 0.96, 0.08, 0.75), CFrame.new(0, deckY + 0.04, -0.95), stripeColor)
		if style ~= "Roadster" then
			addBody("RoofStripeL", Vector3.new(preset.CabinLen - 0.2, 0.08, 0.75), CFrame.new(preset.CabinOffsetX, deckY + preset.CabinHeight + 0.04, 0.95), stripeColor)
			addBody("RoofStripeR", Vector3.new(preset.CabinLen - 0.2, 0.08, 0.75), CFrame.new(preset.CabinOffsetX, deckY + preset.CabinHeight + 0.04, -0.95), stripeColor)
		end
	elseif livery == "side_bolt" then
		addBody("SideAccentMain", Vector3.new(L * 0.86, 0.48, W + 0.14), CFrame.new(-0.1, baseY + lowerH * 0.52, 0), Color3.fromRGB(255, 208, 45))
		addBody("SideAccentSlash", Vector3.new(2.2, 1.05, W + 0.18), CFrame.new(-1.8, baseY + lowerH * 0.56, 0) * CFrame.Angles(0, 0, math.rad(28)), stripeColor)
	elseif livery == "two_tone" then
		addBody("TwoToneLower", Vector3.new(L + 0.08, lowerH * 0.44, W + 0.1), CFrame.new(0, baseY + lowerH * 0.24, 0), Color3.fromRGB(240, 244, 250))
	elseif livery == "apex_checker" then
		for ci = 0, 5 do
			local cx = -L * 0.42 + ci * 1.15
			local cy = baseY + lowerH * (if (ci % 2 == 0) then 0.66 else 0.42)
			addBody("CheckDecal_" .. ci, Vector3.new(1.05, 0.42, W + 0.16), CFrame.new(cx, cy, 0), stripeColor)
		end
	elseif livery == "most_wanted" then
		local mwBlue = Color3.fromRGB(16, 74, 156)
		addBody("MWRearBlue", Vector3.new(L * 0.24, lowerH * 0.72, W + 0.14), CFrame.new(-L * 0.38, baseY + lowerH * 0.44, 0), mwBlue)
		addBody("MWFrontBlue", Vector3.new(L * 0.30, lowerH * 0.62, W + 0.14), CFrame.new(L * 0.34, baseY + lowerH * 0.62, 0), mwBlue)
		addBody("MWSlash1", Vector3.new(L * 0.36, 0.42, W + 0.18), CFrame.new(-0.4, baseY + lowerH * 0.56, 0) * CFrame.Angles(0, 0, math.rad(-20)), mwBlue)
		addBody("MWSlash2", Vector3.new(L * 0.32, 0.42, W + 0.18), CFrame.new(0.6, baseY + lowerH * 0.36, 0) * CFrame.Angles(0, 0, math.rad(-20)), mwBlue)
	end

	-- Underglow Neon Kit!
	if config.UnderglowEnabled then
		local ugCol = rgb(config.UnderglowColor, Color3.fromRGB(55, 225, 255))
		addBody("UnderglowBarL", Vector3.new(L * 0.72, 0.16, 0.28), CFrame.new(0, baseY - 0.08, W * 0.46), ugCol, Enum.Material.Neon)
		addBody("UnderglowBarR", Vector3.new(L * 0.72, 0.16, 0.28), CFrame.new(0, baseY - 0.08, -W * 0.46), ugCol, Enum.Material.Neon)
		local glowPart = addBody("UnderglowPool", Vector3.new(L * 0.82, 0.06, W * 0.92), CFrame.new(0, 0.07, 0), ugCol, Enum.Material.Neon, nil, 0.52)
		local pl = Instance.new("PointLight")
		pl.Color = ugCol
		pl.Brightness = 2.2
		pl.Range = 14
		pl.Parent = glowPart
	end

	-- Side pixel trim stripe & door handle
	addBody("SideStripe", Vector3.new(L * 0.78, 0.18, W + 0.08), CFrame.new(-0.1, baseY + lowerH * 0.52, 0), darkTrim)
	addBody("DoorHandle", Vector3.new(0.65, 0.16, W + 0.16), CFrame.new(preset.CabinOffsetX + 0.4, baseY + lowerH * 0.78, 0), darkTrim)

	-- Headlights (glowing Neon!)
	local noseX = if style == "ProMod" then (L * 0.5 + 2.65) else (L * 0.5 + 0.06)
	addBody(
		"Headlights",
		Vector3.new(0.28, 0.52, W - 1.1),
		CFrame.new(noseX, baseY + lowerH * 0.64, 0),
		Color3.fromRGB(255, 248, 210),
		Enum.Material.Neon
	)
	-- Front Grille
	addBody("Grille", Vector3.new(0.24, 0.58, W - 2.4), CFrame.new(noseX + 0.06, baseY + lowerH * 0.42, 0), Color3.fromRGB(18, 20, 24))

	-- Taillights / Brake lights
	local tail = addBody(
		"Taillights",
		Vector3.new(0.28, 0.52, W - 1.0),
		CFrame.new(-L * 0.5 - 0.06, baseY + lowerH * 0.68, 0),
		Color3.fromRGB(220, 35, 35),
		Enum.Material.Neon
	)
	table.insert(brakeLights, tail)

	-- Exhaust pipe + flame emitters (scaled by Exhaust upgrade!)
	local flameScale = math.clamp(config.ExhaustFlameScale or 1.0, 0.9, 2.2)
	local exhaustPart = addBody(
		"ExhaustTip",
		Vector3.new(0.95, 0.45 * math.min(1.4, flameScale), 0.45 * math.min(1.4, flameScale)),
		CFrame.new(-L * 0.5 - 0.45, baseY + 0.25, W * 0.28),
		chromeColor,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)

	local flameAttach = Instance.new("Attachment")
	flameAttach.Position = Vector3.new(-0.5, 0, 0)
	flameAttach.Parent = exhaustPart

	local exhaustFlame = Instance.new("ParticleEmitter")
	exhaustFlame.Name = "ExhaustFlame"
	exhaustFlame.Enabled = false
	exhaustFlame.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 140)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 115, 20)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 30, 10)),
	})
	exhaustFlame.LightEmission = 1
	exhaustFlame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8 * flameScale),
		NumberSequenceKeypoint.new(1, 0.12 * flameScale),
	})
	exhaustFlame.Lifetime = NumberRange.new(0.08, 0.16 * math.min(1.5, flameScale))
	exhaustFlame.Speed = NumberRange.new(16 * flameScale, 26 * flameScale)
	exhaustFlame.Rate = math.floor(65 * flameScale)
	exhaustFlame.EmissionDirection = Enum.NormalId.Left
	exhaustFlame.Parent = flameAttach

	local nosFlame = Instance.new("ParticleEmitter")
	nosFlame.Name = "NosFlame"
	nosFlame.Enabled = false
	nosFlame.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(225, 250, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(45, 175, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(35, 65, 255)),
	})
	nosFlame.LightEmission = 1
	nosFlame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.15 * flameScale), NumberSequenceKeypoint.new(1, 0.15) })
	nosFlame.Lifetime = NumberRange.new(0.12, 0.22)
	nosFlame.Speed = NumberRange.new(26, 40)
	nosFlame.Rate = 95
	nosFlame.EmissionDirection = Enum.NormalId.Left
	nosFlame.Parent = flameAttach

	-- Visual Upgrade: Intercooler or Hood Blower!
	local turboVisual = config.TurboVisual or "None"
	if turboVisual == "Intercooler" then
		addBody(
			"Intercooler",
			Vector3.new(0.45, 0.72, W - 2.1),
			CFrame.new(L * 0.5 + 0.34, baseY + 0.42, 0),
			chromeColor,
			Enum.Material.DiamondPlate
		)
	elseif turboVisual == "Blower" then
		local blowerX = math.min(L * 0.5 - 2.3, hoodX + 0.2)
		addBody("BlowerBase", Vector3.new(2.2, 0.95, 2.0), CFrame.new(blowerX, deckY + 0.65, 0), chromeColor, Enum.Material.Metal)
		addBody("BlowerScoop", Vector3.new(2.6, 0.65, 2.3), CFrame.new(blowerX + 0.2, deckY + 1.25, 0), Color3.fromRGB(235, 238, 245), Enum.Material.Metal)
		addBody("BlowerIntake", Vector3.new(0.2, 0.45, 1.85), CFrame.new(blowerX + 1.48, deckY + 1.25, 0), Color3.fromRGB(210, 35, 35))
	end

	-- Spoiler customization
	local spoiler = config.Spoiler or "none"
	local rearX = -L * 0.5 + 0.65
	if spoiler == "ducktail" then
		addBody("Ducktail", Vector3.new(0.9, 0.55, W - 0.3), CFrame.new(rearX, deckY + 0.28, 0) * CFrame.Angles(0, 0, math.rad(-22)), paintColor)
	elseif spoiler == "gt_wing" then
		addBody("WingStrutL", Vector3.new(0.45, 1.45, 0.22), CFrame.new(rearX, deckY + 0.72, W * 0.32), darkTrim)
		addBody("WingStrutR", Vector3.new(0.45, 1.45, 0.22), CFrame.new(rearX, deckY + 0.72, -W * 0.32), darkTrim)
		addBody("WingBlade", Vector3.new(1.25, 0.22, W + 0.8), CFrame.new(rearX - 0.15, deckY + 1.45, 0) * CFrame.Angles(0, 0, math.rad(-10)), darkTrim)
		addBody("WingEndL", Vector3.new(1.5, 0.85, 0.14), CFrame.new(rearX - 0.15, deckY + 1.45, (W + 0.8) * 0.5), paintColor)
		addBody("WingEndR", Vector3.new(1.5, 0.85, 0.14), CFrame.new(rearX - 0.15, deckY + 1.45, -(W + 0.8) * 0.5), paintColor)
	elseif spoiler == "drag_chute" then
		addBody("DragWing", Vector3.new(2.2, 0.18, W + 0.3), CFrame.new(rearX - 0.85, deckY + 0.42, 0) * CFrame.Angles(0, 0, math.rad(-8)), darkTrim)
		addBody("DragPlateL", Vector3.new(2.3, 0.95, 0.15), CFrame.new(rearX - 0.85, deckY + 0.42, (W + 0.3) * 0.5), paintColor)
		addBody("DragPlateR", Vector3.new(2.3, 0.95, 0.15), CFrame.new(rearX - 0.85, deckY + 0.42, -(W + 0.3) * 0.5), paintColor)
		if style ~= "ProMod" then
			addBody("ParachutePack", Vector3.new(0.85, 0.85, 1.15), CFrame.new(-L * 0.5 - 0.65, baseY + 0.75, 0), Color3.fromRGB(230, 50, 50))
			addBody("WheelieBar", Vector3.new(3.2, 0.18, 0.22), CFrame.new(-L * 0.5 - 1.7, baseY - 0.25, 0), chromeColor, Enum.Material.Metal)
		end
	end

	-- Wheels (4 wheels, rear wider if Slick/ProSlick, ProMod gets massive rear drag slicks!)
	local wheelGroups: { { Parts: { { Part: BasePart, LocalOffset: CFrame } }, CenterOffset: Vector3 } } = {}
	local wheelRadius = preset.WheelRadius
	local tireVisual = config.TireVisual or "Street"
	local rearWidth = if tireVisual == "ProSlick" then 1.75 elseif tireVisual == "Slick" then 1.45 else 1.15
	local rearRadius = if style == "ProMod"
		then wheelRadius + 0.42
		elseif tireVisual == "ProSlick" then wheelRadius + 0.16
		else wheelRadius
	local frontRadius = if style == "ProMod" then wheelRadius - 0.22 else wheelRadius
	local letterCol = LETTERING_COLORS[config.TireLettering or "none"]

	local wheelSpecs = {
		{ Name = "WheelFL", X = preset.WheelBase, Z = W * 0.5 - 0.25, R = frontRadius, Thick = 1.05 },
		{ Name = "WheelFR", X = preset.WheelBase, Z = -(W * 0.5 - 0.25), R = frontRadius, Thick = 1.05 },
		{ Name = "WheelRL", X = -preset.WheelBase, Z = W * 0.5 - 0.2, R = rearRadius, Thick = rearWidth },
		{ Name = "WheelRR", X = -preset.WheelBase, Z = -(W * 0.5 - 0.2), R = rearRadius, Thick = rearWidth },
	}

	for _, ws in ipairs(wheelSpecs) do
		local partsList: { { Part: BasePart, LocalOffset: CFrame } } = {}
		local tireColor = Color3.fromRGB(26, 28, 32)
		local tire = makePart(model, ws.Name .. "_Tire", Vector3.new(ws.Thick, ws.R * 2, ws.R * 2), tireColor, Enum.Material.Rubber, Enum.PartType.Cylinder)
		table.insert(partsList, { Part = tire, LocalOffset = CFrame.Angles(0, math.rad(90), 0) })

		-- Optional Race Tire Lettering ring (high-contrast white/yellow/red pixel sidewall band!)
		if letterCol then
			local band = makePart(model, ws.Name .. "_LetterBand", Vector3.new(ws.Thick + 0.04, ws.R * 1.66, ws.R * 1.66), letterCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			table.insert(partsList, { Part = band, LocalOffset = CFrame.Angles(0, math.rad(90), 0) })
			local innerTire = makePart(model, ws.Name .. "_InnerTire", Vector3.new(ws.Thick + 0.06, ws.R * 1.46, ws.R * 1.46), tireColor, Enum.Material.Rubber, Enum.PartType.Cylinder)
			table.insert(partsList, { Part = innerTire, LocalOffset = CFrame.Angles(0, math.rad(90), 0) })
		end

		-- Rim hub
		local rim = makePart(model, ws.Name .. "_Rim", Vector3.new(ws.Thick + 0.1, ws.R * 1.24, ws.R * 1.24), rimColor, Enum.Material.Metal, Enum.PartType.Cylinder)
		table.insert(partsList, { Part = rim, LocalOffset = CFrame.Angles(0, math.rad(90), 0) })

		-- Visible rotating cross-spokes
		local spoke1 = makePart(model, ws.Name .. "_Spoke1", Vector3.new(ws.R * 1.18, 0.28, ws.Thick + 0.16), darkTrim, Enum.Material.Metal)
		table.insert(partsList, { Part = spoke1, LocalOffset = CFrame.new(0, 0, 0) })
		local spoke2 = makePart(model, ws.Name .. "_Spoke2", Vector3.new(0.28, ws.R * 1.18, ws.Thick + 0.16), darkTrim, Enum.Material.Metal)
		table.insert(partsList, { Part = spoke2, LocalOffset = CFrame.new(0, 0, 0) })

		table.insert(wheelGroups, {
			Parts = partsList,
			CenterOffset = Vector3.new(ws.X, ws.R, ws.Z),
		})
	end

	-- Tire smoke emitter anchored to non-spinning chassis directly at rear tire contact patch
	local smokeHost = bodyParts[1].Part
	local smokeAttach = Instance.new("Attachment")
	smokeAttach.Position = Vector3.new(-preset.WheelBase, -(baseY + lowerH * 0.5) + 0.25, W * 0.42)
	smokeAttach.Parent = smokeHost

	local smokeEmitter = Instance.new("ParticleEmitter")
	smokeEmitter.Name = "TireSmoke"
	smokeEmitter.Enabled = false
	smokeEmitter.Color = ColorSequence.new(Color3.fromRGB(235, 238, 245))
	smokeEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	smokeEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(1, 3.6),
	})
	smokeEmitter.Lifetime = NumberRange.new(0.45, 0.85)
	smokeEmitter.Speed = NumberRange.new(4, 11)
	smokeEmitter.SpreadAngle = Vector2.new(35, 35)
	smokeEmitter.Rate = 45
	smokeEmitter.Parent = smokeAttach

	local rig: CarRig = {
		Model = model,
		BodyParts = bodyParts,
		WheelGroups = wheelGroups,
		SmokeEmitter = smokeEmitter,
		ExhaustFlame = exhaustFlame,
		NosFlame = nosFlame,
		BrakeLights = brakeLights,
		RideHeight = rideHeight,
		WheelRadius = wheelRadius,
		UpdatePose = function(self: CarRig, x: number, roadY: number, z: number, pitchDeg: number, wheelSpinRad: number)
			local baseCF = CFrame.new(x, roadY, z)
			local squatCF = baseCF * CFrame.new(-3.2, 1.5, 0) * CFrame.Angles(0, 0, math.rad(pitchDeg)) * CFrame.new(3.2, -1.5, 0)
			for _, item in ipairs(self.BodyParts) do
				item.Part.CFrame = squatCF * item.Offset
			end

			local spinCF = CFrame.Angles(0, 0, -wheelSpinRad)
			for _, wg in ipairs(self.WheelGroups) do
				local centerCF = baseCF * CFrame.new(wg.CenterOffset) * spinCF
				for _, wp in ipairs(wg.Parts) do
					wp.Part.CFrame = centerCF * wp.LocalOffset
				end
			end
		end,
		SetEffects = function(self: CarRig, wheelspin: number, backfire: boolean, nosActive: boolean, braking: boolean)
			self.SmokeEmitter.Enabled = wheelspin > 0.14
			self.SmokeEmitter.Rate = math.floor(20 + wheelspin * 60)
			self.ExhaustFlame.Enabled = backfire and not nosActive
			self.NosFlame.Enabled = nosActive
			local tailColor = if braking then Color3.fromRGB(255, 30, 30) else Color3.fromRGB(165, 25, 25)
			for _, bl in ipairs(self.BrakeLights) do
				bl.Color = tailColor
			end
		end,
		Destroy = function(self: CarRig)
			if self.Model and self.Model.Parent then
				self.Model:Destroy()
			end
		end,
	}

	rig:UpdatePose(0, 0, 0, 0, 0)
	return rig
end

return CarBuilder
