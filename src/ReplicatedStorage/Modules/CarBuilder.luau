--!strict
-- CarBuilder.luau
-- Builds stylized 2.5D voxel/pixel-inspired 3D cars facing +X with dynamic upgrades,
-- rotating wheels with visible spokes, headlights, taillights, tire smoke, and exhaust/NOS flames.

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

-- Silhouettes for the 4 distinct car body styles (all facing +X, centered around X=0, Y above wheel axle)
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
}

function CarBuilder.Build(config: CarVisualConfig, parent: Instance): CarRig
	local carDef = GameConfig.GetCarById(config.CarId)
	local preset = BODY_PRESETS[carDef.Style] or BODY_PRESETS.Coupe

	local paintColor = rgb(config.Paint, rgb(carDef.DefaultColor, Color3.fromRGB(220, 50, 50)))
	local rimColor = rgb(config.RimColor, Color3.fromRGB(210, 215, 220))
	local darkTrim = Color3.fromRGB(28, 30, 36)
	local glassColor = Color3.fromRGB(38, 52, 70)
	local chromeColor = Color3.fromRGB(215, 222, 232)
	local rideHeight = math.clamp(config.RideHeight or 0, -0.45, 0.35)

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

	-- Main lower chassis body
	addBody("MainBody", Vector3.new(L, lowerH, W), CFrame.new(0, baseY + lowerH * 0.5, 0), paintColor)

	-- Side skirts / dark pixel rocker trim
	addBody("RockerTrim", Vector3.new(L * 0.92, 0.38, W + 0.12), CFrame.new(0, baseY + 0.15, 0), darkTrim)

	-- Front & Rear Bumpers
	addBody("FrontBumper", Vector3.new(0.75, lowerH * 0.62, W + 0.14), CFrame.new(L * 0.5 + 0.22, baseY + lowerH * 0.32, 0), darkTrim)
	addBody("FrontLip", Vector3.new(0.95, 0.28, W + 0.24), CFrame.new(L * 0.5 + 0.35, baseY + 0.05, 0), Color3.fromRGB(22, 24, 28))
	addBody("RearBumper", Vector3.new(0.65, lowerH * 0.58, W + 0.14), CFrame.new(-L * 0.5 - 0.18, baseY + lowerH * 0.30, 0), darkTrim)

	-- Cabin / Roof
	local cabY = baseY + lowerH + preset.CabinHeight * 0.5
	addBody("Cabin", Vector3.new(preset.CabinLen, preset.CabinHeight, W - 0.65), CFrame.new(preset.CabinOffsetX, cabY, 0), paintColor)
	-- Side windows (pixel inset effect on both +Z and -Z sides)
	addBody(
		"SideGlass",
		Vector3.new(preset.CabinLen - 1.0, preset.CabinHeight - 0.42, W - 0.48),
		CFrame.new(preset.CabinOffsetX, cabY - 0.05, 0),
		glassColor,
		Enum.Material.Glass,
		nil,
		0.15
	)
	-- Front & Rear windshield
	addBody(
		"Windshields",
		Vector3.new(preset.CabinLen + 0.14, preset.CabinHeight - 0.44, W - 1.15),
		CFrame.new(preset.CabinOffsetX, cabY - 0.06, 0),
		glassColor,
		Enum.Material.Glass,
		nil,
		0.15
	)

	-- Hood accent / power bulge
	local hoodX = preset.CabinOffsetX + preset.CabinLen * 0.5 + preset.HoodLen * 0.42
	addBody(
		"HoodBulge",
		Vector3.new(preset.HoodLen * 0.85, preset.HoodHeight, W * 0.66),
		CFrame.new(math.min(L * 0.5 - preset.HoodLen * 0.45, hoodX), baseY + lowerH + preset.HoodHeight * 0.32, 0),
		paintColor
	)

	-- Side pixel trim stripe & door handle
	addBody("SideStripe", Vector3.new(L * 0.78, 0.18, W + 0.08), CFrame.new(-0.1, baseY + lowerH * 0.52, 0), darkTrim)
	addBody("DoorHandle", Vector3.new(0.65, 0.16, W + 0.16), CFrame.new(preset.CabinOffsetX + 0.4, baseY + lowerH * 0.78, 0), darkTrim)

	-- Headlights (glowing Neon!)
	addBody(
		"Headlights",
		Vector3.new(0.28, 0.52, W - 1.1),
		CFrame.new(L * 0.5 + 0.06, baseY + lowerH * 0.68, 0),
		Color3.fromRGB(255, 248, 210),
		Enum.Material.Neon
	)
	-- Front Grille
	addBody("Grille", Vector3.new(0.24, 0.58, W - 2.4), CFrame.new(L * 0.5 + 0.12, baseY + lowerH * 0.45, 0), Color3.fromRGB(18, 20, 24))

	-- Taillights / Brake lights
	local tail = addBody(
		"Taillights",
		Vector3.new(0.28, 0.52, W - 1.0),
		CFrame.new(-L * 0.5 - 0.06, baseY + lowerH * 0.68, 0),
		Color3.fromRGB(220, 35, 35),
		Enum.Material.Neon
	)
	table.insert(brakeLights, tail)

	-- Exhaust pipe + flame emitters
	local exhaustPart = addBody(
		"ExhaustTip",
		Vector3.new(0.95, 0.45, 0.45),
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
	exhaustFlame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0.1) })
	exhaustFlame.Lifetime = NumberRange.new(0.08, 0.16)
	exhaustFlame.Speed = NumberRange.new(16, 26)
	exhaustFlame.Rate = 65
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
	nosFlame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.15), NumberSequenceKeypoint.new(1, 0.15) })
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
		addBody(
			"BlowerBase",
			Vector3.new(2.2, 0.95, 2.0),
			CFrame.new(blowerX, baseY + lowerH + 0.65, 0),
			chromeColor,
			Enum.Material.Metal
		)
		addBody(
			"BlowerScoop",
			Vector3.new(2.6, 0.65, 2.3),
			CFrame.new(blowerX + 0.2, baseY + lowerH + 1.25, 0),
			Color3.fromRGB(235, 238, 245),
			Enum.Material.Metal
		)
		addBody(
			"BlowerIntake",
			Vector3.new(0.2, 0.45, 1.85),
			CFrame.new(blowerX + 1.48, baseY + lowerH + 1.25, 0),
			Color3.fromRGB(210, 35, 35),
			Enum.Material.SmoothPlastic
		)
	end

	-- Spoiler customization
	local spoiler = config.Spoiler or "none"
	local rearX = -L * 0.5 + 0.65
	local deckY = baseY + lowerH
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
		-- Wheelie bar + parachute pack!
		addBody("ParachutePack", Vector3.new(0.85, 0.85, 1.15), CFrame.new(-L * 0.5 - 0.65, baseY + 0.75, 0), Color3.fromRGB(230, 50, 50))
		addBody("WheelieBar", Vector3.new(3.2, 0.18, 0.22), CFrame.new(-L * 0.5 - 1.7, baseY - 0.25, 0), chromeColor, Enum.Material.Metal)
	end

	-- Wheels (4 wheels, rear wider if Slick/ProSlick)
	local wheelGroups: { { Parts: { { Part: BasePart, LocalOffset: CFrame } }, CenterOffset: Vector3 } } = {}
	local wheelRadius = preset.WheelRadius
	local tireVisual = config.TireVisual or "Street"
	local rearWidth = if tireVisual == "ProSlick" then 1.65 elseif tireVisual == "Slick" then 1.4 else 1.15
	local rearRadius = if tireVisual == "ProSlick" then wheelRadius + 0.16 else wheelRadius

	local wheelSpecs = {
		{ Name = "WheelFL", X = preset.WheelBase, Z = W * 0.5 - 0.25, R = wheelRadius, Thick = 1.1 },
		{ Name = "WheelFR", X = preset.WheelBase, Z = -(W * 0.5 - 0.25), R = wheelRadius, Thick = 1.1 },
		{ Name = "WheelRL", X = -preset.WheelBase, Z = W * 0.5 - 0.2, R = rearRadius, Thick = rearWidth },
		{ Name = "WheelRR", X = -preset.WheelBase, Z = -(W * 0.5 - 0.2), R = rearRadius, Thick = rearWidth },
	}

	local rearSmokePart: BasePart? = nil
	for _, ws in ipairs(wheelSpecs) do
		local partsList: { { Part: BasePart, LocalOffset: CFrame } } = {}
		local tireColor = Color3.fromRGB(26, 28, 32)
		-- Cylinder axle along local X -> rotate Y by 90 deg so axle is world Z
		local tire = makePart(model, ws.Name .. "_Tire", Vector3.new(ws.Thick, ws.R * 2, ws.R * 2), tireColor, Enum.Material.Rubber, Enum.PartType.Cylinder)
		table.insert(partsList, { Part = tire, LocalOffset = CFrame.Angles(0, math.rad(90), 0) })

		-- Rim hub
		local rim = makePart(model, ws.Name .. "_Rim", Vector3.new(ws.Thick + 0.08, ws.R * 1.25, ws.R * 1.25), rimColor, Enum.Material.Metal, Enum.PartType.Cylinder)
		table.insert(partsList, { Part = rim, LocalOffset = CFrame.Angles(0, math.rad(90), 0) })

		-- Visible rotating cross-spokes so wheel spin is super clear in 2.5D!
		local spoke1 = makePart(model, ws.Name .. "_Spoke1", Vector3.new(ws.R * 1.18, 0.28, ws.Thick + 0.14), darkTrim, Enum.Material.Metal)
		table.insert(partsList, { Part = spoke1, LocalOffset = CFrame.new(0, 0, 0) })
		local spoke2 = makePart(model, ws.Name .. "_Spoke2", Vector3.new(0.28, ws.R * 1.18, ws.Thick + 0.14), darkTrim, Enum.Material.Metal)
		table.insert(partsList, { Part = spoke2, LocalOffset = CFrame.new(0, 0, 0) })

		if ws.Name == "WheelRL" then
			rearSmokePart = tire
		end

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
			-- Pitch around rear axle for authentic drag-launch squat!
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
