--!strict
-- PixelWorld2D.luau
-- Pure 2D Pixel-Art World Engine (Pixel Car Racer style) rendered on ScreenGui (DisplayOrder = 0).
-- Renders:
--   1. Full 2D Pixel Garage & Dyno Bay (animated spinning dyno rollers, shop walls, tool chests,
--      overhead shop lights, live dyno wall monitor, responsive panel/portrait framing).
--   2. All 6 Biome Drag Strips (Alpine, Harbor, Expressway, Bridge, Dragway, SaltFlats) with
--      multi-layer parallax scrolling, 2-lane side-view roadbed, Burnout Box, VHT Launch Pad,
--      live trackside pixel Christmas Tree, Distance Milestone signs, Checkered Finish Gantry,
--      and pooled 2D pixel particle systems (tire smoke, exhaust sparks, speed lines, snow/rain/dust).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PixelCar2D = require(Modules:WaitForChild("PixelCar2D"))
local InputResponsive = require(script.Parent:WaitForChild("InputResponsive"))

local PixelWorld2D = {}

export type RaceRenderState = {
	CamWorldX: number,
	TargetDistFt: number,
	PlayerDistFt: number,
	PlayerSpeedFtSec: number,
	PlayerPitchDeg: number,
	PlayerWheelAngle: number,
	PlayerWheelspin: number,
	PlayerBackfire: boolean,
	PlayerNosActive: boolean,
	PlayerBraking: boolean,
	PlayerRPMRatio: number?,
	PlayerBoostRatio: number?,
	PlayerTireTemp: number?,
	PlayerShiftFlash: boolean?,
	AIDistFt: number,
	AISpeedFtSec: number,
	AIPitchDeg: number,
	AIWheelAngle: number,
	AIWheelspin: number,
	AINosActive: boolean,
	AIBraking: boolean,
	ShakeX: number,
	ShakeY: number,
	Dt: number,
}

export type GarageRenderState = {
	IsDyno: boolean,
	PanelOpen: boolean,
	PitchDeg: number,
	WheelAngle: number,
	Wheelspin: number,
	Backfire: boolean,
	Braking: boolean,
	BobPx: number,
	DynoProgress: number,
	ShakeX: number,
	ShakeY: number,
	Dt: number,
}

export type ShopRenderState = {
	PanelOpen: boolean,
	PitchDeg: number,
	BobPx: number,
	Dt: number,
}

export type WorldMode = "GARAGE" | "RACE" | "SHOP" | "MENU"

local function rgb(arr: { number }?, fallback: Color3): Color3
	if arr and #arr >= 3 then
		return Color3.fromRGB(arr[1], arr[2], arr[3])
	end
	return fallback
end

local function makeBox(
	parent: Instance,
	pos: UDim2,
	size: UDim2,
	color: Color3,
	z: number,
	trans: number?,
	name: string?
): Frame
	local f = Instance.new("Frame")
	f.Name = name or "Box"
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = trans or 0
	f.Position = pos
	f.Size = size
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function makePixelLabel(
	parent: Instance,
	pos: UDim2,
	size: UDim2,
	text: string,
	color: Color3,
	z: number,
	textSize: number?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.BorderSizePixel = 0
	lbl.Position = pos
	lbl.Size = size
	lbl.Font = Enum.Font.Code
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextScaled = (textSize == nil)
	if textSize then
		lbl.TextSize = textSize
	end
	lbl.ZIndex = z
	lbl.Parent = parent
	return lbl
end

-- Sky 5-band retro pixel palettes per biome
local BIOME_SKIES: { [string]: { Bands: { Color3 }, Night: boolean, SunColor: Color3?, HasStars: boolean, CloudColor: Color3? } } = {
	Alpine = {
		Bands = {
			Color3.fromRGB(96, 152, 218),
			Color3.fromRGB(128, 178, 232),
			Color3.fromRGB(164, 204, 242),
			Color3.fromRGB(198, 224, 248),
			Color3.fromRGB(224, 238, 252),
		},
		Night = false,
		SunColor = Color3.fromRGB(255, 252, 224),
		HasStars = false,
		CloudColor = Color3.fromRGB(246, 250, 255),
	},
	Harbor = {
		Bands = {
			Color3.fromRGB(12, 16, 28),
			Color3.fromRGB(18, 24, 42),
			Color3.fromRGB(25, 34, 56),
			Color3.fromRGB(34, 46, 70),
			Color3.fromRGB(46, 58, 82),
		},
		Night = true,
		SunColor = nil,
		HasStars = false,
		CloudColor = Color3.fromRGB(38, 48, 68),
	},
	Expressway = {
		Bands = {
			Color3.fromRGB(10, 8, 24),
			Color3.fromRGB(18, 14, 40),
			Color3.fromRGB(28, 20, 58),
			Color3.fromRGB(42, 26, 76),
			Color3.fromRGB(58, 32, 92),
		},
		Night = true,
		SunColor = Color3.fromRGB(232, 238, 255), -- Moon
		HasStars = true,
		CloudColor = nil,
	},
	Bridge = {
		Bands = {
			Color3.fromRGB(64, 48, 96),
			Color3.fromRGB(128, 66, 98),
			Color3.fromRGB(198, 94, 86),
			Color3.fromRGB(242, 142, 78),
			Color3.fromRGB(255, 198, 108),
		},
		Night = false,
		SunColor = Color3.fromRGB(255, 232, 140),
		HasStars = false,
		CloudColor = Color3.fromRGB(255, 186, 132),
	},
	Dragway = {
		Bands = {
			Color3.fromRGB(54, 128, 218),
			Color3.fromRGB(82, 156, 234),
			Color3.fromRGB(118, 184, 244),
			Color3.fromRGB(158, 208, 250),
			Color3.fromRGB(198, 228, 252),
		},
		Night = false,
		SunColor = Color3.fromRGB(255, 248, 185),
		HasStars = false,
		CloudColor = Color3.fromRGB(248, 250, 255),
	},
	SaltFlats = {
		Bands = {
			Color3.fromRGB(124, 178, 224),
			Color3.fromRGB(168, 204, 234),
			Color3.fromRGB(214, 222, 232),
			Color3.fromRGB(242, 230, 206),
			Color3.fromRGB(248, 236, 208),
		},
		Night = false,
		SunColor = Color3.fromRGB(255, 246, 196),
		HasStars = false,
		CloudColor = nil,
	},
}

---------------------------------------------------------------------
-- CREATE WORLD INSTANCE
---------------------------------------------------------------------
function PixelWorld2D.Create(playerGui: PlayerGui)
	-- Clean up any static 3D preview parts in Workspace so zero 3D scenery interferes
	task.defer(function()
		local staticBase = workspace:FindFirstChild("DragStripBase")
		if staticBase then
			staticBase:Destroy()
		end
		local legacyScenery = workspace:FindFirstChild("DragStripScenery")
		if legacyScenery then
			legacyScenery:Destroy()
		end
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "PixelWorld2D"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	-- Opaque dark backdrop covering 100% of screen (hides 3D Roblox viewport completely!)
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.Size = UDim2.fromScale(1, 1)
	stage.Position = UDim2.fromScale(0, 0)
	stage.BackgroundColor3 = Color3.fromRGB(12, 14, 22)
	stage.BorderSizePixel = 0
	stage.ClipsDescendants = true
	stage.Parent = gui

	local currentTrack: any = GameConfig.GetTrackById("alpine_highway")
	local currentMode: WorldMode = "GARAGE"

	local playerSprite: PixelCar2D.CarSprite2D? = nil
	local aiSprite: PixelCar2D.CarSprite2D? = nil

	-----------------------------------------------------------------
	-- 1. 2D PIXEL GARAGE & DYNO BAY VIEW
	-----------------------------------------------------------------
	local garageView = Instance.new("Frame")
	garageView.Name = "GarageView"
	garageView.Size = UDim2.fromScale(1, 1)
	garageView.BackgroundColor3 = Color3.fromRGB(26, 30, 42)
	garageView.BorderSizePixel = 0
	garageView.ClipsDescendants = true
	garageView.Parent = stage

	-- Upper corrugated workshop wall
	makeBox(garageView, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.56), Color3.fromRGB(36, 42, 56), 1, 0, "UpperWall")
	-- Subtle vertical corrugated wall ribs
	for i = 0, 24 do
		makeBox(garageView, UDim2.fromScale(i / 25, 0), UDim2.fromScale(0.012, 0.56), Color3.fromRGB(30, 35, 48), 2)
	end

	-- Overhead fluorescent shop light bars + translucent pixel light shafts
	for _, lx in ipairs({ 0.20, 0.50, 0.80 }) do
		makeBox(garageView, UDim2.fromScale(lx - 0.11, 0.10), UDim2.fromScale(0.22, 0.48), Color3.fromRGB(235, 246, 255), 2, 0.94, "LightShaft")
		makeBox(garageView, UDim2.fromScale(lx - 0.08, 0.08), UDim2.fromScale(0.16, 0.022), Color3.fromRGB(70, 78, 96), 4)
		makeBox(garageView, UDim2.fromScale(lx - 0.072, 0.095), UDim2.fromScale(0.144, 0.014), Color3.fromRGB(245, 252, 255), 5, 0, "LightTube")
	end

	-- Mid-wall workshop trim & bold red/blue racing stripes
	makeBox(garageView, UDim2.fromScale(0, 0.52), UDim2.fromScale(1, 0.024), Color3.fromRGB(48, 128, 232), 4, 0, "StripeBlue")
	makeBox(garageView, UDim2.fromScale(0, 0.544), UDim2.fromScale(1, 0.036), Color3.fromRGB(224, 52, 64), 4, 0, "StripeRed")
	makeBox(garageView, UDim2.fromScale(0, 0.58), UDim2.fromScale(1, 0.14), Color3.fromRGB(54, 60, 76), 3, 0, "LowerWall")
	makeBox(garageView, UDim2.fromScale(0, 0.715), UDim2.fromScale(1, 0.014), Color3.fromRGB(22, 25, 34), 4, 0, "Baseboard")

	-- Pixel "PIXEL TUNING GARAGE" Marquee Sign
	local signFrame = makeBox(garageView, UDim2.fromScale(0.28, 0.16), UDim2.fromScale(0.44, 0.12), Color3.fromRGB(16, 20, 32), 5, 0, "GarageSign")
	local signBorder = Instance.new("UIStroke")
	signBorder.Color = Color3.fromRGB(255, 208, 62)
	signBorder.Thickness = 3
	signBorder.LineJoinMode = Enum.LineJoinMode.Miter
	signBorder.Parent = signFrame
	makePixelLabel(signFrame, UDim2.fromScale(0.04, 0.12), UDim2.fromScale(0.92, 0.52), "PIXEL TUNING GARAGE", Color3.fromRGB(255, 214, 68), 6)
	makePixelLabel(signFrame, UDim2.fromScale(0.08, 0.64), UDim2.fromScale(0.84, 0.28), "2D DYNAMOMETER & CUSTOM SHOP", Color3.fromRGB(142, 198, 255), 6)

	-- Left Wall: Pixel Pegboard + Red Rolling Mechanic Tool Chest
	local peg = makeBox(garageView, UDim2.fromScale(0.04, 0.26), UDim2.fromScale(0.14, 0.22), Color3.fromRGB(48, 54, 68), 4, 0, "Pegboard")
	makeBox(peg, UDim2.fromScale(0.12, 0.16), UDim2.fromScale(0.09, 0.62), Color3.fromRGB(185, 196, 212), 5) -- Wrench 1
	makeBox(peg, UDim2.fromScale(0.32, 0.24), UDim2.fromScale(0.08, 0.52), Color3.fromRGB(185, 196, 212), 5) -- Wrench 2
	makeBox(peg, UDim2.fromScale(0.54, 0.20), UDim2.fromScale(0.14, 0.18), Color3.fromRGB(235, 68, 68), 5) -- Impact gun
	makeBox(peg, UDim2.fromScale(0.60, 0.36), UDim2.fromScale(0.06, 0.22), Color3.fromRGB(32, 36, 44), 5)
	makeBox(peg, UDim2.fromScale(0.76, 0.18), UDim2.fromScale(0.12, 0.58), Color3.fromRGB(245, 192, 48), 5) -- Torque wrench

	local redChest = makeBox(garageView, UDim2.fromScale(0.04, 0.54), UDim2.fromScale(0.15, 0.18), Color3.fromRGB(204, 42, 48), 5, 0, "RedToolChest")
	makeBox(redChest, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.12), Color3.fromRGB(28, 32, 40), 6)
	for dr = 0, 3 do
		local dy = 0.18 + dr * 0.19
		makeBox(redChest, UDim2.fromScale(0.07, dy), UDim2.fromScale(0.86, 0.14), Color3.fromRGB(172, 32, 38), 6)
		makeBox(redChest, UDim2.fromScale(0.28, dy + 0.04), UDim2.fromScale(0.44, 0.04), Color3.fromRGB(225, 232, 242), 7)
	end

	-- Right Wall: Live Pixel Dyno Wall Monitor + Stacked Tires + Blue Chest
	local dynoMonitor = makeBox(garageView, UDim2.fromScale(0.80, 0.26), UDim2.fromScale(0.16, 0.20), Color3.fromRGB(14, 18, 28), 5, 0, "DynoMonitor")
	local dmStroke = Instance.new("UIStroke")
	dmStroke.Color = Color3.fromRGB(68, 86, 118)
	dmStroke.Thickness = 2
	dmStroke.LineJoinMode = Enum.LineJoinMode.Miter
	dmStroke.Parent = dynoMonitor
	makePixelLabel(dynoMonitor, UDim2.fromScale(0.06, 0.06), UDim2.fromScale(0.88, 0.22), "DYNOJET 2D", Color3.fromRGB(85, 245, 145), 6)
	local dynoBars: { Frame } = {}
	for bi = 1, 8 do
		local bar = makeBox(
			dynoMonitor,
			UDim2.fromScale(0.08 + (bi - 1) * 0.11, 0.88),
			UDim2.fromScale(0.08, 0.14),
			Color3.fromRGB(70, 240, 140),
			6
		)
		bar.AnchorPoint = Vector2.new(0, 1)
		table.insert(dynoBars, bar)
	end

	local blueChest = makeBox(garageView, UDim2.fromScale(0.82, 0.56), UDim2.fromScale(0.14, 0.16), Color3.fromRGB(42, 108, 210), 5, 0, "BlueToolChest")
	for dr = 0, 2 do
		local dy = 0.14 + dr * 0.26
		makeBox(blueChest, UDim2.fromScale(0.08, dy), UDim2.fromScale(0.84, 0.18), Color3.fromRGB(32, 86, 174), 6)
		makeBox(blueChest, UDim2.fromScale(0.28, dy + 0.05), UDim2.fromScale(0.44, 0.05), Color3.fromRGB(225, 232, 242), 7)
	end

	-- Garage Concrete Floor (with pixel floor tiles!)
	local garageFloor = makeBox(garageView, UDim2.fromScale(0, 0.72), UDim2.fromScale(1, 0.28), Color3.fromRGB(92, 98, 112), 4, 0, "GarageFloor")
	makeBox(garageFloor, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.05), Color3.fromRGB(116, 124, 140), 5)
	for ti = 0, 15 do
		if ti % 2 == 0 then
			makeBox(garageFloor, UDim2.fromScale(ti / 16, 0.05), UDim2.fromScale(1 / 16, 0.95), Color3.fromRGB(82, 88, 102), 5, 0.4)
		end
	end

	-- Dynamic Garage Bay Rig (shifts cleanly for Desktop vs Compact Panel Open vs Mobile Portrait!)
	local garageBayAnchor = Instance.new("Frame")
	garageBayAnchor.Name = "GarageBayAnchor"
	garageBayAnchor.BackgroundTransparency = 1
	garageBayAnchor.BorderSizePixel = 0
	garageBayAnchor.AnchorPoint = Vector2.new(0.5, 0.5)
	garageBayAnchor.Position = UDim2.fromScale(0.5, 0.62)
	garageBayAnchor.Size = UDim2.fromOffset(520, 221)
	garageBayAnchor.ZIndex = 10
	garageBayAnchor.Parent = garageView

	-- Floor Dyno Roller Pit directly beneath the car's tires inside garageBayAnchor!
	local rollerPit = makeBox(garageBayAnchor, UDim2.fromScale(0.14, 0.86), UDim2.fromScale(0.72, 0.14), Color3.fromRGB(24, 28, 36), 6, 0, "DynoPit")
	local rollerDrumL = makeBox(rollerPit, UDim2.fromScale(0.12, 0.14), UDim2.fromScale(0.22, 0.72), Color3.fromRGB(205, 48, 52), 7, 0, "DrumL")
	local rollerDrumR = makeBox(rollerPit, UDim2.fromScale(0.66, 0.14), UDim2.fromScale(0.22, 0.72), Color3.fromRGB(205, 48, 52), 7, 0, "DrumR")
	local rollerStripesL: { Frame } = {}
	local rollerStripesR: { Frame } = {}
	for rs = 1, 3 do
		table.insert(rollerStripesL, makeBox(rollerDrumL, UDim2.fromScale((rs - 1) / 3, 0), UDim2.fromScale(0.16, 1), Color3.fromRGB(248, 165, 165), 8))
		table.insert(rollerStripesR, makeBox(rollerDrumR, UDim2.fromScale((rs - 1) / 3, 0), UDim2.fromScale(0.16, 1), Color3.fromRGB(248, 165, 165), 8))
	end

	local garageCarSlot = Instance.new("Frame")
	garageCarSlot.Name = "GarageCarSlot"
	garageCarSlot.BackgroundTransparency = 1
	garageCarSlot.BorderSizePixel = 0
	garageCarSlot.Size = UDim2.fromScale(1, 1)
	garageCarSlot.ZIndex = 10
	garageCarSlot.Parent = garageBayAnchor

	-----------------------------------------------------------------
	-- 1B. 2D PIXEL CAR SHOP (Showroom Floor + Parts Counter)
	-----------------------------------------------------------------
	local shopView = Instance.new("Frame")
	shopView.Name = "ShopView"
	shopView.Size = UDim2.fromScale(1, 1)
	shopView.BackgroundColor3 = Color3.fromRGB(20, 22, 36)
	shopView.BorderSizePixel = 0
	shopView.ClipsDescendants = true
	shopView.Visible = false
	shopView.Parent = stage

	-- Back wall + ceiling strip with recessed light fixtures
	makeBox(shopView, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.72), Color3.fromRGB(30, 33, 52), 1, 0, "ShowroomWall")
	makeBox(shopView, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.05), Color3.fromRGB(18, 20, 32), 2, 0, "Ceiling")
	for i = 0, 5 do
		local fx = 0.06 + i * 0.17
		makeBox(shopView, UDim2.fromScale(fx, 0.05), UDim2.fromScale(0.08, 0.012), Color3.fromRGB(250, 244, 220), 3, 0, "CeilingLight")
	end
	-- Wall panel seams
	for i = 0, 11 do
		makeBox(shopView, UDim2.fromScale(i / 12, 0.05), UDim2.fromScale(0.004, 0.67), Color3.fromRGB(26, 28, 46), 2)
	end

	-- Big showroom window with pixel night-city skyline
	local shopWindow = makeBox(shopView, UDim2.fromScale(0.04, 0.14), UDim2.fromScale(0.64, 0.38), Color3.fromRGB(28, 22, 64), 3, 0, "ShowroomWindow")
	shopWindow.ClipsDescendants = true
	local windowSky = {
		Color3.fromRGB(26, 18, 58),
		Color3.fromRGB(44, 26, 86),
		Color3.fromRGB(72, 36, 110),
		Color3.fromRGB(120, 52, 124),
		Color3.fromRGB(176, 76, 120),
	}
	for bi, col in ipairs(windowSky) do
		makeBox(shopWindow, UDim2.fromScale(0, (bi - 1) * 0.2), UDim2.fromScale(1, 0.2), col, 3)
	end
	local skylineRng = Random.new(4242)
	local bx = 0.0
	while bx < 1.0 do
		local bw = 0.05 + skylineRng:NextNumber() * 0.07
		local bh = 0.30 + skylineRng:NextNumber() * 0.55
		local shade = skylineRng:NextInteger(14, 30)
		local building = makeBox(shopWindow, UDim2.fromScale(bx, 1 - bh), UDim2.fromScale(bw, bh), Color3.fromRGB(shade, shade + 2, shade + 14), 4)
		for wy = 0, 7 do
			for wx = 0, 2 do
				if skylineRng:NextNumber() < 0.42 then
					makeBox(
						building,
						UDim2.fromScale(0.14 + wx * 0.28, 0.06 + wy * 0.11),
						UDim2.fromScale(0.14, 0.05),
						if skylineRng:NextNumber() < 0.7 then Color3.fromRGB(255, 214, 112) else Color3.fromRGB(130, 220, 255),
						5
					)
				end
			end
		end
		bx += bw + 0.008
	end
	-- Window mullions, sill & glass glare stripes
	for _, mx in ipairs({ 0.0, 0.333, 0.666 }) do
		makeBox(shopWindow, UDim2.fromScale(mx, 0), UDim2.fromScale(0.012, 1), Color3.fromRGB(70, 76, 98), 7)
	end
	makeBox(shopWindow, UDim2.fromScale(0.988, 0), UDim2.fromScale(0.012, 1), Color3.fromRGB(70, 76, 98), 7)
	makeBox(shopWindow, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.03), Color3.fromRGB(70, 76, 98), 7)
	makeBox(shopWindow, UDim2.fromScale(0, 0.96), UDim2.fromScale(1, 0.04), Color3.fromRGB(70, 76, 98), 7)
	for _, gx in ipairs({ 0.08, 0.13, 0.44, 0.47, 0.76 }) do
		makeBox(shopWindow, UDim2.fromScale(gx, 0.03), UDim2.fromScale(0.012, 0.93), Color3.fromRGB(235, 240, 255), 6, 0.86)
	end

	-- Celebration pennant string across the window top
	local pennantColors = { Color3.fromRGB(235, 60, 70), Color3.fromRGB(255, 210, 60), Color3.fromRGB(60, 140, 240), Color3.fromRGB(70, 220, 120) }
	makeBox(shopView, UDim2.fromScale(0.04, 0.115), UDim2.fromScale(0.64, 0.004), Color3.fromRGB(190, 196, 212), 8)
	for pi = 0, 15 do
		makeBox(shopView, UDim2.fromScale(0.05 + pi * 0.04, 0.119), UDim2.fromScale(0.014, 0.022), pennantColors[(pi % 4) + 1], 8)
	end

	-- Neon "PIXEL MOTORS" sign above the parts counter
	local neonSign = makeBox(shopView, UDim2.fromScale(0.72, 0.13), UDim2.fromScale(0.25, 0.12), Color3.fromRGB(14, 12, 26), 5, 0, "NeonSign")
	local neonStroke = Instance.new("UIStroke")
	neonStroke.Color = Color3.fromRGB(255, 70, 200)
	neonStroke.Thickness = 3
	neonStroke.LineJoinMode = Enum.LineJoinMode.Miter
	neonStroke.Parent = neonSign
	local neonTitle = makePixelLabel(neonSign, UDim2.fromScale(0.05, 0.08), UDim2.fromScale(0.9, 0.56), "PIXEL MOTORS", Color3.fromRGB(255, 92, 210), 6)
	neonTitle.Font = Enum.Font.Arcade
	local neonSub = makePixelLabel(neonSign, UDim2.fromScale(0.08, 0.64), UDim2.fromScale(0.84, 0.28), "DEALERSHIP & PARTS", Color3.fromRGB(90, 230, 255), 6)

	-- Parts counter with stocked shelves + cash register
	local partsWall = makeBox(shopView, UDim2.fromScale(0.72, 0.28), UDim2.fromScale(0.25, 0.30), Color3.fromRGB(40, 44, 66), 4, 0, "PartsShelves")
	for si = 0, 2 do
		local sy = 0.30 + si * 0.33
		makeBox(partsWall, UDim2.fromScale(0, sy), UDim2.fromScale(1, 0.05), Color3.fromRGB(150, 110, 70), 5)
	end
	-- Shelf 1: turbos (grey snails) + NOS bottles
	for ti = 0, 2 do
		local tb = makeBox(partsWall, UDim2.fromScale(0.06 + ti * 0.16, 0.10), UDim2.fromScale(0.11, 0.20), Color3.fromRGB(170, 178, 192), 6)
		makeBox(tb, UDim2.fromScale(0.3, 0.3), UDim2.fromScale(0.4, 0.4), Color3.fromRGB(90, 96, 110), 7)
	end
	for ni = 0, 2 do
		local nb = makeBox(partsWall, UDim2.fromScale(0.58 + ni * 0.13, 0.04), UDim2.fromScale(0.08, 0.26), Color3.fromRGB(40, 110, 230), 6)
		makeBox(nb, UDim2.fromScale(0.2, 0), UDim2.fromScale(0.6, 0.18), Color3.fromRGB(235, 240, 250), 7)
	end
	-- Shelf 2: stacked tires
	for ti = 0, 4 do
		local tire = makeBox(partsWall, UDim2.fromScale(0.05 + ti * 0.185, 0.40), UDim2.fromScale(0.15, 0.23), Color3.fromRGB(22, 22, 26), 6)
		makeBox(tire, UDim2.fromScale(0.3, 0.3), UDim2.fromScale(0.4, 0.4), Color3.fromRGB(150, 156, 168), 7)
	end
	-- Shelf 3: exhaust tips + oil cans
	for ei = 0, 3 do
		makeBox(partsWall, UDim2.fromScale(0.06 + ei * 0.12, 0.80), UDim2.fromScale(0.09, 0.13), Color3.fromRGB(200, 206, 218), 6)
	end
	for oi = 0, 2 do
		makeBox(partsWall, UDim2.fromScale(0.58 + oi * 0.13, 0.74), UDim2.fromScale(0.09, 0.19), Color3.fromRGB(235, 150, 40), 6)
	end
	local counter = makeBox(shopView, UDim2.fromScale(0.70, 0.58), UDim2.fromScale(0.29, 0.14), Color3.fromRGB(196, 56, 70), 5, 0, "PartsCounter")
	makeBox(counter, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.14), Color3.fromRGB(235, 236, 244), 6)
	makeBox(counter, UDim2.fromScale(0.06, 0.36), UDim2.fromScale(0.88, 0.1), Color3.fromRGB(255, 210, 60), 6)
	local register = makeBox(shopView, UDim2.fromScale(0.89, 0.525), UDim2.fromScale(0.07, 0.06), Color3.fromRGB(52, 56, 70), 6, 0, "CashRegister")
	local registerScreen = makeBox(register, UDim2.fromScale(0.12, 0.12), UDim2.fromScale(0.76, 0.36), Color3.fromRGB(70, 240, 140), 7)

	-- Polished checker showroom floor with soft reflection band
	local shopFloor = makeBox(shopView, UDim2.fromScale(0, 0.72), UDim2.fromScale(1, 0.28), Color3.fromRGB(196, 200, 214), 4, 0, "ShowroomFloor")
	makeBox(shopFloor, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.04), Color3.fromRGB(90, 96, 116), 5)
	for row = 0, 2 do
		for col = 0, 19 do
			if (row + col) % 2 == 0 then
				makeBox(shopFloor, UDim2.fromScale(col / 20, 0.04 + row * 0.32), UDim2.fromScale(1 / 20, 0.32), Color3.fromRGB(58, 62, 80), 5)
			end
		end
	end
	makeBox(shopFloor, UDim2.fromScale(0, 0.04), UDim2.fromScale(1, 0.18), Color3.fromRGB(255, 255, 255), 6, 0.9)

	-- Sweeping showroom spotlight cones (stacked translucent pixel slabs)
	type Spotlight = { Root: Frame, BaseX: number, Phase: number }
	local spotlights: { Spotlight } = {}
	for si, baseX in ipairs({ 0.30, 0.56 }) do
		local cone = Instance.new("Frame")
		cone.Name = "Spotlight_" .. si
		cone.BackgroundTransparency = 1
		cone.BorderSizePixel = 0
		cone.AnchorPoint = Vector2.new(0.5, 0)
		cone.Position = UDim2.fromScale(baseX, 0.05)
		cone.Size = UDim2.fromScale(0.26, 0.70)
		cone.ZIndex = 9
		cone.Parent = shopView
		for k = 0, 6 do
			local wFrac = 0.18 + k * 0.137
			makeBox(cone, UDim2.fromScale(0.5 - wFrac / 2, k / 7), UDim2.fromScale(wFrac, 1 / 7 + 0.002), Color3.fromRGB(255, 246, 214), 9, 0.93)
		end
		table.insert(spotlights, { Root = cone, BaseX = baseX, Phase = si * 1.7 })
	end

	-- Showcase turntable rig (same responsive framing as the garage bay)
	local shopBayAnchor = Instance.new("Frame")
	shopBayAnchor.Name = "ShopBayAnchor"
	shopBayAnchor.BackgroundTransparency = 1
	shopBayAnchor.BorderSizePixel = 0
	shopBayAnchor.AnchorPoint = Vector2.new(0.5, 0.5)
	shopBayAnchor.Position = UDim2.fromScale(0.5, 0.62)
	shopBayAnchor.Size = UDim2.fromOffset(520, 221)
	shopBayAnchor.ZIndex = 10
	shopBayAnchor.Parent = shopView

	local turntable = makeBox(shopBayAnchor, UDim2.fromScale(0.02, 0.84), UDim2.fromScale(0.96, 0.10), Color3.fromRGB(48, 52, 68), 6, 0, "Turntable")
	makeBox(shopBayAnchor, UDim2.fromScale(0.06, 0.94), UDim2.fromScale(0.88, 0.05), Color3.fromRGB(28, 30, 42), 6, 0, "TurntableBase")
	makeBox(turntable, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.18), Color3.fromRGB(255, 205, 60), 7)
	turntable.ClipsDescendants = true
	local turntableStripes: { Frame } = {}
	for ts = 1, 6 do
		table.insert(turntableStripes, makeBox(turntable, UDim2.fromScale((ts - 1) / 6, 0.18), UDim2.fromScale(0.05, 0.82), Color3.fromRGB(86, 92, 114), 7))
	end

	local shopCarSlot = Instance.new("Frame")
	shopCarSlot.Name = "ShopCarSlot"
	shopCarSlot.BackgroundTransparency = 1
	shopCarSlot.BorderSizePixel = 0
	shopCarSlot.Size = UDim2.fromScale(1, 1)
	shopCarSlot.ZIndex = 10
	shopCarSlot.Parent = shopBayAnchor

	-- Soft dark scrim in MENU mode so foreground menu buttons pop over the live race
	local menuDim = Instance.new("Frame")
	menuDim.Name = "MenuDim"
	menuDim.Size = UDim2.fromScale(1, 1)
	menuDim.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
	menuDim.BackgroundTransparency = 0.56
	menuDim.BorderSizePixel = 0
	menuDim.Visible = false
	menuDim.ZIndex = 35
	menuDim.Parent = stage

	-- Full-screen fade curtain (menu attract race transitions)
	local fadeCurtain = Instance.new("Frame")
	fadeCurtain.Name = "FadeCurtain"
	fadeCurtain.Size = UDim2.fromScale(1, 1)
	fadeCurtain.BackgroundColor3 = Color3.fromRGB(8, 9, 14)
	fadeCurtain.BackgroundTransparency = 1
	fadeCurtain.BorderSizePixel = 0
	fadeCurtain.Visible = false
	fadeCurtain.ZIndex = 50
	fadeCurtain.Parent = stage

	-----------------------------------------------------------------
	-- 2. 2D PIXEL SIDE-SCROLLING RACE STRIP VIEW
	-----------------------------------------------------------------
	local raceView = Instance.new("Frame")
	raceView.Name = "RaceView"
	raceView.Size = UDim2.fromScale(1, 1)
	raceView.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	raceView.BorderSizePixel = 0
	raceView.ClipsDescendants = true
	raceView.Visible = false
	raceView.Parent = stage

	-- Screen-shake root inside raceView
	local raceCameraRoot = Instance.new("Frame")
	raceCameraRoot.Name = "RaceCameraRoot"
	raceCameraRoot.BackgroundTransparency = 1
	raceCameraRoot.BorderSizePixel = 0
	raceCameraRoot.Size = UDim2.fromScale(1, 1)
	raceCameraRoot.Parent = raceView

	-- Layer containers (clean painter's order!)
	local skyLayer = makeBox(raceCameraRoot, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.48), Color3.fromRGB(96, 152, 218), 1, 0, "SkyLayer")
	local farLayer = makeBox(raceCameraRoot, UDim2.fromScale(0, 0.14), UDim2.fromScale(1, 0.34), Color3.new(), 2, 1, "FarLayer")
	local midLayer = makeBox(raceCameraRoot, UDim2.fromScale(0, 0.24), UDim2.fromScale(1, 0.24), Color3.new(), 3, 1, "MidLayer")
	local nearPropLayer = makeBox(raceCameraRoot, UDim2.fromScale(0, 0.30), UDim2.fromScale(1, 0.19), Color3.new(), 4, 1, "NearPropLayer")
	local roadLayer = makeBox(raceCameraRoot, UDim2.fromScale(0, 0.46), UDim2.fromScale(1, 0.30), Color3.fromRGB(74, 78, 86), 5, 0, "RoadLayer")
	local landmarkLayer = makeBox(raceCameraRoot, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.new(), 7, 1, "LandmarkLayer")
	local aiCarLayer = makeBox(raceCameraRoot, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.new(), 10, 1, "AICarLayer")
	local playerCarLayer = makeBox(raceCameraRoot, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.new(), 14, 1, "PlayerCarLayer")
	local foregroundLayer = makeBox(raceCameraRoot, UDim2.fromScale(0, 0.76), UDim2.fromScale(1, 0.24), Color3.fromRGB(226, 236, 248), 18, 0, "ForegroundLayer")
	local particleLayer = makeBox(raceCameraRoot, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.new(), 22, 1, "ParticleLayer")
	local weatherLayer = makeBox(raceCameraRoot, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.new(), 26, 1, "WeatherLayer")

	-- Dynamic biome element references updated per-frame
	type ScrollItem = { Frame: Frame, BaseX: number, Period: number, Factor: number }
	local scrollItems: { ScrollItem } = {}
	local roadDashes: { Frame } = {}
	local fgTicks: { Frame } = {}
	local worldLandmarks: { { Frame: Frame, WorldX: number, IsFinish: boolean? } } = {}
	local treeBulbs: { Amber1: Frame?, Amber2: Frame?, Amber3: Frame?, Green: Frame?, Red: Frame? } = {}
	local finishGantryFrame: Frame? = nil
	local finishCheckCol: Frame? = nil
	local burnoutPadFrame: Frame? = nil
	local vhtPadFrame: Frame? = nil

	-- Pre-allocated 2D Roadbed sub-stripes
	local roadShoulderN = makeBox(roadLayer, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.08), Color3.fromRGB(88, 93, 102), 5)
	local roadEdgeN = makeBox(roadLayer, UDim2.fromScale(0, 0.075), UDim2.fromScale(1, 0.025), Color3.fromRGB(244, 248, 255), 6)
	local laneWearAI = makeBox(roadLayer, UDim2.fromScale(0, 0.17), UDim2.fromScale(1, 0.20), Color3.fromRGB(62, 66, 74), 5)
	local laneWearPlayer = makeBox(roadLayer, UDim2.fromScale(0, 0.60), UDim2.fromScale(1, 0.22), Color3.fromRGB(62, 66, 74), 5)
	local roadEdgeS = makeBox(roadLayer, UDim2.fromScale(0, 0.89), UDim2.fromScale(1, 0.025), Color3.fromRGB(244, 248, 255), 6)
	local roadShoulderS = makeBox(roadLayer, UDim2.fromScale(0, 0.915), UDim2.fromScale(1, 0.085), Color3.fromRGB(88, 93, 102), 5)

	-- Center dashed lane divider pool (26 crisp dashes wrapping smoothly up to 2800px+ ultrawide!)
	for di = 0, 25 do
		local dash = makeBox(roadLayer, UDim2.fromScale(di * 0.05, 0.485), UDim2.fromScale(0.052, 0.032), Color3.fromRGB(244, 248, 255), 6, 0, "Dash")
		table.insert(roadDashes, dash)
	end

	-- Foreground top rail + fast speed ticks (24 ticks covering ultrawide displays!)
	local fgTopRail = makeBox(foregroundLayer, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.14), Color3.fromRGB(196, 206, 220), 19)
	local fgRailAccent = makeBox(foregroundLayer, UDim2.fromScale(0, 0.14), UDim2.fromScale(1, 0.05), Color3.fromRGB(145, 156, 172), 19)
	for fi = 0, 23 do
		local tick = makeBox(foregroundLayer, UDim2.fromScale(fi * 0.06, 0.02), UDim2.fromScale(0.012, 0.14), Color3.fromRGB(110, 118, 134), 20)
		table.insert(fgTicks, tick)
	end

	-----------------------------------------------------------------
	-- 3. POOLED 2D PIXEL PARTICLE SYSTEMS (Zero per-frame allocations!)
	-----------------------------------------------------------------
	type SmokeParticle = {
		Frame: Frame,
		Active: boolean,
		X: number,
		Y: number,
		VX: number,
		VY: number,
		Size: number,
		Age: number,
		MaxAge: number,
	}
	local smokePool: { SmokeParticle } = {}
	for i = 1, 36 do
		local f = makeBox(particleLayer, UDim2.fromOffset(-50, -50), UDim2.fromOffset(10, 10), Color3.fromRGB(232, 236, 246), 22, 0.2, "Smoke_" .. i)
		f.Visible = false
		table.insert(smokePool, { Frame = f, Active = false, X = 0, Y = 0, VX = 0, VY = 0, Size = 10, Age = 0, MaxAge = 0.6 })
	end
	local smokeCursor = 1
	local smokeSpawnAccum = 0
	local playerSmokeTint: Color3? = nil

	-- Pooled 2D Skid Marks Ring Buffer (strictly capped at 80 segments for 60fps mobile!)
	type SkidMark = { Frame: Frame, Active: boolean, WorldX: number, LaneYFrac: number, LengthFt: number }
	local SKID_POOL_SIZE = 80
	local skidPool: { SkidMark } = {}
	for i = 1, SKID_POOL_SIZE do
		local sf = makeBox(roadLayer, UDim2.fromOffset(-100, 0), UDim2.fromOffset(18, 4), Color3.fromRGB(18, 20, 24), 7, 0.32, "Skid_" .. i)
		sf.Visible = false
		table.insert(skidPool, { Frame = sf, Active = false, WorldX = 0, LaneYFrac = 0.72, LengthFt = 3.0 })
	end
	local skidCursor = 1
	local lastPlayerSkidX = -999
	local lastAISkidX = -999

	local function clearSkidMarks()
		for _, sm in ipairs(skidPool) do
			sm.Active = false
			sm.Frame.Visible = false
		end
		lastPlayerSkidX = -999
		lastAISkidX = -999
	end

	-- Pooled Wet Puddle Reflections (visible only during Rain)
	local puddlePool: { { Frame: Frame, BaseX: number, YFrac: number, W: number } } = {}
	for i = 1, 12 do
		local pw = 36 + (i % 4) * 18
		local pf = makeBox(roadLayer, UDim2.fromScale(0, 0), UDim2.fromOffset(pw, 5), Color3.fromRGB(110, 165, 225), 7, 0.68, "Puddle_" .. i)
		pf.Visible = false
		table.insert(puddlePool, {
			Frame = pf,
			BaseX = (i - 1) * 0.14 + 0.03,
			YFrac = if i % 2 == 0 then 0.74 else 0.34,
			W = pw,
		})
	end

	-- Atmospheric Rain Mist / Night Tint Overlay
	local weatherOverlay = makeBox(weatherLayer, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.fromRGB(18, 28, 46), 25, 1, "WeatherTint")
	weatherOverlay.Visible = false
	local nightOverrideActive = false

	local function getSkidColor(): (Color3, number)
		if activeWeatherType == "Rain" then
			return Color3.fromRGB(22, 36, 58), 0.38
		elseif activeWeatherType == "Snow" then
			return Color3.fromRGB(165, 182, 204), 0.35
		elseif activeWeatherType == "Dust" then
			return Color3.fromRGB(178, 162, 134), 0.38
		end
		return Color3.fromRGB(16, 18, 22), 0.28
	end

	local function dropSkidMark(worldX: number, laneYFrac: number, lengthFt: number)
		local sm = skidPool[skidCursor]
		skidCursor = (skidCursor % SKID_POOL_SIZE) + 1
		sm.Active = true
		sm.WorldX = worldX
		sm.LaneYFrac = laneYFrac
		sm.LengthFt = lengthFt
		local col, trans = getSkidColor()
		sm.Frame.BackgroundColor3 = col
		sm.Frame.BackgroundTransparency = trans
		sm.Frame.Visible = true
	end

	local function spawnSmoke(screenX: number, screenY: number, speedPxSec: number, isGarage: boolean, usePlayerTint: boolean?, tireTemp: number?, isWaterSpray: boolean?)
		local p = smokePool[smokeCursor]
		smokeCursor = (smokeCursor % #smokePool) + 1
		p.Active = true
		p.X = screenX + (math.random() - 0.5) * 10
		p.Y = screenY + (math.random() - 0.5) * 6
		p.VX = -(math.max(95, speedPxSec * 0.45) + math.random() * 65)
		p.VY = -(if isWaterSpray then (38 + math.random() * 44) else (24 + math.random() * 38))
		local tempScale = if tireTemp then math.clamp(0.75 + ((tireTemp - 25) / 95) * 0.65, 0.75, 1.45) else 1.0
		p.Size = (if isGarage then (10 + math.random() * 8) else (8 + math.random() * 8)) * tempScale
		p.Age = 0
		p.MaxAge = if isWaterSpray then (0.28 + math.random() * 0.22) else (0.42 + math.random() * 0.34)
		p.Frame.Parent = if isGarage then garageView else particleLayer
		p.Frame.ZIndex = if isGarage then 18 else 22
		p.Frame.Visible = true
		if isWaterSpray then
			p.Frame.BackgroundColor3 = Color3.fromRGB(175, 220, 255)
		elseif usePlayerTint and playerSmokeTint then
			local j = math.random(-14, 14)
			p.Frame.BackgroundColor3 = Color3.fromRGB(
				math.clamp(math.floor(playerSmokeTint.R * 255 + j), 0, 255),
				math.clamp(math.floor(playerSmokeTint.G * 255 + j), 0, 255),
				math.clamp(math.floor(playerSmokeTint.B * 255 + j), 0, 255)
			)
		else
			local heatDarken = if tireTemp and tireTemp > 75 then 24 else 0
			local shadeVal = math.random(218 - heatDarken, 248 - math.floor(heatDarken * 0.5))
			p.Frame.BackgroundColor3 = Color3.fromRGB(shadeVal, shadeVal + 2, math.min(255, shadeVal + 6))
		end
	end

	type SparkParticle = {
		Frame: Frame,
		Active: boolean,
		X: number,
		Y: number,
		VX: number,
		VY: number,
		Age: number,
		MaxAge: number,
	}
	local sparkPool: { SparkParticle } = {}
	for i = 1, 20 do
		local f = makeBox(particleLayer, UDim2.fromOffset(-50, -50), UDim2.fromOffset(8, 4), Color3.fromRGB(255, 210, 75), 23, 0, "Spark_" .. i)
		f.Visible = false
		table.insert(sparkPool, { Frame = f, Active = false, X = 0, Y = 0, VX = 0, VY = 0, Age = 0, MaxAge = 0.25 })
	end
	local sparkCursor = 1

	local function spawnSpark(screenX: number, screenY: number, isNos: boolean, isGarage: boolean)
		local p = sparkPool[sparkCursor]
		sparkCursor = (sparkCursor % #sparkPool) + 1
		p.Active = true
		p.X = screenX
		p.Y = screenY + (math.random() - 0.5) * 6
		p.VX = -(240 + math.random() * 240)
		p.VY = (math.random() - 0.5) * 55
		p.Age = 0
		p.MaxAge = 0.14 + math.random() * 0.14
		p.Frame.Parent = if isGarage then garageView else particleLayer
		p.Frame.ZIndex = if isGarage then 19 else 23
		p.Frame.Visible = true
		if isNos then
			p.Frame.BackgroundColor3 = if math.random() > 0.4 then Color3.fromRGB(70, 215, 255) else Color3.fromRGB(230, 252, 255)
		else
			p.Frame.BackgroundColor3 = if math.random() > 0.45 then Color3.fromRGB(255, 165, 38) else Color3.fromRGB(255, 238, 125)
		end
	end

	-- High-speed pixel motion lines (appear at > 115 MPH or during NOS!)
	type SpeedLine = { Frame: Frame, X: number, Y: number, Len: number, Speed: number }
	local speedLines: { SpeedLine } = {}
	for i = 1, 10 do
		local f = makeBox(particleLayer, UDim2.fromScale(1.2, 0.2), UDim2.fromOffset(70, 2), Color3.fromRGB(240, 248, 255), 24, 0.65, "SpeedLine_" .. i)
		f.Visible = false
		table.insert(speedLines, {
			Frame = f,
			X = math.random(),
			Y = 0.15 + math.random() * 0.65,
			Len = 45 + math.random() * 85,
			Speed = 1.8 + math.random() * 1.4,
		})
	end

	-- Pooled 2D Pixel Weather (Snow / Rain / Dust)
	type WeatherDrop = { Frame: Frame, X: number, Y: number, SpeedX: number, SpeedY: number }
	local weatherDrops: { WeatherDrop } = {}
	local activeWeatherType = "Clear"
	for i = 1, 48 do
		local f = makeBox(weatherLayer, UDim2.fromScale(0, 0), UDim2.fromOffset(4, 4), Color3.fromRGB(246, 250, 255), 26, 0.2, "Weather_" .. i)
		f.Visible = false
		table.insert(weatherDrops, {
			Frame = f,
			X = math.random(),
			Y = math.random(),
			SpeedX = 0.15 + math.random() * 0.25,
			SpeedY = 0.25 + math.random() * 0.35,
		})
	end

	local function configureWeather(wType: string, isNightOv: boolean?)
		activeWeatherType = wType
		nightOverrideActive = (isNightOv == true)
		local isRain = (wType == "Rain")
		for _, pd in ipairs(puddlePool) do
			pd.Frame.Visible = isRain
		end
		if isRain then
			weatherOverlay.BackgroundColor3 = Color3.fromRGB(20, 34, 56)
			weatherOverlay.BackgroundTransparency = 0.84
			weatherOverlay.Visible = true
		elseif nightOverrideActive then
			weatherOverlay.BackgroundColor3 = Color3.fromRGB(10, 14, 30)
			weatherOverlay.BackgroundTransparency = 0.62
			weatherOverlay.Visible = true
		else
			weatherOverlay.Visible = false
		end
		for _, wd in ipairs(weatherDrops) do
			wd.X = math.random()
			wd.Y = math.random()
			if wType == "Snow" then
				local sz = math.random(3, 6)
				wd.Frame.Size = UDim2.fromOffset(sz, sz)
				wd.Frame.BackgroundColor3 = Color3.fromRGB(245, 250, 255)
				wd.Frame.BackgroundTransparency = 0.18
				wd.Frame.Rotation = 0
				wd.SpeedX = 0.08 + math.random() * 0.12
				wd.SpeedY = 0.18 + math.random() * 0.20
				wd.Frame.Visible = true
			elseif wType == "Rain" then
				wd.Frame.Size = UDim2.fromOffset(2, math.random(12, 20))
				wd.Frame.BackgroundColor3 = Color3.fromRGB(165, 210, 255)
				wd.Frame.BackgroundTransparency = 0.32
				wd.Frame.Rotation = 16
				wd.SpeedX = 0.28 + math.random() * 0.22
				wd.SpeedY = 1.25 + math.random() * 0.55
				wd.Frame.Visible = true
			elseif wType == "Dust" then
				local sz = math.random(4, 8)
				wd.Frame.Size = UDim2.fromOffset(sz * 2, sz)
				wd.Frame.BackgroundColor3 = Color3.fromRGB(242, 224, 186)
				wd.Frame.BackgroundTransparency = 0.62
				wd.Frame.Rotation = 0
				wd.SpeedX = 0.45 + math.random() * 0.35
				wd.SpeedY = (math.random() - 0.5) * 0.06
				wd.Frame.Visible = true
			else
				wd.Frame.Visible = false
			end
		end
	end

	-----------------------------------------------------------------
	-- 4. BIOME SCENERY BUILDERS (Pure 2D Pixel Parallax!)
	-----------------------------------------------------------------
	local function clearChildren(container: Instance)
		for _, ch in ipairs(container:GetChildren()) do
			ch:Destroy()
		end
	end

	local function registerScroll(frame: Frame, baseX: number, period: number, factor: number)
		table.insert(scrollItems, {
			Frame = frame,
			BaseX = baseX,
			Period = period,
			Factor = factor,
		})
	end

	local function buildWorldLandmarks(track: any)
		clearChildren(landmarkLayer)
		table.clear(worldLandmarks)
		treeBulbs = {}

		local pal = track.Palette
		local accentCol = rgb(pal.Accent, Color3.fromRGB(45, 130, 215))

		-- Pre-Stage Burnout Box Water/Rubber Pad (X = -26..-8 ft, width 18 ft)
		local bPad = makeBox(landmarkLayer, UDim2.fromOffset(0, 0), UDim2.fromScale(0.12, 0.24), Color3.fromRGB(28, 36, 48), 7, 0.24, "BurnoutPad")
		makeBox(bPad, UDim2.fromScale(0, 0), UDim2.fromScale(0.06, 1), Color3.fromRGB(255, 185, 45), 8)
		makeBox(bPad, UDim2.fromScale(0.94, 0), UDim2.fromScale(0.06, 1), Color3.fromRGB(255, 185, 45), 8)
		makePixelLabel(bPad, UDim2.fromScale(0.10, 0.42), UDim2.fromScale(0.80, 0.16), "BURNOUT", Color3.fromRGB(215, 226, 244), 8)
		burnoutPadFrame = bPad

		-- VHT Sticky Launch Pad on Pro Dragway (X = 0..330 ft)
		if track.Biome == "Dragway" then
			local vPad = makeBox(landmarkLayer, UDim2.fromOffset(0, 0), UDim2.fromOffset(100, 100), Color3.fromRGB(16, 18, 22), 6, 0.35, "VHTPad")
			vhtPadFrame = vPad
		else
			vhtPadFrame = nil
		end

		-- Distance Milestone Signs & Road Lines
		local milestones = {
			{ X = 0, Label = "START", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(22, 128, 74), Line = Color3.fromRGB(248, 250, 255) },
			{ X = 60, Label = "60 FT", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(26, 114, 74), Line = Color3.fromRGB(228, 236, 248) },
			{ X = 330, Label = "330 FT", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(26, 114, 74), Line = Color3.fromRGB(228, 236, 248) },
			{ X = 660, Label = "1/8 MI", Color = Color3.fromRGB(255, 240, 120), Bg = Color3.fromRGB(24, 88, 152), Line = Color3.fromRGB(115, 205, 255) },
			{ X = 1000, Label = "1000 FT", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(26, 114, 74), Line = Color3.fromRGB(228, 236, 248) },
			{ X = 1320, Label = "1/4 MI", Color = Color3.fromRGB(255, 240, 120), Bg = Color3.fromRGB(185, 38, 52), Line = Color3.fromRGB(255, 95, 110) },
			{ X = 2640, Label = "1/2 MI", Color = Color3.fromRGB(255, 240, 120), Bg = Color3.fromRGB(145, 48, 175), Line = Color3.fromRGB(215, 115, 255) },
			{ X = 3960, Label = "3/4 MI", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(48, 96, 148), Line = Color3.fromRGB(228, 236, 248) },
			{ X = 5280, Label = "1 MILE", Color = Color3.fromRGB(255, 235, 90), Bg = Color3.fromRGB(215, 72, 32), Line = Color3.fromRGB(255, 140, 60) },
		}
		for _, m in ipairs(milestones) do
			local holder = Instance.new("Frame")
			holder.Name = "Milestone_" .. m.Label
			holder.BackgroundTransparency = 1
			holder.BorderSizePixel = 0
			holder.Size = UDim2.new(0, 68, 1, 0)
			holder.AnchorPoint = Vector2.new(0.5, 0)
			holder.Visible = false
			holder.ZIndex = 8
			holder.Parent = landmarkLayer

			-- Painted line across the asphalt roadbed (Y = 0.48..0.74)
			local lineW = if m.X == 0 then 6 else 4
			makeBox(holder, UDim2.new(0.5, -math.floor(lineW / 2), 0.482, 0), UDim2.new(0, lineW, 0.252, 0), m.Line, 7, 0.15)
			-- Roadside sign post + pixel board above north curb
			makeBox(holder, UDim2.new(0.5, -2, 0.39, 0), UDim2.new(0, 4, 0.085, 0), Color3.fromRGB(152, 162, 178), 8)
			local board = makeBox(holder, UDim2.new(0.5, -30, 0.35, 0), UDim2.new(0, 60, 0, 22), m.Bg, 9)
			local bs = Instance.new("UIStroke")
			bs.Color = Color3.fromRGB(236, 242, 252)
			bs.Thickness = 2
			bs.LineJoinMode = Enum.LineJoinMode.Miter
			bs.Parent = board
			makePixelLabel(board, UDim2.fromScale(0.05, 0.08), UDim2.fromScale(0.90, 0.84), m.Label, m.Color, 10)

			table.insert(worldLandmarks, { Frame = holder, WorldX = m.X })
		end

		-- Live Trackside Pixel Christmas Tree at X = 11 ft!
		local treeHolder = Instance.new("Frame")
		treeHolder.Name = "TrackChristmasTree"
		treeHolder.BackgroundTransparency = 1
		treeHolder.BorderSizePixel = 0
		treeHolder.Size = UDim2.new(0, 32, 1, 0)
		treeHolder.AnchorPoint = Vector2.new(0.5, 0)
		treeHolder.ZIndex = 9
		treeHolder.Parent = landmarkLayer

		makeBox(treeHolder, UDim2.new(0.5, -3, 0.34, 0), UDim2.new(0, 6, 0.135, 0), Color3.fromRGB(98, 106, 122), 8)
		local head = makeBox(treeHolder, UDim2.new(0.5, -10, 0.27, 0), UDim2.new(0, 20, 0.11, 0), Color3.fromRGB(22, 26, 36), 9)
		local hs = Instance.new("UIStroke")
		hs.Color = Color3.fromRGB(72, 82, 104)
		hs.Thickness = 2
		hs.LineJoinMode = Enum.LineJoinMode.Miter
		hs.Parent = head

		local function makeTreeBulb(yFrac: number)
			return makeBox(head, UDim2.fromScale(0.24, yFrac), UDim2.fromScale(0.52, 0.14), Color3.fromRGB(48, 46, 40), 10)
		end
		treeBulbs.Amber1 = makeTreeBulb(0.08)
		treeBulbs.Amber2 = makeTreeBulb(0.26)
		treeBulbs.Amber3 = makeTreeBulb(0.44)
		treeBulbs.Green = makeTreeBulb(0.62)
		treeBulbs.Red = makeTreeBulb(0.80)
		table.insert(worldLandmarks, { Frame = treeHolder, WorldX = 11 })

		-- Checkered Finish Line & Overhead Pixel Gantry (dynamically placed at active TargetDistFt!)
		local gantry = Instance.new("Frame")
		gantry.Name = "FinishGantry"
		gantry.BackgroundTransparency = 1
		gantry.BorderSizePixel = 0
		gantry.Size = UDim2.new(0, 86, 1, 0)
		gantry.AnchorPoint = Vector2.new(0.5, 0)
		gantry.Visible = false
		gantry.ZIndex = 9
		gantry.Parent = landmarkLayer

		-- Checkered finish strip across both road lanes
		local checkCol = makeBox(gantry, UDim2.new(0.5, -7, 0.48, 0), UDim2.new(0, 14, 0.258, 0), Color3.fromRGB(24, 26, 34), 7, 0, "FinishChecks")
		for row = 0, 11 do
			local c1 = if (row % 2 == 0) then Color3.fromRGB(248, 250, 255) else Color3.fromRGB(24, 26, 34)
			local c2 = if (row % 2 == 0) then Color3.fromRGB(24, 26, 34) else Color3.fromRGB(248, 250, 255)
			makeBox(checkCol, UDim2.fromScale(0, row / 12), UDim2.fromScale(0.5, 1 / 12), c1, 8)
			makeBox(checkCol, UDim2.fromScale(0.5, row / 12), UDim2.fromScale(0.5, 1 / 12), c2, 8)
		end
		finishCheckCol = checkCol

		-- Tall steel gantry tower & overhead glowing banner
		makeBox(gantry, UDim2.new(0.5, -8, 0.21, 0), UDim2.new(0, 16, 0.27, 0), Color3.fromRGB(148, 158, 174), 8)
		makeBox(gantry, UDim2.new(0.5, -4, 0.21, 0), UDim2.new(0, 8, 0.27, 0), Color3.fromRGB(112, 122, 138), 8)
		local banner = makeBox(gantry, UDim2.new(0.5, -42, 0.19, 0), UDim2.new(0, 84, 0, 28), Color3.fromRGB(18, 22, 34), 10)
		local gStroke = Instance.new("UIStroke")
		gStroke.Color = accentCol
		gStroke.Thickness = 3
		gStroke.LineJoinMode = Enum.LineJoinMode.Miter
		gStroke.Parent = banner
		makePixelLabel(banner, UDim2.fromScale(0.06, 0.12), UDim2.fromScale(0.88, 0.76), "FINISH", Color3.fromRGB(255, 226, 76), 11)

		finishGantryFrame = gantry
		table.insert(worldLandmarks, { Frame = gantry, WorldX = 1320, IsFinish = true })
	end

	local function loadBiomeVisuals(track: any)
		currentTrack = track
		clearChildren(skyLayer)
		clearChildren(farLayer)
		clearChildren(midLayer)
		clearChildren(nearPropLayer)
		table.clear(scrollItems)

		local biome = track.Biome or "Alpine"
		local pal = track.Palette
		local skySpec = BIOME_SKIES[biome] or BIOME_SKIES.Alpine

		-- 1. 5-Band Pixel Sky Gradient
		local bandCount = #skySpec.Bands
		for bi, col in ipairs(skySpec.Bands) do
			makeBox(skyLayer, UDim2.fromScale(0, (bi - 1) / bandCount), UDim2.fromScale(1, (1 / bandCount) + 0.005), col, 1)
		end

		-- Stars (night) / Sun or Moon / Pixel Clouds
		if skySpec.HasStars then
			local rng = Random.new(1337)
			for _ = 1, 28 do
				local sz = if rng:NextNumber() > 0.7 then 4 else 2
				makeBox(
					skyLayer,
					UDim2.fromScale(rng:NextNumber(0.02, 0.98), rng:NextNumber(0.06, 0.52)),
					UDim2.fromOffset(sz, sz),
					Color3.fromRGB(232, 238, 255),
					2,
					rng:NextNumber(0.1, 0.55)
				)
			end
		end
		if skySpec.SunColor then
			local sunY = if biome == "Bridge" then 0.56 elseif biome == "Expressway" then 0.18 else 0.16
			local sunX = if biome == "Bridge" then 0.72 else 0.80
			local sunSize = if biome == "Bridge" then 66 else 36
			makeBox(skyLayer, UDim2.new(sunX, -sunSize / 2 - 6, sunY, -sunSize / 2 - 6), UDim2.fromOffset(sunSize + 12, sunSize + 12), skySpec.SunColor, 2, 0.72)
			makeBox(skyLayer, UDim2.new(sunX, -sunSize / 2, sunY, -sunSize / 2), UDim2.fromOffset(sunSize, sunSize), skySpec.SunColor, 2, 0)
		end
		if skySpec.CloudColor then
			local rng = Random.new(2026)
			local period = 1.6
			for ci = 0, 5 do
				local cx = ci * (period / 6) + rng:NextNumber(-0.04, 0.04)
				local cy = rng:NextNumber(0.12, 0.42)
				local cw = rng:NextNumber(0.09, 0.16)
				local cloud = Instance.new("Frame")
				cloud.BackgroundTransparency = 1
				cloud.BorderSizePixel = 0
				cloud.Position = UDim2.fromScale(cx, cy)
				cloud.Size = UDim2.fromScale(cw, 0.10)
				cloud.ZIndex = 2
				cloud.Parent = skyLayer
				makeBox(cloud, UDim2.fromScale(0.15, 0), UDim2.fromScale(0.65, 0.55), skySpec.CloudColor, 2, 0.15)
				makeBox(cloud, UDim2.fromScale(0, 0.38), UDim2.fromScale(1, 0.55), skySpec.CloudColor, 2, 0.10)
				registerScroll(cloud, cx, period, 0.025)
			end
		end

		-- 2. Road & Foreground Biome Palette
		roadLayer.BackgroundColor3 = rgb(pal.Asphalt, Color3.fromRGB(74, 78, 86))
		laneWearAI.BackgroundColor3 = rgb(pal.LaneWear, Color3.fromRGB(62, 66, 74))
		laneWearPlayer.BackgroundColor3 = rgb(pal.LaneWear, Color3.fromRGB(62, 66, 74))
		roadShoulderN.BackgroundColor3 = rgb(pal.Shoulder, Color3.fromRGB(88, 93, 102))
		roadShoulderS.BackgroundColor3 = rgb(pal.Shoulder, Color3.fromRGB(88, 93, 102))
		local lineCol = rgb(pal.Line, Color3.fromRGB(244, 248, 255))
		roadEdgeN.BackgroundColor3 = lineCol
		roadEdgeS.BackgroundColor3 = lineCol
		for _, dash in ipairs(roadDashes) do
			dash.BackgroundColor3 = lineCol
		end

		foregroundLayer.BackgroundColor3 = rgb(pal.Ground, Color3.fromRGB(226, 236, 248))
		fgTopRail.BackgroundColor3 = rgb(pal.Rail, Color3.fromRGB(206, 216, 228))
		fgRailAccent.BackgroundColor3 = if biome == "Expressway" then Color3.fromRGB(255, 65, 185) else rgb(pal.Accent, Color3.fromRGB(145, 156, 172))

		-- Continuous North Barrier along top edge of road inside nearPropLayer
		local barrierCol = rgb(pal.Rail, Color3.fromRGB(196, 206, 220))
		makeBox(nearPropLayer, UDim2.fromScale(0, 0.72), UDim2.fromScale(1, 0.28), Color3.fromRGB(36, 40, 50), 4)
		makeBox(nearPropLayer, UDim2.fromScale(0, 0.76), UDim2.fromScale(1, 0.14), barrierCol, 4)
		if biome == "Expressway" then
			makeBox(nearPropLayer, UDim2.fromScale(0, 0.72), UDim2.fromScale(1, 0.05), Color3.fromRGB(60, 225, 255), 5)
		elseif biome == "Dragway" then
			makeBox(nearPropLayer, UDim2.fromScale(0, 0.78), UDim2.fromScale(1, 0.06), Color3.fromRGB(225, 48, 62), 5)
		elseif biome == "Harbor" then
			makeBox(nearPropLayer, UDim2.fromScale(0, 0.72), UDim2.fromScale(1, 0.06), Color3.fromRGB(245, 188, 38), 5)
		elseif biome == "Alpine" then
			makeBox(nearPropLayer, UDim2.fromScale(0, 0.64), UDim2.fromScale(1, 0.12), Color3.fromRGB(242, 248, 255), 5)
		end

		-- 3. Far Parallax (0.08x), Mid Parallax (0.34x), Near Roadside Props (1.0x) per Biome!
		if biome == "Alpine" then
			-- Far: Stepped pixel snow-capped alpine mountain range
			local rng = Random.new(42069)
			local farPeriod = 2.0
			for i = 0, 9 do
				local mx = i * (farPeriod / 10)
				local mh = rng:NextNumber(0.45, 0.88)
				local mw = rng:NextNumber(0.18, 0.28)
				local peak = Instance.new("Frame")
				peak.BackgroundTransparency = 1
				peak.BorderSizePixel = 0
				peak.Position = UDim2.fromScale(mx, 1 - mh)
				peak.Size = UDim2.fromScale(mw, mh)
				peak.ZIndex = 2
				peak.Parent = farLayer
				local baseShade = rng:NextInteger(142, 168)
				local mCol = Color3.fromRGB(baseShade, baseShade + 16, baseShade + 34)
				local mShad = Color3.fromRGB(baseShade - 22, baseShade - 8, baseShade + 12)
				-- Stepped pixel pyramid silhouette
				makeBox(peak, UDim2.fromScale(0.0, 0.55), UDim2.fromScale(1.0, 0.45), mCol, 2)
				makeBox(peak, UDim2.fromScale(0.16, 0.28), UDim2.fromScale(0.68, 0.35), mCol, 2)
				makeBox(peak, UDim2.fromScale(0.32, 0.08), UDim2.fromScale(0.36, 0.25), Color3.fromRGB(240, 246, 255), 3)
				makeBox(peak, UDim2.fromScale(0.42, 0.0), UDim2.fromScale(0.16, 0.12), Color3.fromRGB(248, 252, 255), 3)
				makeBox(peak, UDim2.fromScale(0.55, 0.30), UDim2.fromScale(0.30, 0.70), mShad, 2, 0.45)
				registerScroll(peak, mx, farPeriod, 0.08)
			end
			-- Mid: Snow-capped pixel pines!
			local midPeriod = 1.8
			for i = 0, 15 do
				local tx = i * (midPeriod / 16) + rng:NextNumber(-0.02, 0.02)
				local sc = rng:NextNumber(0.75, 1.15)
				local tree = Instance.new("Frame")
				tree.BackgroundTransparency = 1
				tree.BorderSizePixel = 0
				tree.Position = UDim2.fromScale(tx, 1 - 0.56 * sc)
				tree.Size = UDim2.fromScale(0.06 * sc, 0.56 * sc)
				tree.ZIndex = 3
				tree.Parent = midLayer
				makeBox(tree, UDim2.fromScale(0.40, 0.72), UDim2.fromScale(0.20, 0.28), Color3.fromRGB(84, 62, 50), 3)
				makeBox(tree, UDim2.fromScale(0.05, 0.52), UDim2.fromScale(0.90, 0.24), Color3.fromRGB(44, 78, 70), 3)
				makeBox(tree, UDim2.fromScale(0.08, 0.49), UDim2.fromScale(0.84, 0.08), Color3.fromRGB(242, 248, 255), 4)
				makeBox(tree, UDim2.fromScale(0.16, 0.28), UDim2.fromScale(0.68, 0.25), Color3.fromRGB(48, 86, 76), 3)
				makeBox(tree, UDim2.fromScale(0.20, 0.25), UDim2.fromScale(0.60, 0.08), Color3.fromRGB(242, 248, 255), 4)
				makeBox(tree, UDim2.fromScale(0.30, 0.06), UDim2.fromScale(0.40, 0.22), Color3.fromRGB(54, 94, 82), 3)
				makeBox(tree, UDim2.fromScale(0.34, 0.02), UDim2.fromScale(0.32, 0.08), Color3.fromRGB(246, 250, 255), 4)
				registerScroll(tree, tx, midPeriod, 0.34)
			end
			-- Near: Tall snowy highway streetlamps
			local nearPeriod = 1.6
			for i = 0, 4 do
				local px = i * (nearPeriod / 5)
				local pole = Instance.new("Frame")
				pole.BackgroundTransparency = 1
				pole.BorderSizePixel = 0
				pole.Position = UDim2.fromScale(px, 0.04)
				pole.Size = UDim2.fromScale(0.04, 0.82)
				pole.ZIndex = 4
				pole.Parent = nearPropLayer
				makeBox(pole, UDim2.fromScale(0.15, 0.06), UDim2.fromScale(0.16, 0.94), Color3.fromRGB(165, 176, 192), 4)
				makeBox(pole, UDim2.fromScale(0.15, 0.04), UDim2.fromScale(0.75, 0.06), Color3.fromRGB(165, 176, 192), 4)
				makeBox(pole, UDim2.fromScale(0.55, 0.09), UDim2.fromScale(0.40, 0.07), Color3.fromRGB(245, 252, 255), 5)
				registerScroll(pole, px, nearPeriod, 1.0)
			end
		elseif biome == "Harbor" then
			-- Far: Shimmering dark water + red towering port cranes!
			makeBox(farLayer, UDim2.fromScale(0, 0.72), UDim2.fromScale(1, 0.28), Color3.fromRGB(14, 24, 42), 2)
			local farPeriod = 2.0
			for i = 0, 3 do
				local cx = i * (farPeriod / 4)
				local crane = Instance.new("Frame")
				crane.BackgroundTransparency = 1
				crane.BorderSizePixel = 0
				crane.Position = UDim2.fromScale(cx, 0.08)
				crane.Size = UDim2.fromScale(0.26, 0.88)
				crane.ZIndex = 2
				crane.Parent = farLayer
				local cCol = Color3.fromRGB(185, 62, 42)
				makeBox(crane, UDim2.fromScale(0.18, 0.16), UDim2.fromScale(0.07, 0.84), cCol, 2)
				makeBox(crane, UDim2.fromScale(0.56, 0.16), UDim2.fromScale(0.07, 0.84), cCol, 2)
				makeBox(crane, UDim2.fromScale(0.02, 0.24), UDim2.fromScale(0.94, 0.08), cCol, 3)
				makeBox(crane, UDim2.fromScale(0.18, 0.08), UDim2.fromScale(0.06, 0.07), Color3.fromRGB(255, 55, 55), 4) -- Red beacon
				registerScroll(crane, cx, farPeriod, 0.10)
			end
			-- Mid: Stacked colorful shipping containers
			local contPal = {
				Color3.fromRGB(182, 48, 44),
				Color3.fromRGB(38, 92, 162),
				Color3.fromRGB(204, 108, 34),
				Color3.fromRGB(40, 128, 104),
				Color3.fromRGB(114, 122, 136),
			}
			local rng = Random.new(88101)
			local midPeriod = 2.0
			for i = 0, 9 do
				local sx = i * (midPeriod / 10)
				local stack = Instance.new("Frame")
				stack.BackgroundTransparency = 1
				stack.BorderSizePixel = 0
				stack.Position = UDim2.fromScale(sx, 0.34)
				stack.Size = UDim2.fromScale(0.17, 0.66)
				stack.ZIndex = 3
				stack.Parent = midLayer
				local col1 = contPal[rng:NextInteger(1, #contPal)]
				makeBox(stack, UDim2.fromScale(0.04, 0.50), UDim2.fromScale(0.92, 0.50), col1, 3)
				makeBox(stack, UDim2.fromScale(0.04, 0.50), UDim2.fromScale(0.92, 0.08), Color3.fromRGB(20, 24, 32), 4, 0.5)
				if rng:NextNumber() > 0.35 then
					local col2 = contPal[rng:NextInteger(1, #contPal)]
					makeBox(stack, UDim2.fromScale(0.08, 0.04), UDim2.fromScale(0.86, 0.46), col2, 3)
				end
				registerScroll(stack, sx, midPeriod, 0.38)
			end
			-- Near: Sodium floodlight poles with warm amber pixel glow cones
			local nearPeriod = 1.8
			for i = 0, 4 do
				local px = i * (nearPeriod / 5)
				local pole = Instance.new("Frame")
				pole.BackgroundTransparency = 1
				pole.BorderSizePixel = 0
				pole.Position = UDim2.fromScale(px, 0)
				pole.Size = UDim2.fromScale(0.10, 0.86)
				pole.ZIndex = 4
				pole.Parent = nearPropLayer
				makeBox(pole, UDim2.fromScale(0.45, 0.08), UDim2.fromScale(0.08, 0.92), Color3.fromRGB(98, 106, 122), 4)
				makeBox(pole, UDim2.fromScale(0.28, 0.04), UDim2.fromScale(0.44, 0.08), Color3.fromRGB(255, 196, 88), 5)
				makeBox(pole, UDim2.fromScale(0.06, 0.12), UDim2.fromScale(0.88, 0.72), Color3.fromRGB(255, 190, 82), 4, 0.88)
				registerScroll(pole, px, nearPeriod, 1.0)
			end
		elseif biome == "Expressway" then
			-- Far: Midnight Tokyo Neon Skyscraper Skyline!
			local neonCols = {
				Color3.fromRGB(255, 65, 185),
				Color3.fromRGB(60, 225, 255),
				Color3.fromRGB(255, 198, 52),
				Color3.fromRGB(108, 255, 145),
			}
			local rng = Random.new(90909)
			local farPeriod = 2.0
			for i = 0, 13 do
				local bx = i * (farPeriod / 14)
				local bh = rng:NextNumber(0.40, 0.96)
				local bw = rng:NextNumber(0.09, 0.14)
				local tower = Instance.new("Frame")
				tower.BackgroundTransparency = 1
				tower.BorderSizePixel = 0
				tower.Position = UDim2.fromScale(bx, 1 - bh)
				tower.Size = UDim2.fromScale(bw, bh)
				tower.ZIndex = 2
				tower.Parent = farLayer
				local sh = rng:NextInteger(18, 32)
				makeBox(tower, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.fromRGB(sh, sh + 4, sh + 18), 2)
				local crownCol = neonCols[rng:NextInteger(1, #neonCols)]
				makeBox(tower, UDim2.fromScale(0.06, 0.02), UDim2.fromScale(0.88, 0.04), crownCol, 3)
				-- Lit pixel window rows
				for wr = 1, 5 do
					if rng:NextNumber() > 0.25 then
						local wCol = if rng:NextNumber() > 0.7 then crownCol else Color3.fromRGB(255, 232, 168)
						makeBox(tower, UDim2.fromScale(0.14, 0.12 + wr * 0.14), UDim2.fromScale(0.72, 0.04), wCol, 3, 0.18)
					end
				end
				registerScroll(tower, bx, farPeriod, 0.10)
			end
			-- Mid: Glowing Neon Highway Billboards!
			local billWords = { "APEX", "TURBO", "WANGAN", "NITRO", "BOOST", "STREET" }
			local midPeriod = 2.2
			for i = 0, 5 do
				local bx = i * (midPeriod / 6)
				local nCol = neonCols[(i % #neonCols) + 1]
				local bill = Instance.new("Frame")
				bill.BackgroundTransparency = 1
				bill.BorderSizePixel = 0
				bill.Position = UDim2.fromScale(bx, 0.24)
				bill.Size = UDim2.fromScale(0.16, 0.72)
				bill.ZIndex = 3
				bill.Parent = midLayer
				makeBox(bill, UDim2.fromScale(0.20, 0.56), UDim2.fromScale(0.08, 0.44), Color3.fromRGB(76, 84, 102), 3)
				makeBox(bill, UDim2.fromScale(0.72, 0.56), UDim2.fromScale(0.08, 0.44), Color3.fromRGB(76, 84, 102), 3)
				local panel = makeBox(bill, UDim2.fromScale(0.04, 0.08), UDim2.fromScale(0.92, 0.50), Color3.fromRGB(16, 18, 32), 4)
				local bs = Instance.new("UIStroke")
				bs.Color = nCol
				bs.Thickness = 2
				bs.LineJoinMode = Enum.LineJoinMode.Miter
				bs.Parent = panel
				makePixelLabel(panel, UDim2.fromScale(0.08, 0.14), UDim2.fromScale(0.84, 0.72), billWords[(i % #billWords) + 1], nCol, 5)
				registerScroll(bill, bx, midPeriod, 0.44)
			end
			-- Near: Wangan highway overhead lamps
			local nearPeriod = 1.6
			for i = 0, 4 do
				local px = i * (nearPeriod / 5)
				local pole = Instance.new("Frame")
				pole.BackgroundTransparency = 1
				pole.BorderSizePixel = 0
				pole.Position = UDim2.fromScale(px, 0.04)
				pole.Size = UDim2.fromScale(0.05, 0.80)
				pole.ZIndex = 4
				pole.Parent = nearPropLayer
				makeBox(pole, UDim2.fromScale(0.20, 0.06), UDim2.fromScale(0.14, 0.94), Color3.fromRGB(110, 120, 140), 4)
				makeBox(pole, UDim2.fromScale(0.20, 0.04), UDim2.fromScale(0.72, 0.06), Color3.fromRGB(110, 120, 140), 4)
				makeBox(pole, UDim2.fromScale(0.56, 0.09), UDim2.fromScale(0.36, 0.06), Color3.fromRGB(190, 232, 255), 5)
				registerScroll(pole, px, nearPeriod, 1.0)
			end
		elseif biome == "Bridge" then
			-- Far: Sparkling Pacific Ocean + Sunset Coastal Hills!
			makeBox(farLayer, UDim2.fromScale(0, 0.62), UDim2.fromScale(1, 0.38), Color3.fromRGB(32, 86, 128), 2)
			makeBox(farLayer, UDim2.fromScale(0.58, 0.66), UDim2.fromScale(0.28, 0.08), Color3.fromRGB(255, 206, 120), 2, 0.45)
			makeBox(farLayer, UDim2.fromScale(0.62, 0.78), UDim2.fromScale(0.20, 0.06), Color3.fromRGB(255, 186, 102), 2, 0.55)
			local rng = Random.new(77412)
			local farPeriod = 2.2
			for i = 0, 5 do
				local hx = i * (farPeriod / 6)
				local hh = rng:NextNumber(0.22, 0.44)
				local hill = makeBox(farLayer, UDim2.fromScale(hx, 0.64 - hh), UDim2.fromScale(0.30, hh), Color3.fromRGB(116, 72, 88), 2)
				registerScroll(hill, hx, farPeriod, 0.07)
			end
			-- Mid: Towering Red Golden Gate Suspension Towers & Sweeping Vertical Cables!
			local midPeriod = 2.0
			local towerCol = Color3.fromRGB(198, 62, 48)
			local cableCol = Color3.fromRGB(228, 122, 88)
			for i = 0, 2 do
				local tx = i * (midPeriod / 3)
				local span = Instance.new("Frame")
				span.BackgroundTransparency = 1
				span.BorderSizePixel = 0
				span.Position = UDim2.fromScale(tx, 0)
				span.Size = UDim2.fromScale(midPeriod / 3, 1)
				span.ZIndex = 3
				span.Parent = midLayer
				-- Iconic bridge tower
				makeBox(span, UDim2.fromScale(0.45, 0.04), UDim2.fromScale(0.08, 0.96), towerCol, 4)
				makeBox(span, UDim2.fromScale(0.43, 0.24), UDim2.fromScale(0.12, 0.08), towerCol, 5)
				makeBox(span, UDim2.fromScale(0.43, 0.56), UDim2.fromScale(0.12, 0.08), towerCol, 5)
				makeBox(span, UDim2.fromScale(0.47, 0.0), UDim2.fromScale(0.04, 0.05), Color3.fromRGB(255, 224, 125), 5)
				-- Vertical suspender cables arching up toward tower
				for step = 1, 5 do
					local drop = step * 0.14
					makeBox(span, UDim2.fromScale(0.45 - step * 0.085, 0.12 + drop), UDim2.fromScale(0.012, 0.88 - drop), cableCol, 3)
					makeBox(span, UDim2.fromScale(0.53 + step * 0.085, 0.12 + drop), UDim2.fromScale(0.012, 0.88 - drop), cableCol, 3)
				end
				registerScroll(span, tx, midPeriod, 0.48)
			end
			-- Near: Warm sunset bridge lamps
			local nearPeriod = 1.6
			for i = 0, 4 do
				local px = i * (nearPeriod / 5)
				local pole = Instance.new("Frame")
				pole.BackgroundTransparency = 1
				pole.BorderSizePixel = 0
				pole.Position = UDim2.fromScale(px, 0.16)
				pole.Size = UDim2.fromScale(0.04, 0.72)
				pole.ZIndex = 4
				pole.Parent = nearPropLayer
				makeBox(pole, UDim2.fromScale(0.36, 0.08), UDim2.fromScale(0.16, 0.92), towerCol, 4)
				makeBox(pole, UDim2.fromScale(0.24, 0.02), UDim2.fromScale(0.42, 0.10), Color3.fromRGB(255, 218, 138), 5)
				registerScroll(pole, px, nearPeriod, 1.0)
			end
		elseif biome == "Dragway" then
			-- Far: Stadium floodlight towers & outfield green hills
			makeBox(farLayer, UDim2.fromScale(0, 0.78), UDim2.fromScale(1, 0.22), Color3.fromRGB(68, 118, 62), 2)
			local farPeriod = 2.0
			for i = 0, 4 do
				local sx = i * (farPeriod / 5)
				local stad = Instance.new("Frame")
				stad.BackgroundTransparency = 1
				stad.BorderSizePixel = 0
				stad.Position = UDim2.fromScale(sx, 0.08)
				stad.Size = UDim2.fromScale(0.12, 0.88)
				stad.ZIndex = 2
				stad.Parent = farLayer
				makeBox(stad, UDim2.fromScale(0.44, 0.16), UDim2.fromScale(0.10, 0.84), Color3.fromRGB(152, 160, 174), 2)
				makeBox(stad, UDim2.fromScale(0.18, 0.04), UDim2.fromScale(0.64, 0.16), Color3.fromRGB(255, 252, 236), 3)
				registerScroll(stad, sx, farPeriod, 0.22)
			end
			-- Mid: Packed multi-tier pixel grandstands with colorful pixel crowd!
			local crowdCols = {
				Color3.fromRGB(235, 65, 75),
				Color3.fromRGB(65, 145, 240),
				Color3.fromRGB(250, 210, 55),
				Color3.fromRGB(240, 244, 250),
				Color3.fromRGB(70, 205, 120),
			}
			local rng = Random.new(31337)
			local midPeriod = 2.0
			for i = 0, 4 do
				local gx = i * (midPeriod / 5)
				local stand = Instance.new("Frame")
				stand.BackgroundTransparency = 1
				stand.BorderSizePixel = 0
				stand.Position = UDim2.fromScale(gx, 0.30)
				stand.Size = UDim2.fromScale(0.34, 0.70)
				stand.ZIndex = 3
				stand.Parent = midLayer
				makeBox(stand, UDim2.fromScale(0.02, 0.12), UDim2.fromScale(0.96, 0.88), Color3.fromRGB(132, 140, 156), 3)
				for tier = 0, 3 do
					local ty = 0.20 + tier * 0.19
					makeBox(stand, UDim2.fromScale(0.04, ty + 0.09), UDim2.fromScale(0.92, 0.05), Color3.fromRGB(178, 186, 200), 4)
					for c = 0, 7 do
						local col = crowdCols[rng:NextInteger(1, #crowdCols)]
						makeBox(stand, UDim2.fromScale(0.07 + c * 0.11, ty), UDim2.fromScale(0.07, 0.09), col, 5)
					end
				end
				registerScroll(stand, gx, midPeriod, 0.50)
			end
		elseif biome == "SaltFlats" then
			-- Far: Sun-bleached desert mesas across Bonneville horizon
			makeBox(farLayer, UDim2.fromScale(0, 0.76), UDim2.fromScale(1, 0.24), Color3.fromRGB(242, 238, 228), 2)
			local rng = Random.new(55123)
			local farPeriod = 2.2
			for i = 0, 6 do
				local mx = i * (farPeriod / 7)
				local mh = rng:NextNumber(0.24, 0.46)
				local mw = rng:NextNumber(0.20, 0.32)
				local mesa = Instance.new("Frame")
				mesa.BackgroundTransparency = 1
				mesa.BorderSizePixel = 0
				mesa.Position = UDim2.fromScale(mx, 0.78 - mh)
				mesa.Size = UDim2.fromScale(mw, mh)
				mesa.ZIndex = 2
				mesa.Parent = farLayer
				makeBox(mesa, UDim2.fromScale(0, 0.36), UDim2.fromScale(1, 0.64), Color3.fromRGB(198, 168, 136), 2)
				makeBox(mesa, UDim2.fromScale(0.14, 0.06), UDim2.fromScale(0.72, 0.36), Color3.fromRGB(220, 192, 160), 3)
				registerScroll(mesa, mx, farPeriod, 0.08)
			end
			-- Near: Bonneville orange/yellow speed-trap course flags!
			local nearPeriod = 1.6
			for i = 0, 5 do
				local fx = i * (nearPeriod / 6)
				local flag = Instance.new("Frame")
				flag.BackgroundTransparency = 1
				flag.BorderSizePixel = 0
				flag.Position = UDim2.fromScale(fx, 0.44)
				flag.Size = UDim2.fromScale(0.035, 0.42)
				flag.ZIndex = 4
				flag.Parent = nearPropLayer
				makeBox(flag, UDim2.fromScale(0.20, 0.08), UDim2.fromScale(0.18, 0.92), Color3.fromRGB(235, 92, 34), 4)
				makeBox(flag, UDim2.fromScale(0.38, 0.12), UDim2.fromScale(0.56, 0.28), Color3.fromRGB(255, 214, 52), 5)
				registerScroll(flag, fx, nearPeriod, 1.0)
			end
		end

		buildWorldLandmarks(track)
		clearSkidMarks()
		configureWeather(track.Weather or "Clear", track.IsNightOverride == true)
	end

	-----------------------------------------------------------------
	-- 5. PUBLIC API
	-----------------------------------------------------------------
	local api = {}

	function api.LoadTrack(trackId: string, weatherOverride: string?): any
		local track = GameConfig.ResolveTrackWithWeather(GameConfig.GetTrackById(trackId), weatherOverride)
		loadBiomeVisuals(track)
		return track
	end

	function api.ClearSkidMarks()
		clearSkidMarks()
	end

	function api.GetCurrentTrackId(): string
		return currentTrack.Id
	end

	function api.IsNightBiome(): boolean
		if nightOverrideActive or currentTrack.IsNightOverride == true then
			return true
		end
		local skySpec = BIOME_SKIES[currentTrack.Biome or "Alpine"]
		return skySpec ~= nil and skySpec.Night == true
	end

	-- Which showcase slot hosts the player car for the current mode (nil = race lane)
	local function getShowcaseSlot(m: WorldMode): Frame?
		if m == "GARAGE" then
			return garageCarSlot
		elseif m == "SHOP" then
			return shopCarSlot
		end
		return nil
	end

	local function isRaceView(m: WorldMode): boolean
		return m == "RACE" or m == "MENU"
	end

	function api.GetMode(): WorldMode
		return currentMode
	end

	function api.SetFade(alpha: number)
		local a = math.clamp(alpha, 0, 1)
		fadeCurtain.Visible = a > 0.001
		fadeCurtain.BackgroundTransparency = 1 - a
	end

	function api.SetPlayerSmokeColor(code: string?)
		if not code or code == "default" then
			playerSmokeTint = nil
			return
		end
		local sc = GameConfig.FindSmokeColorByCode(code)
		if sc and sc.RGB then
			playerSmokeTint = rgb(sc.RGB, Color3.fromRGB(232, 236, 246))
		else
			playerSmokeTint = nil
		end
	end

	function api.SetMode(newMode: WorldMode)
		currentMode = newMode
		garageView.Visible = (newMode == "GARAGE")
		shopView.Visible = (newMode == "SHOP")
		raceView.Visible = isRaceView(newMode)
		menuDim.Visible = (newMode == "MENU")
		if newMode ~= "MENU" then
			api.SetFade(0)
		end

		-- Clear lingering particles on mode transition
		for _, p in ipairs(smokePool) do
			p.Active = false
			p.Frame.Visible = false
		end
		for _, sp in ipairs(sparkPool) do
			sp.Active = false
			sp.Frame.Visible = false
		end
		for _, sl in ipairs(speedLines) do
			sl.Frame.Visible = false
		end

		-- Reparent player sprite into active showcase layer
		if playerSprite then
			local slotFrame = getShowcaseSlot(newMode)
			if slotFrame then
				playerSprite.Root.Parent = slotFrame
				playerSprite.Root.AnchorPoint = Vector2.new(0.5, 0.5)
				playerSprite.Root.Position = UDim2.fromScale(0.5, 0.5)
				playerSprite.Root.Size = UDim2.fromScale(1, 1)
				playerSprite.Root.ZIndex = 12
				playerSprite.Root.Visible = true
			else
				playerSprite.Root.Parent = playerCarLayer
				playerSprite.Root.AnchorPoint = Vector2.new(0.5, 1)
				playerSprite.Root.ZIndex = 14
			end
		end
	end

	function api.SetPlayerCar(config: PixelCar2D.CarVisualConfig): PixelCar2D.CarSprite2D
		if playerSprite then
			playerSprite:Destroy()
			playerSprite = nil
		end
		config.NightMode = isRaceView(currentMode) and api.IsNightBiome()
		local slotFrame = getShowcaseSlot(currentMode)
		local parentLayer: Instance = slotFrame or playerCarLayer
		local spr = PixelCar2D.Build(config, parentLayer)
		if slotFrame then
			spr.Root.AnchorPoint = Vector2.new(0.5, 0.5)
			spr.Root.Position = UDim2.fromScale(0.5, 0.5)
			spr.Root.Size = UDim2.fromScale(1, 1)
			spr.Root.ZIndex = 12
		else
			spr.Root.AnchorPoint = Vector2.new(0.5, 1)
			spr.Root.ZIndex = 14
		end
		playerSprite = spr
		return spr
	end

	function api.SetAICar(config: PixelCar2D.CarVisualConfig?): PixelCar2D.CarSprite2D?
		if aiSprite then
			aiSprite:Destroy()
			aiSprite = nil
		end
		if not config then
			return nil
		end
		config.NightMode = api.IsNightBiome()
		local spr = PixelCar2D.Build(config, aiCarLayer)
		spr.Root.AnchorPoint = Vector2.new(0.5, 1)
		spr.Root.ZIndex = 10
		aiSprite = spr
		return spr
	end

	-- Applies or clears translucent cyan ghost styling on the opponent lane car ("Race Against Ghost")
	function api.SetAICarGhostMode(isGhost: boolean)
		if not aiSprite or not aiSprite.Root then
			return
		end
		for _, desc in ipairs(aiSprite.Root:GetDescendants()) do
			if desc:IsA("Frame") and desc.BackgroundTransparency < 0.95 then
				if isGhost then
					desc.BackgroundTransparency = math.max(desc.BackgroundTransparency, 0.48)
					local c = desc.BackgroundColor3
					desc.BackgroundColor3 = Color3.new(
						c.R * 0.55 + 0.15,
						c.G * 0.72 + 0.24,
						math.min(1, c.B * 0.75 + 0.35)
					)
				end
			end
		end
	end

	function api.SetTreeState(amberCount: number, isGreen: boolean, isRed: boolean)
		local off = Color3.fromRGB(48, 46, 40)
		local amberOn = Color3.fromRGB(255, 195, 32)
		if treeBulbs.Amber1 then
			treeBulbs.Amber1.BackgroundColor3 = if amberCount >= 1 then amberOn else off
		end
		if treeBulbs.Amber2 then
			treeBulbs.Amber2.BackgroundColor3 = if amberCount >= 2 then amberOn else off
		end
		if treeBulbs.Amber3 then
			treeBulbs.Amber3.BackgroundColor3 = if amberCount >= 3 then amberOn else off
		end
		if treeBulbs.Green then
			treeBulbs.Green.BackgroundColor3 = if isGreen then Color3.fromRGB(52, 255, 118) else off
		end
		if treeBulbs.Red then
			treeBulbs.Red.BackgroundColor3 = if isRed then Color3.fromRGB(255, 48, 56) else off
		end
	end

	local function stepParticles(dt: number)
		for _, p in ipairs(smokePool) do
			if p.Active then
				p.Age += dt
				if p.Age >= p.MaxAge then
					p.Active = false
					p.Frame.Visible = false
				else
					p.X += p.VX * dt
					p.Y += p.VY * dt
					local frac = p.Age / p.MaxAge
					local curSz = math.floor(p.Size * (1 + frac * 1.65))
					p.Frame.Position = UDim2.fromOffset(math.floor(p.X - curSz * 0.5), math.floor(p.Y - curSz * 0.5))
					p.Frame.Size = UDim2.fromOffset(curSz, curSz)
					p.Frame.BackgroundTransparency = 0.20 + frac * 0.78
				end
			end
		end

		for _, sp in ipairs(sparkPool) do
			if sp.Active then
				sp.Age += dt
				if sp.Age >= sp.MaxAge then
					sp.Active = false
					sp.Frame.Visible = false
				else
					sp.X += sp.VX * dt
					sp.Y += sp.VY * dt
					local frac = sp.Age / sp.MaxAge
					sp.Frame.Position = UDim2.fromOffset(math.floor(sp.X), math.floor(sp.Y))
					sp.Frame.BackgroundTransparency = frac * 0.9
				end
			end
		end
	end

	-----------------------------------------------------------------
	-- 6. PER-FRAME RENDER: GARAGE & DYNO BAY
	-----------------------------------------------------------------
	-- Shared responsive showcase framing (Garage bay + Car Shop turntable)
	local function computeShowcaseFrame(panelOpen: boolean): (number, number, number)
		local layoutSt = InputResponsive.GetState()
		local vp = layoutSt.ViewportSize
		if layoutSt.IsPortrait then
			return math.clamp(vp.X * 0.88, 260, 480), 0.50, if panelOpen then 0.32 else 0.56
		elseif layoutSt.IsCompact and panelOpen then
			return math.clamp(vp.X * 0.44, 240, 440), 0.25, 0.62
		elseif panelOpen then
			return math.clamp(vp.X * 0.46, 360, 560), 0.30, 0.63
		end
		return math.clamp(math.min(vp.X * 0.54, vp.Y * 0.92), 320, 620), 0.50, 0.63
	end

	-----------------------------------------------------------------
	-- 6B. PER-FRAME RENDER: CAR SHOP SHOWROOM
	-----------------------------------------------------------------
	local shopClock = 0
	function api.RenderShop(state: ShopRenderState)
		shopClock += state.Dt
		local carW, centerX, centerY = computeShowcaseFrame(state.PanelOpen)
		local carH = math.floor(carW * (34 / 80))
		shopBayAnchor.Size = UDim2.fromOffset(math.floor(carW), carH)
		shopBayAnchor.Position = UDim2.fromScale(centerX, centerY)

		-- Slowly rotating turntable stripes
		local phase = (shopClock * 0.18) % 1
		for idx, stFrame in ipairs(turntableStripes) do
			stFrame.Position = UDim2.fromScale(((idx - 1) / 6 + phase) % 1, 0.18)
		end

		-- Gentle spotlight sweep
		for _, sl in ipairs(spotlights) do
			local sway = math.sin(shopClock * 0.7 + sl.Phase) * 0.05
			sl.Root.Position = UDim2.fromScale(sl.BaseX + sway, 0.05)
		end

		-- Neon flicker + register blink
		local flick = (math.floor(shopClock * 9) % 37 == 0)
		neonTitle.TextTransparency = if flick then 0.55 else 0
		neonStroke.Transparency = if flick then 0.5 else 0
		neonSub.TextTransparency = if (math.floor(shopClock * 2) % 2 == 0) then 0 else 0.15
		registerScreen.BackgroundTransparency = if (math.floor(shopClock * 1.6) % 2 == 0) then 0 else 0.35

		if playerSprite then
			playerSprite:SetPose(state.PitchDeg, 0, state.BobPx)
			playerSprite:SetEffects(0, false, false, false, false)
		end
	end

	function api.RenderGarage(state: GarageRenderState)
		local dt = state.Dt

		-- Compute responsive showcase size & screen framing for the 2D Pixel Car
		local carW, centerX, centerY = computeShowcaseFrame(state.PanelOpen)

		local carH = math.floor(carW * (34 / 80))
		garageBayAnchor.Size = UDim2.fromOffset(math.floor(carW), carH)
		garageBayAnchor.Position = UDim2.new(centerX, math.floor(state.ShakeX), centerY, math.floor(state.ShakeY))

		-- Animate Dyno Rollers & Wall Dyno Monitor bars!
		local drumPhase = (state.WheelAngle * 0.25) % 1
		for idx, stFrame in ipairs(rollerStripesL) do
			local xFrac = ((idx - 1) / 3 + drumPhase) % 1
			stFrame.Position = UDim2.fromScale(xFrac, 0)
		end
		for idx, stFrame in ipairs(rollerStripesR) do
			local xFrac = ((idx - 1) / 3 + drumPhase) % 1
			stFrame.Position = UDim2.fromScale(xFrac, 0)
		end
		for bi, bar in ipairs(dynoBars) do
			if state.IsDyno then
				local wave = math.clamp(0.15 + state.DynoProgress * (0.35 + (bi / 8) * 0.55) + math.sin(os.clock() * 14 + bi) * 0.08, 0.10, 0.68)
				bar.Size = UDim2.fromScale(0.08, wave)
				bar.BackgroundColor3 = if wave > 0.55 then Color3.fromRGB(255, 85, 85) elseif wave > 0.38 then Color3.fromRGB(255, 214, 58) else Color3.fromRGB(70, 245, 140)
			else
				local idleWave = 0.12 + math.abs(math.sin(os.clock() * 2.2 + bi * 0.7)) * 0.16
				bar.Size = UDim2.fromScale(0.08, idleWave)
				bar.BackgroundColor3 = Color3.fromRGB(68, 215, 138)
			end
		end

		if playerSprite then
			playerSprite:SetPose(state.PitchDeg, state.WheelAngle, state.BobPx)
			playerSprite:SetEffects(state.Wheelspin, state.Backfire, false, state.Braking, false)

			-- Spawn dyno roller smoke & exhaust sparks during pulls!
			smokeSpawnAccum += dt
			if state.Wheelspin > 0.14 and smokeSpawnAccum >= 0.045 then
				smokeSpawnAccum = 0
				local absPos = garageBayAnchor.AbsolutePosition
				local absSz = garageBayAnchor.AbsoluteSize
				spawnSmoke(
					absPos.X + absSz.X * playerSprite.RearTireAnchorX,
					absPos.Y + absSz.Y * playerSprite.RearTireAnchorY,
					160,
					true
				)
			end
			if state.Backfire and math.random() < 0.65 then
				local absPos = garageBayAnchor.AbsolutePosition
				local absSz = garageBayAnchor.AbsoluteSize
				spawnSpark(
					absPos.X + absSz.X * playerSprite.ExhaustAnchorX,
					absPos.Y + absSz.Y * playerSprite.ExhaustAnchorY,
					false,
					true
				)
			end
		end

		stepParticles(dt)
	end

	-----------------------------------------------------------------
	-- 7. PER-FRAME RENDER: 2D PIXEL SIDE-SCROLLING DRAG STRIP
	-----------------------------------------------------------------
	function api.RenderRace(state: RaceRenderState)
		local layoutSt = InputResponsive.GetState()
		local vp = layoutSt.ViewportSize
		local dt = state.Dt
		local night = api.IsNightBiome()

		-- Apply crisp camera screen-shake
		raceCameraRoot.Position = UDim2.fromOffset(math.floor(state.ShakeX), math.floor(state.ShakeY))

		-- Pixel scale: how many screen pixels equal 1 foot (stud) of drag strip!
		-- Tuned so a ~15ft car spans ~22-26% of landscape width and ~34% of portrait width.
		local carW = if layoutSt.IsPortrait
			then math.clamp(vp.X * 0.46, 175, 290)
			else math.clamp(math.min(vp.X * 0.27, vp.Y * 0.44), 170, 340)
		local carH = math.floor(carW * (34 / 80))
		-- In PixelCar2D, a standard 15ft car body is ~46 virtual pixels out of 80 -> 46/80 * carW
		local pxPerFt = (carW * (46 / 80)) / 15.0
		local screenAnchorX = if layoutSt.IsPortrait then (vp.X * 0.34) else (vp.X * 0.30)

		-- World-to-screen X converter
		local function worldToScreenX(wx: number): number
			return screenAnchorX + (wx - state.CamWorldX) * pxPerFt
		end

		-- 1. Multi-layer Parallax Scenery Scrolling (Seamless Wrap!)
		local camScreens = (state.CamWorldX * pxPerFt) / math.max(1, vp.X)
		for _, item in ipairs(scrollItems) do
			local period = item.Period
			local shifted = (item.BaseX - camScreens * item.Factor) % period
			-- Shift range into [-0.35, period - 0.35] so wide elements never pop at left edge!
			if shifted > period - 0.35 then
				shifted -= period
			end
			item.Frame.Position = UDim2.fromScale(shifted, item.Frame.Position.Y.Scale)
		end

		-- 2. Center Dashed Lane Dividers (1.0x road scroll!)
		local dashSpacingPx = 110
		local dashOffset = -(state.CamWorldX * pxPerFt) % dashSpacingPx
		for idx, dash in ipairs(roadDashes) do
			local xPx = dashOffset + (idx - 2) * dashSpacingPx
			dash.Position = UDim2.new(0, math.floor(xPx), 0.485, 0)
			dash.Size = UDim2.new(0, 48, 0.032, 0)
		end

		-- 3. Foreground Rail Speed Ticks (1.15x foreground parallax!)
		local tickSpacingPx = 125
		local tickOffset = -(state.CamWorldX * pxPerFt * 1.15) % tickSpacingPx
		for idx, tick in ipairs(fgTicks) do
			local xPx = tickOffset + (idx - 2) * tickSpacingPx
			tick.Position = UDim2.new(0, math.floor(xPx), 0.02, 0)
		end

		-- 4. World-Space Landmarks (Burnout Box, VHT Pad, Start, Christmas Tree, Milestones, Finish Gantry!)
		if burnoutPadFrame then
			local leftPx = worldToScreenX(-26)
			local widthPx = 18 * pxPerFt
			local visible = (leftPx + widthPx > -40) and (leftPx < vp.X + 40)
			burnoutPadFrame.Visible = visible
			if visible then
				burnoutPadFrame.Position = UDim2.new(0, math.floor(leftPx), 0.49, 0)
				burnoutPadFrame.Size = UDim2.new(0, math.floor(widthPx), 0.24, 0)
			end
		end

		if vhtPadFrame then
			local leftPx = worldToScreenX(0)
			local widthPx = 330 * pxPerFt
			local visible = (leftPx + widthPx > -40) and (leftPx < vp.X + 40)
			vhtPadFrame.Visible = visible
			if visible then
				vhtPadFrame.Position = UDim2.new(0, math.floor(leftPx), 0.485, 0)
				vhtPadFrame.Size = UDim2.new(0, math.floor(widthPx), 0.25, 0)
			end
		end

		for _, lm in ipairs(worldLandmarks) do
			local wx = if lm.IsFinish then state.TargetDistFt else lm.WorldX
			local sx = worldToScreenX(wx)
			local isVis = (sx > -120) and (sx < vp.X + 120)
			lm.Frame.Visible = isVis
			if isVis then
				lm.Frame.Position = UDim2.fromOffset(math.floor(sx), 0)
			end
		end

		-- 5. Position & Animate AI Opponent Car (Upper/Far Lane, Y ground = 0.595)
		local aiGroundY = math.floor(vp.Y * 0.595)
		local playerGroundY = math.floor(vp.Y * 0.720)
		local aiCarW = math.floor(carW * 0.93)
		local aiCarH = math.floor(carH * 0.93)

		if aiSprite then
			local aiScreenX = worldToScreenX(state.AIDistFt)
			local aiVis = (aiScreenX > -aiCarW) and (aiScreenX < vp.X + aiCarW)
			aiSprite.Root.Visible = aiVis
			if aiVis then
				-- AnchorPoint (0.5, 1): place bottom at aiGroundY + 4px (since GROUND_Y = 30/34)
				local padY = math.floor(aiCarH * (4 / 34))
				aiSprite.Root.Size = UDim2.fromOffset(aiCarW, aiCarH)
				aiSprite.Root.Position = UDim2.fromOffset(math.floor(aiScreenX), aiGroundY + padY)
				aiSprite:SetPose(state.AIPitchDeg, state.AIWheelAngle, 0)
				aiSprite:SetEffects(state.AIWheelspin, false, state.AINosActive, state.AIBraking, night)
			end
		end

		-- 6. Position & Animate Player Car (Lower/Near Lane, Y ground = 0.720)
		if playerSprite then
			local pScreenX = worldToScreenX(state.PlayerDistFt)
			local padY = math.floor(carH * (4 / 34))
			-- Subtle engine RPM vibration near redline (>85%) or heavy wheelspin
			local rpmRatio = state.PlayerRPMRatio or 0
			local vibY = if rpmRatio > 0.85 or state.PlayerWheelspin > 0.25 then ((math.random() - 0.5) * 1.6) else 0
			playerSprite.Root.Visible = true
			playerSprite.Root.Size = UDim2.fromOffset(math.floor(carW), carH)
			playerSprite.Root.Position = UDim2.fromOffset(math.floor(pScreenX), playerGroundY + padY)
			playerSprite:SetPose(state.PlayerPitchDeg, state.PlayerWheelAngle, vibY)
			playerSprite:SetEffects(
				state.PlayerWheelspin,
				state.PlayerBackfire,
				state.PlayerNosActive,
				state.PlayerBraking,
				night,
				state.PlayerBoostRatio,
				state.PlayerShiftFlash
			)

			-- Drop pooled Skid Marks (capped at 80 segments!) + Wet Puddle reflection scroll
			if state.PlayerWheelspin > 0.14 and math.abs(state.PlayerDistFt - lastPlayerSkidX) >= 1.6 then
				lastPlayerSkidX = state.PlayerDistFt
				dropSkidMark(state.PlayerDistFt - 3.6, 0.76, if state.PlayerSpeedFtSec > 15 then 4.2 else 2.6)
			end
			if aiSprite and aiSprite.Root.Visible and state.AIWheelspin > 0.14 and math.abs(state.AIDistFt - lastAISkidX) >= 1.8 then
				lastAISkidX = state.AIDistFt
				dropSkidMark(state.AIDistFt - 3.4, 0.28, 3.6)
			end
			for _, sm in ipairs(skidPool) do
				if sm.Active then
					local sx = worldToScreenX(sm.WorldX)
					local sw = math.max(10, math.floor(sm.LengthFt * pxPerFt))
					if sx < -sw - 40 or sx > vp.X + 60 then
						sm.Frame.Visible = false
					else
						sm.Frame.Visible = true
						sm.Frame.Position = UDim2.new(0, math.floor(sx), sm.LaneYFrac, 0)
						sm.Frame.Size = UDim2.fromOffset(sw, 4)
					end
				end
			end
			if activeWeatherType == "Rain" then
				local pScroll = (state.CamWorldX * 0.0085) % 1.0
				for _, pd in ipairs(puddlePool) do
					local xFrac = ((pd.BaseX - pScroll) % 1.2) - 0.1
					pd.Frame.Position = UDim2.fromScale(xFrac, pd.YFrac)
				end
			end

			-- Spawn Player Tire Smoke, Rain Spray, Turbo Purge Puff & Exhaust/NOS Sparks!
			smokeSpawnAccum += dt
			local pLeft = pScreenX - carW * 0.5
			local pTop = (playerGroundY + padY) - carH
			local pSpeedPx = state.PlayerSpeedFtSec * pxPerFt
			local isRainNow = (activeWeatherType == "Rain")

			if state.PlayerShiftFlash and (state.PlayerBoostRatio or 0) > 0.3 then
				-- Crisp Turbo BOV Boost Purge Puff near the front intercooler/hood!
				spawnSmoke(pLeft + carW * 0.78, pTop + carH * 0.52, pSpeedPx * 0.5, false, false, 30, true)
			end

			if smokeSpawnAccum >= 0.038 then
				local spawned = false
				if state.PlayerWheelspin > 0.14 or (isRainNow and state.PlayerSpeedFtSec > 55) then
					spawnSmoke(
						pLeft + carW * playerSprite.RearTireAnchorX,
						pTop + carH * playerSprite.RearTireAnchorY,
						pSpeedPx,
						false,
						not isRainNow,
						state.PlayerTireTemp,
						isRainNow and state.PlayerWheelspin <= 0.30
					)
					spawned = true
				end
				if aiSprite and aiSprite.Root.Visible and (state.AIWheelspin > 0.14 or (isRainNow and state.AISpeedFtSec > 55)) then
					local aiLeft = worldToScreenX(state.AIDistFt) - aiCarW * 0.5
					local aiTop = (aiGroundY + math.floor(aiCarH * (4 / 34))) - aiCarH
					spawnSmoke(
						aiLeft + aiCarW * aiSprite.RearTireAnchorX,
						aiTop + aiCarH * aiSprite.RearTireAnchorY,
						state.AISpeedFtSec * pxPerFt,
						false,
						false,
						50,
						isRainNow
					)
					spawned = true
				end
				if spawned then
					smokeSpawnAccum = 0
				end
			end

			if (state.PlayerBackfire or state.PlayerNosActive) and math.random() < 0.70 then
				spawnSpark(
					pLeft + carW * playerSprite.ExhaustAnchorX,
					pTop + carH * playerSprite.ExhaustAnchorY,
					state.PlayerNosActive,
					false
				)
			end
		end

		-- 7. High-Speed Motion Lines (> 110 MPH or NOS active!)
		local mph = state.PlayerSpeedFtSec * 0.681818
		local showSpeedLines = (mph >= 110) or state.PlayerNosActive
		local speedBoost = math.clamp((mph - 90) / 140, 0.35, 1.8)
		for _, sl in ipairs(speedLines) do
			sl.Frame.Visible = showSpeedLines
			if showSpeedLines then
				sl.X -= sl.Speed * speedBoost * dt
				if sl.X < -0.25 then
					sl.X = 1.05 + math.random() * 0.25
					sl.Y = 0.16 + math.random() * 0.62
				end
				sl.Frame.Position = UDim2.fromScale(sl.X, sl.Y)
				sl.Frame.Size = UDim2.fromOffset(math.floor(sl.Len * speedBoost), 2)
				sl.Frame.BackgroundColor3 = if state.PlayerNosActive then Color3.fromRGB(115, 228, 255) else Color3.fromRGB(238, 245, 255)
			end
		end

		-- 8. Pooled 2D Pixel Weather (Snow / Rain / Dust)
		if activeWeatherType ~= "Clear" then
			local speedFactor = math.clamp(state.PlayerSpeedFtSec / 95, 0, 2.8)
			for _, wd in ipairs(weatherDrops) do
				wd.X -= (wd.SpeedX + speedFactor * 0.42) * dt
				wd.Y += wd.SpeedY * dt
				if wd.X < -0.05 then
					wd.X = 1.04
					wd.Y = math.random()
				end
				if wd.Y > 1.05 then
					wd.Y = -0.04
					wd.X = math.random()
				elseif wd.Y < -0.06 then
					wd.Y = 1.02
				end
				wd.Frame.Position = UDim2.fromScale(wd.X, wd.Y)
			end
		end

		stepParticles(dt)
	end

	-----------------------------------------------------------------
	-- 8. MENU ATTRACT MODE (Two Random Cars Racing on Random Biomes)
	-----------------------------------------------------------------
	local attractState = {
		Active = false,
		Timer = 0,
		Duration = 9.4,
		TargetDist = 1320,
		LastTrackId = "",
		CamX = 0,
		P1Dist = 0,
		P1Speed = 0,
		P1Wheel = 0,
		P2Dist = 0,
		P2Speed = 0,
		P2Wheel = 0,
		P1Accel = 36,
		P2Accel = 34,
		P1TopSpeed = 235,
		P2TopSpeed = 242,
		P1NosStart = 3.2,
		P2NosStart = 4.6,
		NextShift1 = 1.8,
		NextShift2 = 2.0,
		Backfire1 = 0,
	}

	local function buildRandomAttractCar(excludeCarId: string?): PixelCar2D.CarVisualConfig
		local cars = GameConfig.CARS
		local pick = cars[math.random(1, #cars)]
		if excludeCarId and #cars > 1 then
			for _ = 1, 6 do
				if pick.Id ~= excludeCarId then
					break
				end
				pick = cars[math.random(1, #cars)]
			end
		end
		local night = api.IsNightBiome()
		local turbos = { "None", "Intercooler", "Intercooler", "Blower" }
		local tires = { "Street", "Sport", "Slick", "ProSlick" }

		local sig = pick.DefaultCosmetics or pick.BossCosmetics
		if type(sig) == "table" then
			return {
				CarId = pick.Id,
				Paint = sig.Paint or pick.DefaultColor,
				RimColor = sig.RimColor or { 212, 218, 226 },
				Spoiler = sig.Spoiler or "gt_wing",
				RideHeight = if type(sig.RideHeight) == "number" then sig.RideHeight else -0.22,
				Livery = sig.Livery or "none",
				UnderglowEnabled = if sig.UnderglowEnabled ~= nil then sig.UnderglowEnabled else night,
				UnderglowColor = sig.UnderglowColor or { 45, 225, 255 },
				TireLettering = sig.TireLettering or "none",
				TurboVisual = "Intercooler",
				TireVisual = "Sport",
				ExhaustFlameScale = 1.45,
				NightMode = night,
			}
		end

		local paint = GameConfig.PAINTS[math.random(1, #GameConfig.PAINTS)]
		local rim = GameConfig.RIM_COLORS[math.random(1, #GameConfig.RIM_COLORS)]
		local spoiler = GameConfig.SPOILERS[math.random(1, #GameConfig.SPOILERS)]
		local livery = GameConfig.LIVERIES[math.random(1, #GameConfig.LIVERIES)]
		local glow = GameConfig.UNDERGLOW_COLORS[math.random(1, #GameConfig.UNDERGLOW_COLORS)]
		local lettering = GameConfig.TIRE_LETTERING[math.random(1, #GameConfig.TIRE_LETTERING)]

		return {
			CarId = pick.Id,
			Paint = paint.RGB,
			RimColor = rim.RGB,
			Spoiler = spoiler.Id,
			RideHeight = -0.15 - math.random() * 0.25,
			Livery = if math.random() < 0.55 then livery.Code else "none",
			UnderglowEnabled = night or (math.random() < 0.35),
			UnderglowColor = glow.RGB,
			TireLettering = lettering.Code,
			TurboVisual = turbos[math.random(1, #turbos)],
			TireVisual = tires[math.random(1, #tires)],
			ExhaustFlameScale = 1.2 + math.random() * 0.5,
			NightMode = night,
		}
	end

	local function spawnNextAttractHeat()
		-- Pick a random biome track (avoiding immediate repeat)
		local tracks = GameConfig.TRACKS
		local track = tracks[math.random(1, #tracks)]
		if #tracks > 1 then
			for _ = 1, 5 do
				if track.Id ~= attractState.LastTrackId then
					break
				end
				track = tracks[math.random(1, #tracks)]
			end
		end
		attractState.LastTrackId = track.Id
		api.LoadTrack(track.Id)

		-- Spawn two distinct random cars
		local cfg1 = buildRandomAttractCar(nil)
		local cfg2 = buildRandomAttractCar(cfg1.CarId)
		api.SetPlayerCar(cfg1)
		api.SetAICar(cfg2)
		api.SetTreeState(0, false, false)

		-- Scripted close drag race parameters (cars trade the lead!)
		attractState.Timer = 0
		attractState.CamX = 0
		attractState.P1Dist = 0
		attractState.P1Speed = 0
		attractState.P1Wheel = 0
		attractState.P2Dist = 0
		attractState.P2Speed = 0
		attractState.P2Wheel = 0
		local p1LaunchFav = (math.random() < 0.5)
		attractState.P1Accel = if p1LaunchFav then (42 + math.random() * 6) else (36 + math.random() * 5)
		attractState.P2Accel = if p1LaunchFav then (36 + math.random() * 5) else (42 + math.random() * 6)
		attractState.P1TopSpeed = if p1LaunchFav then (228 + math.random() * 18) else (246 + math.random() * 18)
		attractState.P2TopSpeed = if p1LaunchFav then (246 + math.random() * 18) else (228 + math.random() * 18)
		attractState.P1NosStart = 3.0 + math.random() * 1.8
		attractState.P2NosStart = 3.4 + math.random() * 1.8
		attractState.NextShift1 = 1.65
		attractState.NextShift2 = 1.85
		attractState.Backfire1 = 0
	end

	function api.StartMenuAttract()
		attractState.Active = true
		api.SetMode("MENU")
		spawnNextAttractHeat()
		api.SetFade(0.85)
	end

	function api.StopMenuAttract()
		attractState.Active = false
		api.SetFade(0)
	end

	-- Steps the background menu attract race and returns average speed (ft/sec) for ambient audio.
	function api.StepMenuAttract(dt: number): number
		if not attractState.Active or currentMode ~= "MENU" then
			return 0
		end
		attractState.Timer += dt
		local t = attractState.Timer

		-- Quick staging countdown (0 .. 0.9s), green launch at 0.9s
		local launchT = 0.90
		local fadeOutStart = attractState.Duration - 0.75

		if t < 0.45 then
			api.SetFade(math.clamp(1 - (t / 0.45), 0, 1))
		elseif t >= fadeOutStart then
			local f = math.clamp((t - fadeOutStart) / 0.70, 0, 1)
			api.SetFade(f)
		else
			api.SetFade(0)
		end

		if t >= attractState.Duration then
			spawnNextAttractHeat()
			return 0
		end

		local p1Nos = false
		local p2Nos = false
		local p1Spin = 0.0
		local p2Spin = 0.0
		local p1Pitch = 0.0
		local p2Pitch = 0.0
		local p1Brake = false
		local p2Brake = false

		if t < launchT then
			local stage = math.floor((t / launchT) * 3)
			api.SetTreeState(stage, false, false)
			p1Brake = true
			p2Brake = true
			p1Pitch = math.sin(os.clock() * 44) * 0.4
			p2Pitch = math.sin(os.clock() * 40 + 1.2) * 0.4
		else
			api.SetTreeState(3, true, false)
			local rt = t - launchT
			local finished1 = attractState.P1Dist >= attractState.TargetDist
			local finished2 = attractState.P2Dist >= attractState.TargetDist

			p1Nos = (not finished1) and (rt >= attractState.P1NosStart and rt <= attractState.P1NosStart + 1.75)
			p2Nos = (not finished2) and (rt >= attractState.P2NosStart and rt <= attractState.P2NosStart + 1.75)

			if not finished1 then
				local boost1 = if p1Nos then 1.38 else 1.0
				local targetSpd1 = attractState.P1TopSpeed * (if p1Nos then 1.14 else 1.0)
				local drag1 = math.clamp(1 - (attractState.P1Speed / targetSpd1) * 0.65, 0.25, 1.0)
				attractState.P1Speed = math.min(targetSpd1, attractState.P1Speed + attractState.P1Accel * boost1 * drag1 * dt)
				p1Spin = math.clamp(0.85 - rt * 0.55, 0, 0.85)
				p1Pitch = math.clamp(1.4 + p1Spin * 3.4 + (if p1Nos then 2.4 else 0), 0, 6.2)
				if rt >= attractState.NextShift1 then
					attractState.NextShift1 += 1.35 + math.random() * 0.35
					attractState.Backfire1 = 0.22
				end
			else
				attractState.P1Speed = math.max(0, attractState.P1Speed - 85 * dt)
				p1Brake = attractState.P1Speed > 12
				p1Pitch = if p1Brake then -1.4 else 0
			end

			if not finished2 then
				local boost2 = if p2Nos then 1.38 else 1.0
				local targetSpd2 = attractState.P2TopSpeed * (if p2Nos then 1.14 else 1.0)
				local drag2 = math.clamp(1 - (attractState.P2Speed / targetSpd2) * 0.65, 0.25, 1.0)
				attractState.P2Speed = math.min(targetSpd2, attractState.P2Speed + attractState.P2Accel * boost2 * drag2 * dt)
				p2Spin = math.clamp(0.82 - rt * 0.55, 0, 0.82)
				p2Pitch = math.clamp(1.3 + p2Spin * 3.2 + (if p2Nos then 2.4 else 0), 0, 6.0)
			else
				attractState.P2Speed = math.max(0, attractState.P2Speed - 85 * dt)
				p2Brake = attractState.P2Speed > 12
				p2Pitch = if p2Brake then -1.4 else 0
			end

			attractState.P1Dist += attractState.P1Speed * dt
			attractState.P2Dist += attractState.P2Speed * dt
			attractState.P1Wheel += (attractState.P1Speed / 1.5 + p1Spin * 20) * dt
			attractState.P2Wheel += (attractState.P2Speed / 1.5 + p2Spin * 20) * dt
		end

		if attractState.Backfire1 > 0 then
			attractState.Backfire1 = math.max(0, attractState.Backfire1 - dt)
		end

		-- Smoothly track the midpoint of both cars so both stay framed cleanly in the menu!
		local midDist = (attractState.P1Dist + attractState.P2Dist) * 0.5
		local leadX = midDist + math.clamp(attractState.P1Speed * 0.04, 0, 9.0)
		attractState.CamX += (leadX - attractState.CamX) * math.min(1, dt * 8)

		api.RenderRace({
			CamWorldX = attractState.CamX,
			TargetDistFt = attractState.TargetDist,
			PlayerDistFt = attractState.P1Dist,
			PlayerSpeedFtSec = attractState.P1Speed,
			PlayerPitchDeg = p1Pitch,
			PlayerWheelAngle = attractState.P1Wheel,
			PlayerWheelspin = p1Spin,
			PlayerBackfire = attractState.Backfire1 > 0,
			PlayerNosActive = p1Nos,
			PlayerBraking = p1Brake,
			AIDistFt = attractState.P2Dist,
			AISpeedFtSec = attractState.P2Speed,
			AIPitchDeg = p2Pitch,
			AIWheelAngle = attractState.P2Wheel,
			AIWheelspin = p2Spin,
			AINosActive = p2Nos,
			AIBraking = p2Brake,
			ShakeX = 0,
			ShakeY = 0,
			Dt = dt,
		})

		return (attractState.P1Speed + attractState.P2Speed) * 0.5
	end

	-- Initialize default biome immediately
	loadBiomeVisuals(currentTrack)
	api.SetMode("GARAGE")

	return api
end

return PixelWorld2D
