--!strict
-- PixelCar2D.luau
-- Pure 2D pixel-art side-profile car renderer (Pixel Car Racer style) supporting all 10 body styles
-- (Hatch, Coupe, Muscle, Supercar, Wagon, Truck, Roadster, JDM_Widebody, ProMod, Euro_GT),
-- 3-tone cel shading + 1px pixel outlines, liveries, spoilers, intercoolers/blowers,
-- neon underglow, ride-height stance, rotating spoked pixel wheels with tire lettering, calipers & drag slicks,
-- launch squat/wheelie rotation, brake/headlight glow, and scaled exhaust/NOS pixel flames.

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))

local PixelCar2D = {}

export type CarVisualConfig = {
	CarId: string,
	Paint: { number }?,
	RimColor: { number }?,
	Spoiler: string?,
	RideHeight: number?,
	TurboVisual: string?, -- "None" | "Intercooler" | "Blower"
	TireVisual: string?, -- "Street" | "Sport" | "Slick" | "ProSlick"
	ExhaustFlameScale: number?, -- 1.0 .. 1.9
	Livery: string?, -- "none" | "racing_stripes" | "side_bolt" | "two_tone" | "carbon_hood" | "apex_checker" | "most_wanted" | "furious_tribal" | "bayside_stripes" | "tokyo_drift" | "hyper_tangerine"
	UnderglowEnabled: boolean?,
	UnderglowColor: { number }?,
	TireLettering: string?, -- "none" | "white" | "yellow" | "red"
	FlameColor: string?, -- Custom Flex Pass: "default" | "plasma" | "emerald" | "crimson" | "gold"
	NightMode: boolean?,
}

export type CarSprite2D = {
	Root: Frame,
	BodyPivot: Frame,
	WheelRadius: number,
	RearTireAnchorX: number, -- normalized [0..1] X of rear tire contact patch inside Root
	RearTireAnchorY: number, -- normalized [0..1] Y of rear tire contact patch inside Root
	ExhaustAnchorX: number, -- normalized [0..1] X of exhaust tip inside Root
	ExhaustAnchorY: number, -- normalized [0..1] Y of exhaust tip inside Root
	SetPose: (self: CarSprite2D, pitchDeg: number, wheelSpinRad: number, bobPx: number?) -> (),
	SetEffects: (self: CarSprite2D, wheelspin: number, backfire: boolean, nosActive: boolean, braking: boolean, nightMode: boolean?, boostRatio: number?, shiftFlash: boolean?) -> (),
	Destroy: (self: CarSprite2D) -> (),
}

-- Virtual pixel canvas dimensions (car faces RIGHT / +X)
local GRID_W = 80
local GRID_H = 34
local GROUND_Y = 30 -- Road contact line (4px left below for shadow & neon underglow pool)

local OUTLINE_COL = Color3.fromRGB(14, 16, 22)
local DARK_TRIM = Color3.fromRGB(28, 32, 40)
local CARBON_DARK = Color3.fromRGB(30, 33, 40)
local CARBON_LIGHT = Color3.fromRGB(48, 52, 62)
local CHROME_MID = Color3.fromRGB(205, 214, 226)
local CHROME_HI = Color3.fromRGB(242, 246, 255)
local CHROME_LO = Color3.fromRGB(122, 132, 148)
local GLASS_DARK = Color3.fromRGB(32, 46, 68)
local GLASS_MID = Color3.fromRGB(52, 74, 104)
local GLASS_GLARE = Color3.fromRGB(125, 168, 214)

local LETTERING_COLORS: { [string]: Color3 } = {
	white = Color3.fromRGB(246, 248, 252),
	yellow = Color3.fromRGB(255, 216, 52),
	red = Color3.fromRGB(242, 58, 66),
}

local function rgb(arr: { number }?, fallback: Color3): Color3
	if arr and #arr >= 3 then
		return Color3.fromRGB(arr[1], arr[2], arr[3])
	end
	return fallback
end

local function shade(c: Color3, delta: number): Color3
	local r = math.clamp(math.floor(c.R * 255 + delta + 0.5), 0, 255)
	local g = math.clamp(math.floor(c.G * 255 + delta + 0.5), 0, 255)
	local b = math.clamp(math.floor(c.B * 255 + delta + 0.5), 0, 255)
	return Color3.fromRGB(r, g, b)
end

local function pxFrame(
	parent: Instance,
	gx: number,
	gy: number,
	gw: number,
	gh: number,
	color: Color3,
	z: number,
	trans: number?,
	name: string?
): Frame
	local f = Instance.new("Frame")
	f.Name = name or "Px"
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = trans or 0
	f.ZIndex = z
	f.Position = UDim2.fromScale(gx / GRID_W, gy / GRID_H)
	f.Size = UDim2.fromScale(gw / GRID_W, gh / GRID_H)
	f.Parent = parent
	return f
end

-- Adds a filled pixel block AND its 1px exterior silhouette outline behind it (Z=2)
local function addBodyBlock(parent: Instance, gx: number, gy: number, gw: number, gh: number, color: Color3, z: number?)
	pxFrame(parent, gx - 1, gy - 1, gw + 2, gh + 2, OUTLINE_COL, 2, 0, "Out")
	return pxFrame(parent, gx, gy, gw, gh, color, z or 4, 0, "Fill")
end

-- 9 distinct 2D side-profile pixel car templates (in virtual grid coordinates, facing RIGHT)
type StyleSpec = {
	LeftX: number,
	RightX: number,
	DeckY: number, -- Top of lower body / beltline
	BottomY: number, -- Bottom of rocker sill
	RearAxleX: number,
	FrontAxleX: number,
	WheelR: number, -- Virtual pixel radius (4.6 .. 5.8)
	CabLeftX: number,
	CabRightX: number,
	RoofY: number,
	HoodSlantX: number, -- Where hood drops slightly near nose
	SpoilerX: number,
	SpoilerY: number,
	BlowerX: number,
	PhysicsWheelRadius: number,
}

local STYLE_SPECS: { [string]: StyleSpec } = {
	Hatch = {
		LeftX = 20, RightX = 60, DeckY = 18, BottomY = 26,
		RearAxleX = 27, FrontAxleX = 52, WheelR = 5.0,
		CabLeftX = 22, CabRightX = 47, RoofY = 11,
		HoodSlantX = 56, SpoilerX = 21, SpoilerY = 11, BlowerX = 51,
		PhysicsWheelRadius = 1.45,
	},
	Coupe = {
		LeftX = 17, RightX = 63, DeckY = 18, BottomY = 26,
		RearAxleX = 26, FrontAxleX = 54, WheelR = 5.1,
		CabLeftX = 25, CabRightX = 48, RoofY = 12,
		HoodSlantX = 58, SpoilerX = 19, SpoilerY = 18, BlowerX = 52,
		PhysicsWheelRadius = 1.50,
	},
	Muscle = {
		LeftX = 15, RightX = 65, DeckY = 17, BottomY = 26,
		RearAxleX = 25, FrontAxleX = 55, WheelR = 5.3,
		CabLeftX = 25, CabRightX = 46, RoofY = 11,
		HoodSlantX = 62, SpoilerX = 17, SpoilerY = 17, BlowerX = 52,
		PhysicsWheelRadius = 1.58,
	},
	Supercar = {
		LeftX = 16, RightX = 64, DeckY = 19, BottomY = 26,
		RearAxleX = 25, FrontAxleX = 54, WheelR = 5.2,
		CabLeftX = 28, CabRightX = 51, RoofY = 14,
		HoodSlantX = 57, SpoilerX = 18, SpoilerY = 19, BlowerX = 32,
		PhysicsWheelRadius = 1.55,
	},
	Wagon = {
		LeftX = 16, RightX = 64, DeckY = 18, BottomY = 26,
		RearAxleX = 25, FrontAxleX = 55, WheelR = 5.1,
		CabLeftX = 18, CabRightX = 49, RoofY = 11,
		HoodSlantX = 59, SpoilerX = 17, SpoilerY = 11, BlowerX = 53,
		PhysicsWheelRadius = 1.50,
	},
	Truck = {
		LeftX = 16, RightX = 64, DeckY = 18, BottomY = 26,
		RearAxleX = 25, FrontAxleX = 55, WheelR = 5.4,
		CabLeftX = 35, CabRightX = 51, RoofY = 10,
		HoodSlantX = 60, SpoilerX = 17, SpoilerY = 18, BlowerX = 55,
		PhysicsWheelRadius = 1.62,
	},
	Roadster = {
		LeftX = 19, RightX = 61, DeckY = 19, BottomY = 26,
		RearAxleX = 27, FrontAxleX = 53, WheelR = 4.9,
		CabLeftX = 29, CabRightX = 46, RoofY = 15,
		HoodSlantX = 56, SpoilerX = 20, SpoilerY = 19, BlowerX = 50,
		PhysicsWheelRadius = 1.42,
	},
	JDM_Widebody = {
		LeftX = 16, RightX = 64, DeckY = 18, BottomY = 26,
		RearAxleX = 25, FrontAxleX = 55, WheelR = 5.2,
		CabLeftX = 25, CabRightX = 48, RoofY = 12,
		HoodSlantX = 58, SpoilerX = 18, SpoilerY = 18, BlowerX = 52,
		PhysicsWheelRadius = 1.52,
	},
	ProMod = {
		LeftX = 15, RightX = 72, DeckY = 19, BottomY = 26,
		RearAxleX = 24, FrontAxleX = 60, WheelR = 5.0,
		CabLeftX = 22, CabRightX = 40, RoofY = 14,
		HoodSlantX = 62, SpoilerX = 16, SpoilerY = 19, BlowerX = 49,
		PhysicsWheelRadius = 1.45,
	},
	Euro_GT = {
		LeftX = 16, RightX = 64, DeckY = 18, BottomY = 26,
		RearAxleX = 25.5, FrontAxleX = 54.5, WheelR = 5.2,
		CabLeftX = 24, CabRightX = 48, RoofY = 11.5,
		HoodSlantX = 59, SpoilerX = 18.2, SpoilerY = 18, BlowerX = 53,
		PhysicsWheelRadius = 1.52,
	},
	Porsche911 = {
		LeftX = 15.5, RightX = 65, DeckY = 18.5, BottomY = 26,
		RearAxleX = 25, FrontAxleX = 55, WheelR = 5.2,
		CabLeftX = 23, CabRightX = 50, RoofY = 11.8,
		HoodSlantX = 57, SpoilerX = 18, SpoilerY = 18.5, BlowerX = 28,
		PhysicsWheelRadius = 1.52,
	},
}

---------------------------------------------------------------------
-- PIXEL WHEEL BUILDER (Crisp Octagon Rubber + Rim + Caliper + Spokes + Lettering)
---------------------------------------------------------------------
local function buildPixelWheel(
	parent: Instance,
	axleX: number,
	radiusPx: number,
	rimColor: Color3,
	letterColor: Color3?,
	isThickSlick: boolean,
	name: string,
	caliperSide: number?, -- -1 (rear-facing caliper on front wheel) | +1 (front-facing caliper on rear wheel) | nil
	caliperColor: Color3?,
	hubColor: Color3?
): { Frame }
	local diam = radiusPx * 2
	local wheelContainer = Instance.new("Frame")
	wheelContainer.Name = name
	wheelContainer.BackgroundTransparency = 1
	wheelContainer.BorderSizePixel = 0
	wheelContainer.AnchorPoint = Vector2.new(0.5, 0.5)
	wheelContainer.Position = UDim2.fromScale(axleX / GRID_W, (GROUND_Y - radiusPx) / GRID_H)
	wheelContainer.Size = UDim2.fromScale(diam / GRID_W, diam / GRID_H)
	wheelContainer.ZIndex = 12
	wheelContainer.Parent = parent

	-- Subtle non-rotating outer pixel outline ring + caliper peek
	local function wRect(p: Instance, s: number, wFrac: number, hFrac: number, col: Color3, z: number, ox: number?, oy: number?)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = col
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5 + (ox or 0), 0.5 + (oy or 0))
		f.Size = UDim2.fromScale(wFrac * s, hFrac * s)
		f.ZIndex = z
		f.Parent = p
		return f
	end

	-- Spinning tire & rim outer barrel group
	local spinner = Instance.new("Frame")
	spinner.Name = "Spin"
	spinner.BackgroundTransparency = 1
	spinner.BorderSizePixel = 0
	spinner.AnchorPoint = Vector2.new(0.5, 0.5)
	spinner.Position = UDim2.fromScale(0.5, 0.5)
	spinner.Size = UDim2.fromScale(1, 1)
	spinner.ZIndex = 13
	spinner.Parent = wheelContainer

	-- Crisp 1px pixel octagon outline
	wRect(spinner, 1.06, 0.58, 1.0, OUTLINE_COL, 13)
	wRect(spinner, 1.06, 1.0, 0.58, OUTLINE_COL, 13)
	wRect(spinner, 1.06, 0.84, 0.84, OUTLINE_COL, 13)

	-- Dark rubber tire octagon
	local tireCol = Color3.fromRGB(28, 31, 38)
	local tireHi = Color3.fromRGB(44, 48, 58)
	wRect(spinner, 0.96, 0.56, 1.0, tireCol, 14)
	wRect(spinner, 0.96, 1.0, 0.56, tireCol, 14)
	wRect(spinner, 0.96, 0.84, 0.84, tireCol, 14)

	-- Sidewall rubber contour ring
	wRect(spinner, 0.82, 0.58, 0.92, tireHi, 15)
	wRect(spinner, 0.82, 0.92, 0.58, tireHi, 15)
	wRect(spinner, 0.74, 0.86, 0.86, tireCol, 16)

	-- Optional Race Tire Lettering (4 high-contrast rotating sidewall arcs!)
	if letterColor then
		wRect(spinner, 1.0, 0.28, 0.09, letterColor, 17, 0, -0.36)
		wRect(spinner, 1.0, 0.28, 0.09, letterColor, 17, 0, 0.36)
		wRect(spinner, 1.0, 0.09, 0.28, letterColor, 17, -0.36, 0)
		wRect(spinner, 1.0, 0.09, 0.28, letterColor, 17, 0.36, 0)
	end

	-- Rim diameter is smaller relative to sidewall on tall drag slicks (authentic meaty slick look!)
	local rimScale = if isThickSlick then 0.52 else (if caliperSide ~= nil then 0.68 else 0.64)
	local rimHi = shade(rimColor, 42)
	local rimLo = shade(rimColor, -45)

	-- Rim outer barrel
	wRect(spinner, rimScale, 0.60, 1.0, rimLo, 18)
	wRect(spinner, rimScale, 1.0, 0.60, rimLo, 18)
	wRect(spinner, rimScale, 0.86, 0.86, rimColor, 19)

	-- Dark inner drum / vented brake rotor backing
	wRect(spinner, rimScale * (if caliperSide ~= nil then 0.84 else 0.78), 0.82, 0.82, Color3.fromRGB(20, 23, 30), 20)

	-- Optional non-rotating Performance Red Brake Caliper behind the spinning spokes!
	if caliperSide ~= nil then
		local caliperLayer = Instance.new("Frame")
		caliperLayer.Name = "BrakeCaliper"
		caliperLayer.BackgroundTransparency = 1
		caliperLayer.BorderSizePixel = 0
		caliperLayer.AnchorPoint = Vector2.new(0.5, 0.5)
		caliperLayer.Position = UDim2.fromScale(0.5, 0.5)
		caliperLayer.Size = UDim2.fromScale(1, 1)
		caliperLayer.ZIndex = 14
		caliperLayer.Parent = wheelContainer
		-- Steel rotor disc sheen + vivid performance brake caliper (Red on Euro_GT, PCCB Yellow on Porsche911!)
		local calMain = caliperColor or Color3.fromRGB(224, 28, 36)
		local calHi = shade(calMain, 48)
		wRect(caliperLayer, rimScale * 0.70, 0.74, 0.74, Color3.fromRGB(54, 60, 72), 1)
		wRect(caliperLayer, rimScale * 0.48, 0.34, 0.76, calMain, 2, caliperSide * 0.17, -0.02)
		wRect(caliperLayer, rimScale * 0.34, 0.18, 0.46, calHi, 3, caliperSide * 0.18, -0.04)
	end

	-- Rotating spokes & center lug hub (in front of brake caliper!)
	local spokeSpinner = Instance.new("Frame")
	spokeSpinner.Name = "SpokeSpin"
	spokeSpinner.BackgroundTransparency = 1
	spokeSpinner.BorderSizePixel = 0
	spokeSpinner.AnchorPoint = Vector2.new(0.5, 0.5)
	spokeSpinner.Position = UDim2.fromScale(0.5, 0.5)
	spokeSpinner.Size = UDim2.fromScale(1, 1)
	spokeSpinner.ZIndex = 15
	spokeSpinner.Parent = wheelContainer

	-- Rotating high-contrast multi-spoke alloy pattern
	local spokeThick = if caliperSide ~= nil then 0.13 else 0.16
	wRect(spokeSpinner, rimScale * 0.86, 0.94, spokeThick, rimHi, 21)
	wRect(spokeSpinner, rimScale * 0.86, spokeThick, 0.94, rimHi, 21)
	if caliperSide ~= nil then
		-- Crisp motorsport multi-spoke tips leaving rotor & red caliper clearly visible
		wRect(spokeSpinner, rimScale * 0.62, 0.18, 0.18, rimColor, 21, 0.18, 0.18)
		wRect(spokeSpinner, rimScale * 0.62, 0.18, 0.18, rimColor, 21, -0.18, -0.18)
		wRect(spokeSpinner, rimScale * 0.62, 0.18, 0.18, rimColor, 21, 0.18, -0.18)
		wRect(spokeSpinner, rimScale * 0.62, 0.18, 0.18, rimColor, 21, -0.18, 0.18)
	else
		-- Secondary diagonal pixel accents
		wRect(spokeSpinner, rimScale * 0.56, 0.22, 0.22, rimColor, 21, 0.14, 0.14)
		wRect(spokeSpinner, rimScale * 0.56, 0.22, 0.22, rimColor, 21, -0.14, -0.14)
		wRect(spokeSpinner, rimScale * 0.56, 0.22, 0.22, rimColor, 21, 0.14, -0.14)
		wRect(spokeSpinner, rimScale * 0.56, 0.22, 0.22, rimColor, 21, -0.14, 0.14)
	end

	-- Center lug hub cap (custom accent on Euro_GT / Porsche911!)
	local capCol = hubColor or (if caliperSide ~= nil then Color3.fromRGB(48, 132, 232) else CHROME_HI)
	wRect(spokeSpinner, rimScale * 0.34, 1.0, 1.0, OUTLINE_COL, 22)
	wRect(spokeSpinner, rimScale * 0.20, 1.0, 1.0, capCol, 23)

	return { spinner, spokeSpinner }
end

---------------------------------------------------------------------
-- PUBLIC BUILDER
---------------------------------------------------------------------
function PixelCar2D.Build(config: CarVisualConfig, parent: Instance): CarSprite2D
	local carDef = GameConfig.GetCarById(config.CarId)
	local style = carDef.Style or "Coupe"
	local spec = STYLE_SPECS[style] or STYLE_SPECS.Coupe

	local paintMid = rgb(config.Paint, rgb(carDef.DefaultColor, Color3.fromRGB(225, 55, 55)))
	local paintHi = shade(paintMid, 44)
	local paintLo = shade(paintMid, -44)
	local rimColor = rgb(config.RimColor, Color3.fromRGB(210, 215, 222))
	local rideHeight = math.clamp(config.RideHeight or 0, -0.75, 0.55)
	local livery = config.Livery or "none"
	local spoiler = config.Spoiler or "none"
	local turboVisual = config.TurboVisual or "None"
	local tireVisual = config.TireVisual or "Street"
	local flameScale = math.clamp(config.ExhaustFlameScale or 1.0, 0.9, 2.1)
	local letterCol = LETTERING_COLORS[config.TireLettering or "none"]

	-- Outer car container (sized by caller to control exact screen scale!)
	local root = Instance.new("Frame")
	root.Name = "Car2D_" .. carDef.Id
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.ClipsDescendants = false
	root.Parent = parent

	-- Ground Contact Shadow (anchored at GROUND_Y, never tilts with BodyPivot)
	local bodyLen = spec.RightX - spec.LeftX
	pxFrame(root, spec.LeftX - 1, GROUND_Y - 1, bodyLen + 2, 2.2, Color3.fromRGB(8, 10, 15), 1, 0.38, "GroundShadow")
	pxFrame(root, spec.LeftX + 2, GROUND_Y, bodyLen - 4, 1.8, Color3.fromRGB(5, 7, 12), 1, 0.52, "GroundShadowCore")

	-- Underglow Neon Pool on Asphalt (anchored to ground!)
	local underglowPool: Frame? = nil
	local underglowPoolCore: Frame? = nil
	if config.UnderglowEnabled then
		local ugCol = rgb(config.UnderglowColor, Color3.fromRGB(45, 225, 255))
		underglowPool = pxFrame(root, spec.LeftX + 2, GROUND_Y - 1.2, bodyLen - 4, 3.6, ugCol, 1, 0.55, "UnderglowPool")
		underglowPoolCore = pxFrame(root, spec.LeftX + 7, GROUND_Y - 0.5, bodyLen - 14, 2.0, shade(ugCol, 65), 1, 0.35, "UnderglowCore")
	end

	-- BodyPivot rotates around Rear Axle for authentic drag launch squat / wheelie!
	local pivotAnchorX = spec.RearAxleX / GRID_W
	local pivotAnchorY = (GROUND_Y - spec.WheelR) / GRID_H
	-- Convert RideHeight (-0.75..0.55) to virtual pixels (-1.6px slammed .. +1.2px lifted)
	local stanceOffsetPx = -rideHeight * 2.1

	local bodyPivot = Instance.new("Frame")
	bodyPivot.Name = "BodyPivot"
	bodyPivot.BackgroundTransparency = 1
	bodyPivot.BorderSizePixel = 0
	bodyPivot.AnchorPoint = Vector2.new(pivotAnchorX, pivotAnchorY)
	bodyPivot.Position = UDim2.fromScale(pivotAnchorX, pivotAnchorY + (stanceOffsetPx / GRID_H))
	bodyPivot.Size = UDim2.fromScale(1, 1)
	bodyPivot.ZIndex = 2
	bodyPivot.Parent = root

	local L = spec.LeftX
	local R = spec.RightX
	local deckY = spec.DeckY
	local botY = spec.BottomY
	local lowerH = botY - deckY

	-----------------------------------------------------------------
	-- 1. MAIN CHASSIS SILHOUETTE + 3-TONE PIXEL SHADING
	-----------------------------------------------------------------
	-- Primary lower body
	addBodyBlock(bodyPivot, L, deckY, R - L, lowerH, paintMid, 4)

	-- Slanted aerodynamic nose step
	if spec.HoodSlantX < R then
		local noseW = R - spec.HoodSlantX
		-- Carve top corner slightly by using lower height nose extension
		addBodyBlock(bodyPivot, spec.HoodSlantX, deckY + 1, noseW + 1, lowerH - 1, paintMid, 4)
	end

	-- Top body shoulder highlight (1px bright specular strip!)
	pxFrame(bodyPivot, L + 1, deckY, (spec.HoodSlantX - L) - 1, 1, paintHi, 5, 0, "DeckHi")
	-- Lower body shadow band
	pxFrame(bodyPivot, L + 1, botY - 2, R - L - 2, 1.2, paintLo, 5, 0, "LowerShade")
	-- Rocker side skirt trim
	pxFrame(bodyPivot, L, botY - 1, R - L, 1.2, DARK_TRIM, 6, 0, "Rocker")

	-- Front & Rear Bumpers + Front Chin Splitter
	addBodyBlock(bodyPivot, R - 1, deckY + 3, 2, lowerH - 3, DARK_TRIM, 5)
	addBodyBlock(bodyPivot, R, botY - 1, 2, 1.3, Color3.fromRGB(20, 22, 28), 6) -- Front lip
	addBodyBlock(bodyPivot, L - 1, deckY + 3, 2, lowerH - 3, DARK_TRIM, 5)

	-- Underglow neon bar mounted underneath rocker
	if config.UnderglowEnabled then
		local ugCol = rgb(config.UnderglowColor, Color3.fromRGB(45, 225, 255))
		pxFrame(bodyPivot, spec.RearAxleX + 5, botY + 0.1, (spec.FrontAxleX - spec.RearAxleX) - 10, 0.9, ugCol, 7, 0, "UnderglowTube")
	end

	-----------------------------------------------------------------
	-- 2. STYLE-SPECIFIC CABIN, WINDOWS & SIGNATURE BODY DETAILS
	-----------------------------------------------------------------
	local cabL = spec.CabLeftX
	local cabR = spec.CabRightX
	local roofY = spec.RoofY
	local cabH = deckY - roofY
	local roofCol = if (livery == "two_tone" or livery == "tokyo_drift") then DARK_TRIM else paintMid
	local roofHi = if (livery == "two_tone" or livery == "tokyo_drift") then Color3.fromRGB(58, 64, 78) else paintHi

	if style == "Roadster" then
		-- Open-top convertible cockpit: angled pixel windshield, red bucket seat, chrome roll hoops!
		pxFrame(bodyPivot, cabL + 1, deckY - 1, cabR - cabL - 1, 1.5, DARK_TRIM, 5)
		-- Red racing bucket seat backrest & headrest
		addBodyBlock(bodyPivot, cabL + 3, deckY - 4, 4, 4, Color3.fromRGB(178, 36, 44), 5)
		pxFrame(bodyPivot, cabL + 4, deckY - 4, 2, 1, Color3.fromRGB(220, 68, 72), 6)
		-- Chrome roll hoop behind seat
		addBodyBlock(bodyPivot, cabL + 1, deckY - 4.5, 1.4, 4.5, CHROME_MID, 5)
		pxFrame(bodyPivot, cabL + 1, deckY - 4.5, 1.4, 1, CHROME_HI, 6)
		-- Raked pixel windshield steps
		for s = 0, 3 do
			addBodyBlock(bodyPivot, cabR - 2 - s * 0.7, deckY - 1 - s, 1.8, 1.2, DARK_TRIM, 6)
			pxFrame(bodyPivot, cabR - 1.6 - s * 0.7, deckY - 1 - s, 1.0, 1.0, GLASS_GLARE, 7)
		end
	elseif style == "Porsche911" then
		-- Iconic 911 teardrop sloping fastback roof curve + grey-tinted curved greenhouse!
		-- Smooth multi-step rear fastback slope descending into rear engine deck
		addBodyBlock(bodyPivot, cabL - 3.5, deckY - 1.6, cabR - cabL + 4.5, 2.2, roofCol, 4)
		addBodyBlock(bodyPivot, cabL + 1.0, roofY + 3.2, cabR - cabL - 3.2, 3.6, roofCol, 4)
		addBodyBlock(bodyPivot, cabL + 5.5, roofY + 1.4, cabR - cabL - 10.5, 3.4, roofCol, 4)
		addBodyBlock(bodyPivot, cabL + 10.0, roofY, 12.0, 2.6, roofCol, 4)
		pxFrame(bodyPivot, cabL + 10.8, roofY, 10.4, 0.9, roofHi, 5)
		pxFrame(bodyPivot, cabL + 6.2, roofY + 1.4, 5.0, 0.8, roofHi, 5)

		-- Curved Porsche 911 side window silhouette (tapered teardrop rear quarter glass + side door window + raked windshield)
		local pGlassDark = Color3.fromRGB(56, 62, 74)
		local pGlassMid = Color3.fromRGB(108, 114, 126)
		local pGlassHi = Color3.fromRGB(168, 174, 188)
		pxFrame(bodyPivot, cabL + 3.8, roofY + 4.0, 18.6, 2.6, pGlassDark, 6)
		pxFrame(bodyPivot, cabL + 7.2, roofY + 2.2, 13.8, 4.2, pGlassDark, 6)
		pxFrame(bodyPivot, cabL + 10.4, roofY + 1.3, 9.6, 4.8, pGlassMid, 6)
		pxFrame(bodyPivot, cabL + 5.2, roofY + 4.2, 15.8, 2.0, pGlassMid, 6)
		-- Raked front windshield strip
		pxFrame(bodyPivot, cabR - 4.8, roofY + 1.4, 2.2, 1.4, pGlassHi, 7)
		pxFrame(bodyPivot, cabR - 3.4, roofY + 2.8, 2.6, 1.6, pGlassHi, 7)
		pxFrame(bodyPivot, cabR - 2.0, roofY + 4.2, 2.6, 1.8, pGlassMid, 7)
		-- Diagonal glass highlight reflection & crisp B-pillar divider
		pxFrame(bodyPivot, cabL + 12.2, roofY + 1.8, 4.2, 0.9, pGlassHi, 7)
		pxFrame(bodyPivot, cabL + 11.4, roofY + 3.0, 1.5, 3.6, OUTLINE_COL, 7, 0, "BPillar911")
		pxFrame(bodyPivot, cabR - 5.2, roofY + 1.6, 1.4, 4.8, OUTLINE_COL, 7, 0, "APillar911")
	else
		-- Stepped pixel-art fastback / roofline silhouette
		local topInsetL = if style == "Hatch" or style == "Wagon" or style == "Truck" then 1 else 4
		local topInsetR = if style == "Truck" then 2 else 5
		-- Lower greenhouse base
		addBodyBlock(bodyPivot, cabL, roofY + 2, cabR - cabL, cabH - 1, roofCol, 4)
		-- Upper tapered roof cap
		addBodyBlock(bodyPivot, cabL + topInsetL, roofY, (cabR - cabL) - topInsetL - topInsetR, cabH + 1, roofCol, 4)
		-- Roof highlight pixel strip
		pxFrame(bodyPivot, cabL + topInsetL + 1, roofY, (cabR - cabL) - topInsetL - topInsetR - 2, 1, roofHi, 5)

		-- Crisp pixel side windows with diagonal pixel glare!
		local winL = cabL + math.max(2, topInsetL)
		local winR = cabR - math.max(2, topInsetR) + 1
		local winW = math.max(6, winR - winL)
		local winY = roofY + 1.5
		local winH = math.max(3, cabH - 2)
		pxFrame(bodyPivot, winL, winY, winW, winH, GLASS_DARK, 6, 0, "WindowBase")
		pxFrame(bodyPivot, winL + 1, winY, winW - 2, winH - 1, GLASS_MID, 6, 0, "WindowMid")
		-- Diagonal glass reflection streaks
		pxFrame(bodyPivot, winL + 2, winY + 0.5, 2, 1, GLASS_GLARE, 7)
		pxFrame(bodyPivot, winL + 1, winY + 1.5, 2, 1, GLASS_GLARE, 7)
		pxFrame(bodyPivot, winR - 5, winY + 0.5, 2.5, 1, GLASS_GLARE, 7)
		pxFrame(bodyPivot, winR - 6, winY + 1.5, 2, 1, GLASS_GLARE, 7)
		-- B-pillar window divider
		local pillarX = if style == "Wagon" then (cabL + math.floor((cabR - cabL) * 0.58)) else (cabL + math.floor((cabR - cabL) * 0.48))
		pxFrame(bodyPivot, pillarX, winY - 0.5, 1.4, winH + 1, DARK_TRIM, 7, 0, "BPillar")
		if style == "Wagon" then
			-- Extra C-pillar + chrome roof rails!
			pxFrame(bodyPivot, cabL + 7, winY - 0.5, 1.2, winH + 1, DARK_TRIM, 7)
			pxFrame(bodyPivot, cabL + 2, roofY - 1.2, (cabR - cabL) - 8, 0.9, CHROME_MID, 7)
			pxFrame(bodyPivot, cabL + 4, roofY - 0.6, 1, 0.9, DARK_TRIM, 7)
			pxFrame(bodyPivot, cabR - 8, roofY - 0.6, 1, 0.9, DARK_TRIM, 7)
		end
	end

	-- Extra signature details per style
	if style == "Truck" then
		-- Recessed pickup bed & rollbar behind cab
		pxFrame(bodyPivot, L + 1, deckY - 0.8, cabL - L - 1, 1.2, paintHi, 5)
		pxFrame(bodyPivot, L + 2, deckY + 0.3, cabL - L - 3, 1.2, Color3.fromRGB(36, 40, 48), 5)
		addBodyBlock(bodyPivot, cabL - 3, roofY + 1, 1.5, deckY - roofY - 1, DARK_TRIM, 5)
		addBodyBlock(bodyPivot, cabL - 6, roofY + 3, 3.5, 1.4, DARK_TRIM, 5)
	elseif style == "Supercar" then
		-- Side aero air intake duct + rear engine louver vents!
		pxFrame(bodyPivot, cabL + 1, deckY + 1.5, 5, 3.2, OUTLINE_COL, 7)
		pxFrame(bodyPivot, cabL + 2, deckY + 2, 3, 2, Color3.fromRGB(48, 52, 64), 7)
		for lv = 0, 2 do
			pxFrame(bodyPivot, L + 3 + lv * 2.2, deckY - 0.6, 1.5, 0.8, DARK_TRIM, 7)
		end
	elseif style == "JDM_Widebody" then
		-- Bolt-on widebody fender arches with bright pixel rivets + deep front splitter + rear diffuser!
		for _, fx in ipairs({ spec.RearAxleX, spec.FrontAxleX }) do
			addBodyBlock(bodyPivot, fx - 6.5, deckY + 1.5, 13, 4.5, paintLo, 6)
			pxFrame(bodyPivot, fx - 5.5, deckY + 2, 11, 1, paintHi, 7)
			-- Fender rivet dots
			for rx = -4, 4, 4 do
				pxFrame(bodyPivot, fx + rx, deckY + 2.2, 0.8, 0.8, OUTLINE_COL, 8)
			end
		end
		addBodyBlock(bodyPivot, R, botY - 0.8, 3.5, 1.1, CARBON_DARK, 7) -- Extended carbon splitter
		addBodyBlock(bodyPivot, L - 2, botY - 2, 2.5, 2.2, CARBON_DARK, 7) -- Rear diffuser
	elseif style == "ProMod" then
		-- Extended funny-car drag nose cone, zoomie pipes, twin parachutes, & long wheelie bars!
		addBodyBlock(bodyPivot, R - 2, deckY + 2, 5, lowerH - 2, paintMid, 4)
		pxFrame(bodyPivot, R - 2, deckY + 2, 4, 1, paintHi, 5)
		addBodyBlock(bodyPivot, R + 1, botY - 0.9, 3, 1.1, CARBON_DARK, 7)
		-- Chrome side zoomie exhaust pipes
		for zp = 0, 3 do
			addBodyBlock(bodyPivot, spec.FrontAxleX - 10 + zp * 1.8, deckY + 3.5, 1.3, 2.2, CHROME_MID, 8)
			pxFrame(bodyPivot, spec.FrontAxleX - 10 + zp * 1.8, deckY + 3.5, 1.3, 0.8, CHROME_HI, 9)
		end
		-- Built-in red drag parachute pack + chrome wheelie bars with caster wheel
		addBodyBlock(bodyPivot, L - 3.5, deckY + 1.5, 3, 3, Color3.fromRGB(228, 48, 54), 7)
		pxFrame(bodyPivot, L - 3, deckY + 2, 2, 0.9, Color3.fromRGB(255, 120, 120), 8)
		addBodyBlock(bodyPivot, L - 11, botY - 1.5, 10, 0.9, CHROME_MID, 6)
		addBodyBlock(bodyPivot, L - 10, botY - 3.5, 9, 0.8, CHROME_LO, 6)
		addBodyBlock(bodyPivot, L - 12.2, botY - 2.2, 2.0, 2.0, DARK_TRIM, 7)
	elseif style == "Euro_GT" then
		-- E46 M3 GTR widebody touring-car silhouette: sleek sloped pillars, smooth flared arches,
		-- M3 side fender gill, painted front air dam + dark cooling duct, race side skirts, and amber corner!
		addBodyBlock(bodyPivot, cabL - 2.0, deckY - 1.8, 3.0, 2.0, roofCol, 4) -- Sloped C-pillar fastback base
		addBodyBlock(bodyPivot, cabR - 1.0, deckY - 1.6, 2.6, 1.8, roofCol, 4) -- Raked A-pillar base
		for _, fx in ipairs({ spec.RearAxleX, spec.FrontAxleX }) do
			pxFrame(bodyPivot, fx - 6.2, deckY + 1.4, 12.4, 1.0, paintHi, 6)
		end
		-- Signature E46 M3 side fender gill / vent behind front wheel
		pxFrame(bodyPivot, spec.FrontAxleX - 8.4, deckY + 2.0, 3.0, 1.3, OUTLINE_COL, 8, 0, "FenderVent")
		pxFrame(bodyPivot, spec.FrontAxleX - 7.9, deckY + 2.4, 2.0, 0.5, CHROME_MID, 9)
		-- Sculpted painted motorsport front bumper air dam & recessed cooling duct + thin carbon splitter
		addBodyBlock(bodyPivot, R - 1.2, deckY + 3.6, 2.6, lowerH - 3.6, paintLo, 6)
		pxFrame(bodyPivot, R - 0.5, deckY + 4.4, 1.6, 1.8, OUTLINE_COL, 7)
		addBodyBlock(bodyPivot, R - 0.4, botY - 0.9, 3.0, 1.0, CARBON_DARK, 7)
		-- Sleek lower dark rocker side skirt + subtle side-exit exhaust port ahead of rear wheel
		pxFrame(bodyPivot, spec.RearAxleX + 5.6, botY - 1.4, (spec.FrontAxleX - spec.RearAxleX) - 11.2, 1.4, CARBON_DARK, 7)
		pxFrame(bodyPivot, spec.RearAxleX + 6.4, botY - 1.1, 2.2, 0.8, CHROME_LO, 8)
		pxFrame(bodyPivot, spec.RearAxleX + 6.7, botY - 1.0, 1.6, 0.45, CHROME_HI, 9)
		-- Rear GTR lower valance
		addBodyBlock(bodyPivot, L - 1.2, botY - 1.8, 2.0, 1.8, CARBON_DARK, 6)
		-- Subtle amber corner indicator beside front headlight
		pxFrame(bodyPivot, R - 3.0, deckY + 1.7, 1.0, 1.4, Color3.fromRGB(235, 148, 36), 8)
	elseif style == "Porsche911" then
		-- Speed Yellow Widebody 911 GT2 RS signature aero & styling details!
		-- Sculpted widebody front & rear fender arches
		for _, fx in ipairs({ spec.RearAxleX, spec.FrontAxleX }) do
			addBodyBlock(bodyPivot, fx - 6.6, deckY + 1.1, 13.2, 4.4, paintMid, 5)
			pxFrame(bodyPivot, fx - 5.8, deckY + 1.2, 11.6, 1.0, paintHi, 6)
			pxFrame(bodyPivot, fx - 6.2, deckY + 0.6, 12.4, 0.6, paintLo, 6)
		end
		-- Signature angled black carbon rear brake/intercooler air intake duct ahead of rear wheel!
		addBodyBlock(bodyPivot, spec.RearAxleX + 5.6, deckY + 3.1, 3.2, 3.8, CARBON_DARK, 8)
		pxFrame(bodyPivot, spec.RearAxleX + 6.4, deckY + 4.4, 3.0, 2.6, CARBON_DARK, 8)
		pxFrame(bodyPivot, spec.RearAxleX + 6.2, deckY + 3.5, 1.6, 2.8, OUTLINE_COL, 9)
		-- Wide painted lower side skirt with crisp shadow bevel
		pxFrame(bodyPivot, spec.RearAxleX + 6.0, botY - 1.7, (spec.FrontAxleX - spec.RearAxleX) - 12.0, 1.4, paintMid, 7)
		pxFrame(bodyPivot, spec.RearAxleX + 6.0, botY - 0.8, (spec.FrontAxleX - spec.RearAxleX) - 12.0, 0.8, paintLo, 8)
		-- Rear bumper side air vent cutout behind rear wheel + low black carbon diffuser valance
		pxFrame(bodyPivot, L + 1.6, deckY + 3.8, 3.4, 1.9, OUTLINE_COL, 8)
		pxFrame(bodyPivot, L + 2.0, deckY + 4.1, 2.6, 1.2, CARBON_DARK, 9)
		addBodyBlock(bodyPivot, L - 0.8, botY - 1.5, 5.2, 1.6, CARBON_DARK, 7)
		-- Low sloping widebody front bumper nose with silver/white LED DRL bar, black intake, dive canard & carbon chin splitter!
		addBodyBlock(bodyPivot, R - 4.2, deckY + 2.4, 5.4, lowerH - 2.4, paintMid, 5)
		pxFrame(bodyPivot, R - 3.6, deckY + 2.4, 4.4, 0.9, paintHi, 6)
		-- Silver/white horizontal LED DRL light bar
		pxFrame(bodyPivot, R - 2.6, deckY + 3.5, 3.2, 1.1, Color3.fromRGB(224, 232, 244), 8)
		pxFrame(bodyPivot, R - 1.4, deckY + 3.5, 0.5, 1.1, DARK_TRIM, 9)
		-- Lower black carbon front bumper intake & side dive-plane canard
		pxFrame(bodyPivot, R - 1.4, deckY + 4.9, 2.4, 1.8, OUTLINE_COL, 8)
		pxFrame(bodyPivot, R - 4.4, deckY + 3.9, 1.0, 2.4, OUTLINE_COL, 8)
		pxFrame(bodyPivot, R - 3.6, deckY + 5.1, 2.2, 1.0, OUTLINE_COL, 8)
		-- Extended black carbon front chin splitter lip
		addBodyBlock(bodyPivot, R - 4.0, botY - 1.1, 6.8, 1.2, CARBON_DARK, 8)
		pxFrame(bodyPivot, R - 3.6, botY - 1.1, 6.0, 0.45, CARBON_LIGHT, 9)
	end

	-----------------------------------------------------------------
	-- 3. LIVERIES & GRAPHICS
	-----------------------------------------------------------------
	local stripeCol = Color3.fromRGB(246, 248, 255)
	if livery == "racing_stripes" then
		-- Bold top racing stripe accents + classic front fender hash stripes
		pxFrame(bodyPivot, L + 1, deckY + 0.5, R - L - 2, 1.1, stripeCol, 6)
		pxFrame(bodyPivot, spec.FrontAxleX - 4, deckY + 1.5, 1.2, 3.5, stripeCol, 7)
		pxFrame(bodyPivot, spec.FrontAxleX - 2, deckY + 1.5, 1.2, 3.5, stripeCol, 7)
	elseif livery == "side_bolt" then
		-- Vibrant gold & white side lightning bolt
		pxFrame(bodyPivot, L + 3, deckY + 3.2, R - L - 8, 1.6, Color3.fromRGB(255, 212, 48), 7)
		pxFrame(bodyPivot, spec.RearAxleX + 6, deckY + 2.0, 5, 1.4, stripeCol, 7)
		pxFrame(bodyPivot, spec.RearAxleX + 9, deckY + 3.4, 5, 1.4, stripeCol, 7)
		pxFrame(bodyPivot, spec.RearAxleX + 12, deckY + 4.8, 5, 1.2, Color3.fromRGB(255, 212, 48), 7)
	elseif livery == "two_tone" then
		-- JDM Panda lower two-tone split
		pxFrame(bodyPivot, L, deckY + 4.2, R - L, botY - (deckY + 4.2) - 0.8, Color3.fromRGB(242, 245, 250), 6)
		pxFrame(bodyPivot, L, deckY + 3.8, R - L, 0.8, DARK_TRIM, 7)
	elseif livery == "carbon_hood" then
		-- Dark checkered carbon-fiber hood panel
		local hoodStart = cabR - 1
		local hoodLen = math.max(6, R - hoodStart - 1)
		pxFrame(bodyPivot, hoodStart, deckY, hoodLen, 2.2, CARBON_DARK, 6)
		for ci = 0, math.floor(hoodLen / 2) - 1 do
			pxFrame(bodyPivot, hoodStart + ci * 2, deckY, 1, 1, CARBON_LIGHT, 7)
			pxFrame(bodyPivot, hoodStart + ci * 2 + 1, deckY + 1, 1, 1, CARBON_LIGHT, 7)
		end
	elseif livery == "apex_checker" then
		-- Racing checkered flag pattern across rear quarter
		for ci = 0, 5 do
			local cx = L + 2 + ci * 2.2
			local rowY = deckY + (if (ci % 2 == 0) then 1.5 else 3.3)
			pxFrame(bodyPivot, cx, rowY, 2.0, 1.7, stripeCol, 7)
			local rowY2 = deckY + (if (ci % 2 == 0) then 3.3 else 1.5)
			pxFrame(bodyPivot, cx, rowY2, 2.0, 1.7, OUTLINE_COL, 7)
		end
	elseif livery == "most_wanted" then
		-- Iconic Most Wanted Cobalt Blue sweeping diagonal flanks + blue front fender/rear quarter wrap
		-- (Silver roof, C-pillar, and razor diagonal silver side slashes remain crisp from the base paint!)
		local mwBlueMid = Color3.fromRGB(16, 74, 156)
		local mwBlueHi = Color3.fromRGB(38, 120, 216)
		local mwBlueLo = Color3.fromRGB(10, 44, 102)

		-- 1) Rear quarter & rear bumper solid cobalt blue wrap (behind rear wheel up to taillight)
		pxFrame(bodyPivot, L, deckY + 2.0, (spec.RearAxleX - L) - 1.0, lowerH - 3.0, mwBlueMid, 6)
		pxFrame(bodyPivot, L, deckY + 1.2, (spec.RearAxleX - L) - 2.0, 1.0, mwBlueHi, 6)
		pxFrame(bodyPivot, L, botY - 2.2, (spec.RearAxleX - L) + 0.5, 1.3, mwBlueLo, 6)

		-- 2) Front hood shoulder & front fender wrap (sweeping back over front wheel into upper door)
		local frontStart = spec.FrontAxleX - 7.5
		pxFrame(bodyPivot, frontStart, deckY + 0.8, (R - frontStart) - 0.5, 3.0, mwBlueMid, 6)
		pxFrame(bodyPivot, cabR + 1.5, deckY, (spec.HoodSlantX - cabR) - 1.5, 1.1, mwBlueHi, 6)
		pxFrame(bodyPivot, spec.FrontAxleX - 6.0, deckY + 3.4, 10.5, 2.2, mwBlueLo, 6)
		-- Upper tapered blue wedge reaching back along the beltline toward the rear quarter
		pxFrame(bodyPivot, spec.RearAxleX + 11.0, deckY + 1.0, (frontStart - (spec.RearAxleX + 11.0)) + 1.0, 2.0, mwBlueMid, 6)
		pxFrame(bodyPivot, spec.RearAxleX + 14.0, deckY + 1.0, (frontStart - (spec.RearAxleX + 14.0)) + 1.0, 0.8, mwBlueHi, 6)
		pxFrame(bodyPivot, spec.RearAxleX + 15.0, deckY + 2.8, (frontStart - (spec.RearAxleX + 15.0)) + 1.0, 1.2, mwBlueMid, 6)

		-- 3) Iconic sweeping diagonal blue flank blade #1 (high-rear quarter down to mid-lower door!)
		local midSpan = (spec.FrontAxleX - spec.RearAxleX)
		for step = 0, 5 do
			local frac = step / 5
			local sx = (spec.RearAxleX - 3.5) + frac * (midSpan * 0.52)
			local sy = (deckY + 0.9) + frac * 4.2
			local sw = 4.6 - frac * 0.4
			pxFrame(bodyPivot, sx, sy, sw, 1.5, if step <= 1 then mwBlueHi else mwBlueMid, 6)
		end

		-- 4) Parallel lower diagonal blue blade #2 (separated by a crisp silver slash!)
		for step = 0, 5 do
			local frac = step / 5
			local sx = (spec.RearAxleX + 3.0) + frac * (midSpan * 0.44)
			local sy = (deckY + 2.5) + frac * 4.0
			local sw = 4.4
			pxFrame(bodyPivot, sx, sy, sw, 1.6, if step >= 4 then mwBlueLo else mwBlueMid, 6)
		end

		-- 5) Bold cobalt blue lower rocker cutout mid-door (signature Most Wanted sill accent)
		pxFrame(bodyPivot, spec.RearAxleX + midSpan * 0.44, botY - 2.0, 3.8, 1.3, mwBlueMid, 7)
		pxFrame(bodyPivot, spec.RearAxleX + midSpan * 0.52, botY - 2.2, 4.4, 1.5, mwBlueLo, 6)
	elseif livery == "furious_tribal" then
		-- Fast & Furious Brian's Eclipse GSX '95: electric teal/cobalt tribal graphic + dark roof scoop & hood vent!
		local tealHi = Color3.fromRGB(48, 222, 232)
		local tealMid = Color3.fromRGB(22, 146, 206)
		local tealLo = Color3.fromRGB(16, 62, 138)
		local midSpan = (spec.FrontAxleX - spec.RearAxleX)
		-- Carbon roof scoop & hood cutout
		addBodyBlock(bodyPivot, cabL + 9.0, roofY - 1.3, 4.2, 1.4, DARK_TRIM, 7)
		pxFrame(bodyPivot, cabR + 2.5, deckY + 0.2, 5.5, 1.2, CARBON_DARK, 7)
		-- Sweeping electric-blue/teal tribal lightning bolt along the flank
		pxFrame(bodyPivot, spec.RearAxleX - 5.0, deckY + 2.2, 7.5, 1.6, tealLo, 6)
		pxFrame(bodyPivot, spec.RearAxleX + 0.5, deckY + 3.2, midSpan * 0.42, 1.8, tealMid, 6)
		pxFrame(bodyPivot, spec.RearAxleX + 4.5, deckY + 1.8, midSpan * 0.48, 1.4, tealHi, 7)
		pxFrame(bodyPivot, spec.RearAxleX + 10.0, deckY + 3.8, midSpan * 0.44, 1.5, tealLo, 6)
		pxFrame(bodyPivot, spec.FrontAxleX - 7.5, deckY + 2.4, 9.0, 1.3, tealMid, 7)
		pxFrame(bodyPivot, spec.FrontAxleX - 3.0, deckY + 1.6, 7.5, 1.0, tealHi, 7)
		-- Lower silver rocker graphic accent
		pxFrame(bodyPivot, spec.RearAxleX + 7.0, botY - 2.0, midSpan * 0.56, 1.0, Color3.fromRGB(228, 234, 242), 7)
	elseif livery == "bayside_stripes" then
		-- 2 Fast 2 Furious R34 GT-R: iconic Bayside Blue hood/roof stripes + triple parallel side speed bars!
		local bayHi = Color3.fromRGB(42, 146, 255)
		local bayMid = Color3.fromRGB(18, 92, 224)
		local bayLo = Color3.fromRGB(10, 56, 165)
		-- Hood & roof blue twin-stripe top edge
		pxFrame(bodyPivot, cabL + 5.0, roofY, (cabR - cabL) - 10.0, 1.0, bayHi, 6)
		pxFrame(bodyPivot, cabR + 1.0, deckY, (spec.HoodSlantX - cabR) - 1.0, 1.2, bayHi, 6)
		-- Triple parallel blue side speed bars across lower flank with staggered front geometric ticks!
		local barStart = L + 1.5
		local barLen = (spec.FrontAxleX - barStart) - 4.5
		pxFrame(bodyPivot, barStart, deckY + 3.6, barLen + 3.0, 1.1, bayHi, 6)
		pxFrame(bodyPivot, barStart + 2.0, deckY + 5.0, barLen, 1.0, bayMid, 6)
		pxFrame(bodyPivot, barStart + 4.0, deckY + 6.3, barLen - 2.5, 0.9, bayLo, 6)
		-- Iconic stepped blue blocks behind front wheel & on rear quarter
		pxFrame(bodyPivot, spec.FrontAxleX - 7.2, deckY + 2.2, 4.2, 1.2, bayHi, 7)
		pxFrame(bodyPivot, spec.FrontAxleX - 4.8, deckY + 3.6, 5.2, 1.1, bayMid, 7)
		pxFrame(bodyPivot, L + 1.0, deckY + 2.4, 5.0, 1.2, bayMid, 7)
	elseif livery == "tokyo_drift" then
		-- Tokyo Drift Han's Fortune RX-7: sleek jet-black upper swoop carving an unmistakable orange & black flank!
		local jetDark = Color3.fromRGB(22, 24, 30)
		local jetHi = Color3.fromRGB(48, 52, 64)
		local midSpan = (spec.FrontAxleX - spec.RearAxleX)
		-- Black hood & upper front shoulder
		pxFrame(bodyPivot, cabR - 0.5, deckY, (R - cabR) - 1.0, 2.2, jetDark, 6)
		pxFrame(bodyPivot, cabR + 1.0, deckY, (spec.HoodSlantX - cabR) - 2.0, 0.8, jetHi, 7)
		-- Signature black swooping curve down across the rear quarter & upper door!
		pxFrame(bodyPivot, L, deckY, (spec.RearAxleX - L) + 5.0, 2.4, jetDark, 6)
		pxFrame(bodyPivot, spec.RearAxleX + 2.0, deckY + 0.8, midSpan * 0.55, 2.5, jetDark, 6)
		pxFrame(bodyPivot, spec.RearAxleX + 6.5, deckY + 2.6, midSpan * 0.36, 2.0, jetDark, 6)
		pxFrame(bodyPivot, spec.RearAxleX + 10.5, deckY + 4.2, midSpan * 0.24, 1.6, jetDark, 6)
		-- Gloss lower black side skirt blade
		pxFrame(bodyPivot, spec.RearAxleX + 5.0, botY - 1.5, midSpan - 10.0, 1.4, jetDark, 7)
	elseif livery == "hyper_tangerine" then
		-- Koenigsegg Jesko Absolut Carbon & Tangerine: exposed carbon weave + razor-thin bright tangerine aero stripes!
		local tangHi = Color3.fromRGB(255, 148, 42)
		local tangMid = Color3.fromRGB(242, 92, 22)
		-- Subtle carbon weave sheen across upper body
		for ci = 0, 12 do
			pxFrame(bodyPivot, L + 3 + ci * 3.2, deckY + 0.5, 1.4, 1.0, CARBON_LIGHT, 6)
		end
		-- Razor-thin tangerine aero stripe along roofline, side blade, splitter & lower rocker!
		pxFrame(bodyPivot, cabL + 5.0, roofY, (cabR - cabL) - 10.0, 0.9, tangHi, 7)
		pxFrame(bodyPivot, L + 1.0, botY - 1.1, R - L - 1.0, 0.9, tangMid, 7)
		pxFrame(bodyPivot, R - 1.0, botY - 1.1, 3.2, 0.9, tangHi, 8)
		pxFrame(bodyPivot, cabL + 0.5, deckY + 1.4, 6.2, 0.9, tangHi, 8) -- Side intake tangerine blade
		-- Iconic Jesko Absolut twin rear vertical aero stabilizer fin!
		addBodyBlock(bodyPivot, L + 1.0, deckY - 3.4, 4.8, 3.4, CARBON_DARK, 7)
		pxFrame(bodyPivot, L + 1.2, deckY - 3.2, 4.2, 0.8, tangHi, 8)
	end

	-----------------------------------------------------------------
	-- 4. BODY DETAILS: DOOR SEAM, HANDLE, SIDE MIRROR, LIGHTS, EXHAUST
	-----------------------------------------------------------------
	-- Door seam & handle
	local doorLeft = spec.RearAxleX + 6
	local doorRight = spec.FrontAxleX - 6
	if doorRight > doorLeft + 4 then
		pxFrame(bodyPivot, doorLeft, deckY + 1, 0.7, lowerH - 2, paintLo, 7)
		pxFrame(bodyPivot, doorRight, deckY + 1, 0.7, lowerH - 2, paintLo, 7)
		pxFrame(bodyPivot, doorLeft + 2, deckY + 1.8, 2.6, 0.9, DARK_TRIM, 8) -- Door handle
	end
	-- Side mirror
	addBodyBlock(bodyPivot, cabR - 2, deckY - 1.5, 2.2, 1.5, paintLo, 8)

	-- Headlight lens + Night headlight beam cone
	local headX = if style == "ProMod" then (R + 1.5) elseif style == "Porsche911" then (R - 5.2) else (R - 2.2)
	if style == "Porsche911" then
		-- Iconic Porsche 911 raised tilted oval headlight bulge perched above the sloping hood!
		addBodyBlock(bodyPivot, R - 5.4, deckY - 0.8, 3.0, 2.6, OUTLINE_COL, 8)
		pxFrame(bodyPivot, R - 4.8, deckY - 0.4, 2.0, 2.0, Color3.fromRGB(165, 174, 192), 9, 0, "Headlight")
		pxFrame(bodyPivot, R - 4.2, deckY - 0.1, 1.2, 1.2, Color3.fromRGB(246, 250, 255), 10)
	else
		pxFrame(bodyPivot, headX, deckY + 1.5, 2.4, 2.0, Color3.fromRGB(255, 252, 220), 8, 0, "Headlight")
		pxFrame(bodyPivot, headX + 0.5, deckY + 2.0, 1.5, 1.0, Color3.fromRGB(255, 255, 245), 9)
	end

	-- Stepped pixel headlight beam extending forward (+X)
	local headBeam1 = pxFrame(bodyPivot, headX + 2.4, deckY + 1.2, 8, 3.2, Color3.fromRGB(255, 248, 200), 3, 0.88, "HeadBeam1")
	local headBeam2 = pxFrame(bodyPivot, headX + 10.4, deckY + 0.6, 10, 5.2, Color3.fromRGB(255, 245, 185), 3, 0.94, "HeadBeam2")

	-- Taillight lens + dynamic brake glow halo
	local tailLight = pxFrame(bodyPivot, L - 0.2, deckY + 1.4, 2.2, 2.2, Color3.fromRGB(195, 28, 34), 8, 0, "Taillight")
	local brakeGlow = pxFrame(bodyPivot, L - 2.5, deckY + 0.4, 5.0, 4.2, Color3.fromRGB(255, 40, 45), 9, 1, "BrakeGlow")

	-- Exhaust muffler tip (scaled by Exhaust upgrade!)
	local exhaustTipH = math.clamp(1.2 * math.min(1.45, flameScale), 1.1, 2.0)
	local exhaustX = L - 2.4
	local exhaustY = botY - 1.4
	addBodyBlock(bodyPivot, exhaustX, exhaustY, 2.6, exhaustTipH, CHROME_MID, 7)
	pxFrame(bodyPivot, exhaustX, exhaustY, 2.4, 0.55, CHROME_HI, 8)

	-----------------------------------------------------------------
	-- 5. VISUAL PERFORMANCE UPGRADES (Intercooler / Hood Blower / Spoilers)
	-----------------------------------------------------------------
	if turboVisual == "Intercooler" then
		-- Silver finned front-mount intercooler tucked behind bumper opening!
		local icX = R - 1.5
		addBodyBlock(bodyPivot, icX, botY - 3.6, 2.5, 2.6, CHROME_MID, 8)
		pxFrame(bodyPivot, icX + 0.4, botY - 3.0, 1.8, 0.5, CHROME_LO, 9)
		pxFrame(bodyPivot, icX + 0.4, botY - 2.0, 1.8, 0.5, CHROME_LO, 9)
	elseif turboVisual == "Blower" then
		-- Iconic exposed chrome hood supercharger + red triple butterfly scoop!
		local bx = spec.BlowerX
		addBodyBlock(bodyPivot, bx - 2.5, deckY - 3.2, 5.5, 3.2, CHROME_MID, 8)
		pxFrame(bodyPivot, bx - 2.0, deckY - 2.6, 4.5, 0.7, CHROME_LO, 9)
		pxFrame(bodyPivot, bx - 2.0, deckY - 1.5, 4.5, 0.7, CHROME_LO, 9)
		addBodyBlock(bodyPivot, bx - 3.0, deckY - 5.4, 6.8, 2.3, CHROME_HI, 8)
		pxFrame(bodyPivot, bx + 2.8, deckY - 5.1, 1.4, 1.8, Color3.fromRGB(228, 38, 44), 9) -- Red intake butterflies
	end

	-- Spoilers
	if spoiler == "ducktail" then
		addBodyBlock(bodyPivot, spec.SpoilerX - 2.2, spec.SpoilerY - 2.2, 3.2, 2.2, paintMid, 8)
		pxFrame(bodyPivot, spec.SpoilerX - 2.2, spec.SpoilerY - 2.2, 3.0, 0.8, paintHi, 9)
	elseif spoiler == "gt_wing" then
		local sx = spec.SpoilerX
		local sy = spec.SpoilerY
		if style == "Euro_GT" then
			-- Sleek dark motorsport carbon GT wing (raked rear strut + angled dark charcoal endplates)
			addBodyBlock(bodyPivot, sx + 0.4, sy - 3.8, 1.1, 3.8, DARK_TRIM, 7)
			addBodyBlock(bodyPivot, sx - 3.6, sy - 4.8, 6.4, 1.4, CARBON_DARK, 8)
			addBodyBlock(bodyPivot, sx - 4.2, sy - 5.6, 2.4, 2.8, DARK_TRIM, 9)
			pxFrame(bodyPivot, sx - 4.0, sy - 5.4, 2.0, 0.7, CARBON_LIGHT, 10)
		elseif style == "Porsche911" then
			-- Signature 911 GT2 RS body-colored sculpted whale-tail deck pedestal + black carbon elevated GT wing!
			addBodyBlock(bodyPivot, sx - 1.4, sy - 2.4, 5.4, 2.6, paintMid, 7) -- Whale-tail lower ramp
			addBodyBlock(bodyPivot, sx - 2.4, sy - 4.6, 4.4, 2.8, paintMid, 8) -- Sculpted upright side pedestal
			pxFrame(bodyPivot, sx - 2.2, sy - 4.5, 3.8, 0.8, paintHi, 9)
			pxFrame(bodyPivot, sx - 1.4, sy - 2.6, 3.2, 0.9, paintLo, 9)
			-- Black carbon top GT wing blade & angled dark endplate
			addBodyBlock(bodyPivot, sx - 4.8, sy - 6.6, 8.6, 1.5, CARBON_DARK, 9)
			pxFrame(bodyPivot, sx - 4.4, sy - 6.6, 7.8, 0.5, CARBON_LIGHT, 10)
			addBodyBlock(bodyPivot, sx - 5.2, sy - 7.2, 3.0, 2.4, OUTLINE_COL, 10)
			pxFrame(bodyPivot, sx - 4.8, sy - 6.8, 2.2, 0.9, CARBON_LIGHT, 11)
		else
			addBodyBlock(bodyPivot, sx, sy - 4.4, 1.2, 4.4, DARK_TRIM, 7) -- Strut
			addBodyBlock(bodyPivot, sx - 4.2, sy - 5.6, 7.2, 1.5, DARK_TRIM, 8) -- Carbon wing blade
			addBodyBlock(bodyPivot, sx - 4.6, sy - 6.6, 2.4, 3.2, paintMid, 9) -- Painted endplate
			pxFrame(bodyPivot, sx - 4.4, sy - 6.4, 2.0, 0.8, paintHi, 10)
		end
	elseif spoiler == "drag_chute" then
		local sx = spec.SpoilerX
		local sy = spec.SpoilerY
		addBodyBlock(bodyPivot, sx - 6.0, sy - 1.8, 7.4, 1.2, DARK_TRIM, 8) -- Flat Pro-Stock aluminum drag wing
		addBodyBlock(bodyPivot, sx - 6.4, sy - 2.6, 2.4, 2.6, paintMid, 9)
		if style ~= "ProMod" then
			-- Red drag parachute pack + chrome wheelie bar
			addBodyBlock(bodyPivot, L - 3.4, deckY + 1.6, 2.8, 2.6, Color3.fromRGB(232, 46, 54), 8)
			addBodyBlock(bodyPivot, L - 9.8, botY - 1.5, 8.8, 0.9, CHROME_MID, 6)
			addBodyBlock(bodyPivot, L - 10.8, botY - 2.1, 1.8, 1.8, DARK_TRIM, 7)
		end
	end

	-----------------------------------------------------------------
	-- 6. WHEEL WELL ARCHES & ROTATING PIXEL WHEELS
	-----------------------------------------------------------------
	local rearR = if style == "ProMod"
		then spec.WheelR + 1.3
		elseif tireVisual == "ProSlick" then spec.WheelR + 0.65
		elseif tireVisual == "Slick" then spec.WheelR + 0.35
		else spec.WheelR
	local frontR = if style == "ProMod" then spec.WheelR - 0.7 else spec.WheelR

	-- Dark recessed wheel arches on BodyPivot so slamming the stance tucks wheels cleanly!
	pxFrame(bodyPivot, spec.RearAxleX - rearR - 1.0, botY - rearR * 0.95, rearR * 2 + 2.0, rearR * 1.15, OUTLINE_COL, 10, 0, "RearArch")
	pxFrame(bodyPivot, spec.FrontAxleX - frontR - 0.9, botY - frontR * 0.95, frontR * 2 + 1.8, frontR * 1.15, OUTLINE_COL, 10, 0, "FrontArch")

	local hasCalipers = (style == "Euro_GT" or style == "Porsche911")
	local customCaliperCol = if style == "Porsche911" then Color3.fromRGB(246, 206, 36) else nil
	local customHubCol = if style == "Porsche911" then Color3.fromRGB(246, 206, 36) else nil
	local rearSpinners = buildPixelWheel(
		root,
		spec.RearAxleX,
		rearR,
		rimColor,
		letterCol,
		(tireVisual == "Slick" or tireVisual == "ProSlick" or style == "ProMod"),
		"WheelRear",
		if hasCalipers then 1 else nil,
		customCaliperCol,
		customHubCol
	)
	local frontSpinners = buildPixelWheel(
		root,
		spec.FrontAxleX,
		frontR,
		rimColor,
		letterCol,
		false,
		"WheelFront",
		if hasCalipers then -1 else nil,
		customCaliperCol,
		customHubCol
	)

	-----------------------------------------------------------------
	-- 7. PIXEL EXHAUST BACKFIRE & NOS FLAME SPRITES (ON BODYPIVOT)
	-----------------------------------------------------------------
	local exFlameRoot = Instance.new("Frame")
	exFlameRoot.Name = "ExhaustFlame2D"
	exFlameRoot.BackgroundTransparency = 1
	exFlameRoot.BorderSizePixel = 0
	exFlameRoot.AnchorPoint = Vector2.new(1, 0.5)
	exFlameRoot.Position = UDim2.fromScale((exhaustX + 0.2) / GRID_W, (exhaustY + exhaustTipH * 0.5) / GRID_H)
	exFlameRoot.Size = UDim2.fromScale((8.5 * flameScale) / GRID_W, (3.2 * flameScale) / GRID_H)
	exFlameRoot.Visible = false
	exFlameRoot.ZIndex = 11
	exFlameRoot.Parent = bodyPivot

	local function makeFlameLayer(p: Instance, xFrac: number, yFrac: number, wFrac: number, hFrac: number, col: Color3, z: number)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = col
		f.AnchorPoint = Vector2.new(1, 0.5)
		f.Position = UDim2.fromScale(xFrac, yFrac)
		f.Size = UDim2.fromScale(wFrac, hFrac)
		f.ZIndex = z
		f.Parent = p
		return f
	end

	-- Flickering 3-tier pixel backfire flame (supports Custom Flex Pass FlameColor!)
	local flamePreset = GameConfig.FindFlameColorByCode(config.FlameColor or "default")
	local fOuter = if flamePreset and flamePreset.Outer then rgb(flamePreset.Outer, Color3.fromRGB(220, 42, 18)) else Color3.fromRGB(220, 42, 18)
	local fMid = if flamePreset and flamePreset.Mid then rgb(flamePreset.Mid, Color3.fromRGB(255, 128, 22)) else Color3.fromRGB(255, 128, 22)
	local fCore = if flamePreset and flamePreset.Core then rgb(flamePreset.Core, Color3.fromRGB(255, 244, 155)) else Color3.fromRGB(255, 244, 155)
	makeFlameLayer(exFlameRoot, 1.0, 0.5, 0.98, 0.45, fOuter, 11)
	makeFlameLayer(exFlameRoot, 1.0, 0.5, 0.72, 0.85, fMid, 12)
	makeFlameLayer(exFlameRoot, 1.0, 0.5, 0.40, 0.62, fCore, 13)

	-- Intense electric-cyan/blue pixel NOS jet!
	local nosFlameRoot = Instance.new("Frame")
	nosFlameRoot.Name = "NosFlame2D"
	nosFlameRoot.BackgroundTransparency = 1
	nosFlameRoot.BorderSizePixel = 0
	nosFlameRoot.AnchorPoint = Vector2.new(1, 0.5)
	nosFlameRoot.Position = UDim2.fromScale((exhaustX + 0.2) / GRID_W, (exhaustY + exhaustTipH * 0.5) / GRID_H)
	nosFlameRoot.Size = UDim2.fromScale((14.0 * flameScale) / GRID_W, (4.0 * flameScale) / GRID_H)
	nosFlameRoot.Visible = false
	nosFlameRoot.ZIndex = 11
	nosFlameRoot.Parent = bodyPivot

	makeFlameLayer(nosFlameRoot, 1.0, 0.5, 1.0, 0.42, Color3.fromRGB(45, 75, 255), 11)
	makeFlameLayer(nosFlameRoot, 1.0, 0.5, 0.78, 0.82, Color3.fromRGB(55, 195, 255), 12)
	makeFlameLayer(nosFlameRoot, 1.0, 0.5, 0.44, 0.54, Color3.fromRGB(230, 252, 255), 13)

	-- Subtle front intercooler / hood turbo spool glow + boost purge flash!
	local turboGlow = Instance.new("Frame")
	turboGlow.Name = "TurboSpoolGlow"
	turboGlow.BorderSizePixel = 0
	turboGlow.BackgroundColor3 = Color3.fromRGB(255, 130, 42)
	turboGlow.BackgroundTransparency = 1
	turboGlow.Position = UDim2.fromScale((spec.FrontAxleX + 4) / GRID_W, (GROUND_Y - 7.5) / GRID_H)
	turboGlow.Size = UDim2.fromScale(5.5 / GRID_W, 3.2 / GRID_H)
	turboGlow.ZIndex = 13
	turboGlow.Parent = bodyPivot

	local function applyNightLighting(isNight: boolean)
		headBeam1.BackgroundTransparency = if isNight then 0.72 else 0.92
		headBeam2.BackgroundTransparency = if isNight then 0.84 else 0.96
		if underglowPool and underglowPoolCore then
			underglowPool.BackgroundTransparency = if isNight then 0.36 else 0.58
			underglowPoolCore.BackgroundTransparency = if isNight then 0.18 else 0.42
		end
	end
	applyNightLighting(config.NightMode == true)

	local sprite: CarSprite2D = {
		Root = root,
		BodyPivot = bodyPivot,
		WheelRadius = spec.PhysicsWheelRadius,
		RearTireAnchorX = (spec.RearAxleX - rearR * 0.4) / GRID_W,
		RearTireAnchorY = (GROUND_Y - 1.0) / GRID_H,
		ExhaustAnchorX = exhaustX / GRID_W,
		ExhaustAnchorY = (exhaustY + exhaustTipH * 0.5) / GRID_H,

		SetPose = function(self: CarSprite2D, pitchDeg: number, wheelSpinRad: number, bobPx: number?)
			-- Positive pitchDeg lifts the nose up (counter-clockwise in 2D GUI coords!)
			self.BodyPivot.Rotation = -pitchDeg
			local extraY = (bobPx or 0) / GRID_H
			self.BodyPivot.Position = UDim2.fromScale(pivotAnchorX, pivotAnchorY + (stanceOffsetPx / GRID_H) + extraY)

			local deg = math.deg(wheelSpinRad) % 360
			for _, sp in ipairs(rearSpinners) do
				sp.Rotation = deg
			end
			for _, sp in ipairs(frontSpinners) do
				sp.Rotation = deg
			end
		end,

		SetEffects = function(_self: CarSprite2D, _wheelspin: number, backfire: boolean, nosActive: boolean, braking: boolean, nightMode: boolean?, boostRatio: number?, shiftFlash: boolean?)
			if nightMode ~= nil then
				applyNightLighting(nightMode)
			end

			if braking then
				tailLight.BackgroundColor3 = Color3.fromRGB(255, 38, 42)
				brakeGlow.BackgroundTransparency = 0.42
			else
				tailLight.BackgroundColor3 = Color3.fromRGB(180, 26, 32)
				brakeGlow.BackgroundTransparency = 1
			end

			local bRatio = math.clamp(boostRatio or 0, 0, 1)
			if shiftFlash then
				turboGlow.BackgroundColor3 = Color3.fromRGB(185, 244, 255)
				turboGlow.BackgroundTransparency = 0.22
			elseif bRatio > 0.35 then
				local heat = (bRatio - 0.35) / 0.65
				turboGlow.BackgroundColor3 = Color3.fromRGB(255, math.floor(175 - heat * 90), math.floor(70 - heat * 45))
				turboGlow.BackgroundTransparency = 0.92 - heat * 0.52
			else
				turboGlow.BackgroundTransparency = 1
			end

			local showBackfire = backfire and not nosActive
			exFlameRoot.Visible = showBackfire
			if showBackfire then
				local flicker = 0.72 + math.random() * 0.55
				exFlameRoot.Size = UDim2.fromScale((8.5 * flameScale * flicker) / GRID_W, (3.2 * flameScale * (0.85 + math.random() * 0.3)) / GRID_H)
			end

			nosFlameRoot.Visible = nosActive
			if nosActive then
				local pulse = 0.85 + math.random() * 0.35
				nosFlameRoot.Size = UDim2.fromScale((14.5 * flameScale * pulse) / GRID_W, (4.0 * flameScale * (0.88 + math.random() * 0.24)) / GRID_H)
			end
		end,

		Destroy = function(self: CarSprite2D)
			if self.Root and self.Root.Parent then
				self.Root:Destroy()
			end
		end,
	}

	return sprite
end

return PixelCar2D
