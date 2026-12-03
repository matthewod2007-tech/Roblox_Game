--!strict
-- MainMenuUI.luau
-- Front-end pixel-art Main Menu & Play Menu overlays (DisplayOrder = 20).
-- Renders above PixelWorld2D's animated 2-car attract drag race:
--   • MAIN_MENU: "PIXEL DRAG RACER" title with animated rubber skid marks + pixel smoke,
--                plus PLAY (red), GARAGE (blue), and CAR SHOP (green) buttons.
--   • PLAY_MENU: STORY (red), RACE NOW (green), PVP (blue w/ COMING SOON badge), and BACK.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local InputResponsive = require(script.Parent:WaitForChild("InputResponsive"))
local SoundController = require(script.Parent:WaitForChild("SoundController"))

local MainMenuUI = {}

export type MainMenuCallbacks = {
	OnOpenPlayMenu: () -> (),
	OnOpenGarage: () -> (),
	OnOpenShop: () -> (),
	OnOpenStory: () -> (),
	OnOpenRaceNow: () -> (),
	OnOpenPvP: (() -> ())?,
	OnBackToMain: () -> (),
	OnOpenLiveOps: ((modal: string, subTab: string?) -> ())?,
}

export type MenuView = "HIDDEN" | "MAIN" | "PLAY"

local function stroke(parent: Instance, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 2
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.Parent = parent
	return s
end

local function makePixelButton(
	parent: Instance,
	name: string,
	title: string,
	subtitle: string,
	fillColor: Color3,
	accentColor: Color3,
	badgeText: string?
): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.BackgroundColor3 = fillColor
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Selectable = true
	btn.ClipsDescendants = true
	btn.Parent = parent
	local btnStroke = stroke(btn, Color3.fromRGB(14, 16, 24), 3)

	-- Crisp 2D pixel top highlight bevel & bottom dark lip
	local topBevel = Instance.new("Frame")
	topBevel.Name = "TopBevel"
	topBevel.Size = UDim2.new(1, 0, 0, 4)
	topBevel.Position = UDim2.fromOffset(0, 0)
	topBevel.BackgroundColor3 = accentColor
	topBevel.BorderSizePixel = 0
	topBevel.ZIndex = 2
	topBevel.Parent = btn

	local botLip = Instance.new("Frame")
	botLip.Name = "BotLip"
	botLip.Size = UDim2.new(1, 0, 0, 5)
	botLip.Position = UDim2.new(0, 0, 1, -5)
	botLip.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
	botLip.BackgroundTransparency = 0.45
	botLip.BorderSizePixel = 0
	botLip.ZIndex = 2
	botLip.Parent = btn

	-- Left checkered pixel accent tab
	local leftTab = Instance.new("Frame")
	leftTab.Name = "AccentBar"
	leftTab.Size = UDim2.new(0, 8, 1, 0)
	leftTab.Position = UDim2.fromOffset(0, 0)
	leftTab.BackgroundColor3 = accentColor
	leftTab.BorderSizePixel = 0
	leftTab.ZIndex = 3
	leftTab.Parent = btn

	-- Drop-shadow + main label
	local shadowLbl = Instance.new("TextLabel")
	shadowLbl.Size = UDim2.new(1, -24, 0, 32)
	shadowLbl.Position = UDim2.fromOffset(18, 10)
	shadowLbl.BackgroundTransparency = 1
	shadowLbl.Font = Enum.Font.GothamBlack
	shadowLbl.Text = title
	shadowLbl.TextColor3 = Color3.fromRGB(10, 12, 18)
	shadowLbl.TextTransparency = 0.35
	shadowLbl.TextScaled = true
	shadowLbl.ZIndex = 3
	shadowLbl.Parent = btn
	local sTc = Instance.new("UITextSizeConstraint")
	sTc.MinTextSize = 14
	sTc.MaxTextSize = 26
	sTc.Parent = shadowLbl

	local mainLbl = Instance.new("TextLabel")
	mainLbl.Name = "TitleLbl"
	mainLbl.Size = UDim2.new(1, -24, 0, 32)
	mainLbl.Position = UDim2.fromOffset(16, 8)
	mainLbl.BackgroundTransparency = 1
	mainLbl.Font = Enum.Font.GothamBlack
	mainLbl.Text = title
	mainLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	mainLbl.TextScaled = true
	mainLbl.ZIndex = 4
	mainLbl.Parent = btn
	local mTc = Instance.new("UITextSizeConstraint")
	mTc.MinTextSize = 14
	mTc.MaxTextSize = 26
	mTc.Parent = mainLbl

	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "SubLbl"
	subLbl.Size = UDim2.new(1, -24, 0, 18)
	subLbl.Position = UDim2.new(0, 16, 1, -25)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.Code
	subLbl.Text = subtitle
	subLbl.TextColor3 = Color3.fromRGB(235, 242, 255)
	subLbl.TextTransparency = 0.16
	subLbl.TextScaled = true
	subLbl.ZIndex = 4
	subLbl.Parent = btn
	local subTc = Instance.new("UITextSizeConstraint")
	subTc.MinTextSize = 9
	subTc.MaxTextSize = 13
	subTc.Parent = subLbl

	if badgeText then
		local badge = Instance.new("TextLabel")
		badge.Name = "Badge"
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.Position = UDim2.new(1, -8, 0, 8)
		badge.Size = UDim2.fromOffset(118, 20)
		badge.BackgroundColor3 = Color3.fromRGB(245, 185, 42)
		badge.BorderSizePixel = 0
		badge.Font = Enum.Font.Code
		badge.Text = badgeText
		badge.TextColor3 = Color3.fromRGB(16, 18, 26)
		badge.TextSize = 10
		badge.ZIndex = 5
		badge.Parent = btn
		stroke(badge, Color3.fromRGB(18, 20, 28), 1.5)
	end

	-- Crisp hover & gamepad selection highlight
	local function setHighlighted(on: boolean)
		btnStroke.Color = if on then Color3.fromRGB(255, 224, 78) else Color3.fromRGB(14, 16, 24)
		btnStroke.Thickness = if on then 3.5 else 3
		btn.BackgroundColor3 = if on
			then fillColor:Lerp(Color3.fromRGB(255, 255, 255), 0.12)
			else fillColor
	end

	btn.MouseEnter:Connect(function()
		setHighlighted(true)
	end)
	btn.MouseLeave:Connect(function()
		setHighlighted(false)
	end)
	btn.SelectionGained:Connect(function()
		setHighlighted(true)
	end)
	btn.SelectionLost:Connect(function()
		setHighlighted(false)
	end)

	return btn
end

function MainMenuUI.Create(playerGui: PlayerGui, callbacks: MainMenuCallbacks)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PixelMainMenuUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = playerGui

	local safeRoot = InputResponsive.CreateSafeRoot(gui)
	local currentView: MenuView = "HIDDEN"

	-----------------------------------------------------------------
	-- 1. MAIN MENU CONTAINER
	-----------------------------------------------------------------
	local mainPage = Instance.new("Frame")
	mainPage.Name = "MainMenuPage"
	mainPage.Size = UDim2.fromScale(1, 1)
	mainPage.BackgroundTransparency = 1
	mainPage.BorderSizePixel = 0
	mainPage.Visible = false
	mainPage.Parent = safeRoot

	-- Title Block + Animated Tire Skid Marks coming out of the title!
	local titleArea = Instance.new("Frame")
	titleArea.Name = "TitleArea"
	titleArea.AnchorPoint = Vector2.new(0.5, 0)
	titleArea.Position = UDim2.new(0.5, 0, 0.08, 0)
	titleArea.Size = UDim2.fromOffset(660, 122)
	titleArea.BackgroundTransparency = 1
	titleArea.BorderSizePixel = 0
	titleArea.ZIndex = 4
	titleArea.Parent = mainPage

	-- Left-side skid mark track container (grows outward from the title on menu open!)
	local skidContainer = Instance.new("Frame")
	skidContainer.Name = "SkidMarks"
	skidContainer.AnchorPoint = Vector2.new(1, 0.5)
	skidContainer.Position = UDim2.new(0.16, 0, 0.56, 0)
	skidContainer.Size = UDim2.fromOffset(0, 56) -- animated to ~240px!
	skidContainer.BackgroundTransparency = 1
	skidContainer.BorderSizePixel = 0
	skidContainer.ClipsDescendants = true
	skidContainer.ZIndex = 2
	skidContainer.Parent = titleArea

	-- Build dual parallel pixel rubber tracks with staggered tread notches
	for trackIdx, yOff in ipairs({ 6, 32 }) do
		local strip = Instance.new("Frame")
		strip.Name = "RubberTrack_" .. trackIdx
		strip.Size = UDim2.fromOffset(300, 14)
		strip.Position = UDim2.new(1, -300, 0, yOff)
		strip.BackgroundColor3 = Color3.fromRGB(16, 17, 22)
		strip.BackgroundTransparency = 0.14
		strip.BorderSizePixel = 0
		strip.ZIndex = 2
		strip.Parent = skidContainer

		-- Outer rubber edge fade
		local edgeTop = Instance.new("Frame")
		edgeTop.Size = UDim2.fromOffset(300, 2)
		edgeTop.Position = UDim2.fromOffset(0, 0)
		edgeTop.BackgroundColor3 = Color3.fromRGB(42, 44, 54)
		edgeTop.BackgroundTransparency = 0.4
		edgeTop.BorderSizePixel = 0
		edgeTop.ZIndex = 3
		edgeTop.Parent = strip

		-- Pixel tread blocks along the skid mark
		for ti = 0, 22 do
			local notch = Instance.new("Frame")
			notch.Size = UDim2.fromOffset(6, 4)
			notch.Position = UDim2.fromOffset(ti * 13 + (if trackIdx == 1 then 0 else 5), 5)
			notch.BackgroundColor3 = Color3.fromRGB(6, 7, 10)
			notch.BackgroundTransparency = 0.25
			notch.BorderSizePixel = 0
			notch.ZIndex = 3
			notch.Parent = strip
		end
	end

	-- Right-side exhaust/tire streak tail emerging past the title too (subtle motion lines)
	local rightSkidContainer = Instance.new("Frame")
	rightSkidContainer.Name = "RightSkidMarks"
	rightSkidContainer.AnchorPoint = Vector2.new(0, 0.5)
	rightSkidContainer.Position = UDim2.new(0.84, 0, 0.56, 0)
	rightSkidContainer.Size = UDim2.fromOffset(0, 56)
	rightSkidContainer.BackgroundTransparency = 1
	rightSkidContainer.BorderSizePixel = 0
	rightSkidContainer.ClipsDescendants = true
	rightSkidContainer.ZIndex = 2
	rightSkidContainer.Parent = titleArea

	for trackIdx, yOff in ipairs({ 8, 34 }) do
		local strip = Instance.new("Frame")
		strip.Size = UDim2.fromOffset(180, 10)
		strip.Position = UDim2.fromOffset(0, yOff)
		strip.BackgroundColor3 = Color3.fromRGB(16, 17, 22)
		strip.BackgroundTransparency = 0.35
		strip.BorderSizePixel = 0
		strip.ZIndex = 2
		strip.Parent = rightSkidContainer
		for ti = 0, 12 do
			local notch = Instance.new("Frame")
			notch.Size = UDim2.fromOffset(5, 3)
			notch.Position = UDim2.fromOffset(ti * 14, 3)
			notch.BackgroundColor3 = Color3.fromRGB(6, 7, 10)
			notch.BackgroundTransparency = 0.4
			notch.BorderSizePixel = 0
			notch.ZIndex = 3
			notch.Parent = strip
		end
	end

	-- Pooled pixel smoke puffs spawned along the skid marks when the menu opens!
	type TitleSmoke = {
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
	local titleSmokePool: { TitleSmoke } = {}
	for i = 1, 20 do
		local pf = Instance.new("Frame")
		pf.Name = "TitleSmoke_" .. i
		pf.BorderSizePixel = 0
		pf.BackgroundColor3 = Color3.fromRGB(228, 232, 242)
		pf.BackgroundTransparency = 0.25
		pf.Size = UDim2.fromOffset(12, 12)
		pf.Position = UDim2.fromOffset(-100, -100)
		pf.Visible = false
		pf.ZIndex = 3
		pf.Parent = titleArea
		table.insert(titleSmokePool, { Frame = pf, Active = false, X = 0, Y = 0, VX = 0, VY = 0, Size = 12, Age = 0, MaxAge = 0.9 })
	end
	local titleSmokeCursor = 1

	local function spawnTitleSmoke(xPx: number, yPx: number)
		local p = titleSmokePool[titleSmokeCursor]
		titleSmokeCursor = (titleSmokeCursor % #titleSmokePool) + 1
		p.Active = true
		p.X = xPx + (math.random() - 0.5) * 14
		p.Y = yPx + (math.random() - 0.5) * 18
		p.VX = -(45 + math.random() * 65)
		p.VY = -(18 + math.random() * 28)
		p.Size = 10 + math.random() * 10
		p.Age = 0
		p.MaxAge = 0.65 + math.random() * 0.45
		local shade = math.random(212, 246)
		p.Frame.BackgroundColor3 = Color3.fromRGB(shade, shade + 2, math.min(255, shade + 6))
		p.Frame.Visible = true
	end

	-- Title Plate (crisp mitered pixel banner)
	local titleBanner = Instance.new("Frame")
	titleBanner.Name = "TitleBanner"
	titleBanner.AnchorPoint = Vector2.new(0.5, 0.5)
	titleBanner.Position = UDim2.fromScale(0.5, 0.48)
	titleBanner.Size = UDim2.new(0.84, 0, 0, 86)
	titleBanner.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	titleBanner.BackgroundTransparency = 0.08
	titleBanner.BorderSizePixel = 0
	titleBanner.ZIndex = 5
	titleBanner.Parent = titleArea
	stroke(titleBanner, Color3.fromRGB(255, 208, 62), 3)

	-- Racing stripe trim inside banner
	local stripeTop = Instance.new("Frame")
	stripeTop.Size = UDim2.new(1, 0, 0, 4)
	stripeTop.Position = UDim2.fromOffset(0, 0)
	stripeTop.BackgroundColor3 = Color3.fromRGB(235, 58, 68)
	stripeTop.BorderSizePixel = 0
	stripeTop.ZIndex = 6
	stripeTop.Parent = titleBanner

	local stripeBot = Instance.new("Frame")
	stripeBot.Size = UDim2.new(1, 0, 0, 4)
	stripeBot.Position = UDim2.new(0, 0, 1, -4)
	stripeBot.BackgroundColor3 = Color3.fromRGB(52, 140, 242)
	stripeBot.BorderSizePixel = 0
	stripeBot.ZIndex = 6
	stripeBot.Parent = titleBanner

	local titleShadow = Instance.new("TextLabel")
	titleShadow.Size = UDim2.new(1, -20, 0, 48)
	titleShadow.Position = UDim2.fromOffset(13, 12)
	titleShadow.BackgroundTransparency = 1
	titleShadow.Font = Enum.Font.Arcade
	titleShadow.Text = "PIXEL DRAG RACER"
	titleShadow.TextColor3 = Color3.fromRGB(8, 10, 16)
	titleShadow.TextScaled = true
	titleShadow.ZIndex = 6
	titleShadow.Parent = titleBanner
	local tsTc = Instance.new("UITextSizeConstraint")
	tsTc.MinTextSize = 16
	tsTc.MaxTextSize = 38
	tsTc.Parent = titleShadow

	local titleMain = Instance.new("TextLabel")
	titleMain.Name = "GameTitle"
	titleMain.Size = UDim2.new(1, -20, 0, 48)
	titleMain.Position = UDim2.fromOffset(10, 9)
	titleMain.BackgroundTransparency = 1
	titleMain.Font = Enum.Font.Arcade
	titleMain.Text = "PIXEL DRAG RACER"
	titleMain.TextColor3 = Color3.fromRGB(255, 214, 68)
	titleMain.TextScaled = true
	titleMain.ZIndex = 7
	titleMain.Parent = titleBanner
	local tmTc = Instance.new("UITextSizeConstraint")
	tmTc.MinTextSize = 16
	tmTc.MaxTextSize = 38
	tmTc.Parent = titleMain

	local titleTag = Instance.new("TextLabel")
	titleTag.Size = UDim2.new(1, -20, 0, 18)
	titleTag.Position = UDim2.new(0, 10, 1, -26)
	titleTag.BackgroundTransparency = 1
	titleTag.Font = Enum.Font.Code
	titleTag.Text = "2D PIXEL DRAG RACING & CUSTOM TUNING"
	titleTag.TextColor3 = Color3.fromRGB(160, 208, 255)
	titleTag.TextScaled = true
	titleTag.ZIndex = 7
	titleTag.Parent = titleBanner
	local tagTc = Instance.new("UITextSizeConstraint")
	tagTc.MinTextSize = 9
	tagTc.MaxTextSize = 13
	tagTc.Parent = titleTag

	-- Main Menu Button Stack (PLAY / GARAGE / CAR SHOP)
	local mainStack = Instance.new("Frame")
	mainStack.Name = "MainButtonStack"
	mainStack.AnchorPoint = Vector2.new(0.5, 0)
	mainStack.Position = UDim2.new(0.5, 0, 0.34, 0)
	mainStack.Size = UDim2.fromOffset(360, 240)
	mainStack.BackgroundTransparency = 1
	mainStack.BorderSizePixel = 0
	mainStack.ZIndex = 6
	mainStack.Parent = mainPage

	local mainList = Instance.new("UIListLayout")
	mainList.Padding = UDim.new(0, 14)
	mainList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	mainList.SortOrder = Enum.SortOrder.LayoutOrder
	mainList.Parent = mainStack

	local playBtn = makePixelButton(
		mainStack,
		"PlayBtn",
		"PLAY",
		"STORY  •  RACE NOW  •  PVP",
		Color3.fromRGB(212, 48, 58),
		Color3.fromRGB(255, 118, 124),
		nil
	)
	playBtn.LayoutOrder = 1
	playBtn.Size = UDim2.new(1, 0, 0, 68)

	local garageBtn = makePixelButton(
		mainStack,
		"GarageBtn",
		"GARAGE",
		"CAR TUNING  •  TUNER  •  OWNED CARS",
		Color3.fromRGB(40, 116, 222),
		Color3.fromRGB(108, 178, 255),
		nil
	)
	garageBtn.LayoutOrder = 2
	garageBtn.Size = UDim2.new(1, 0, 0, 68)

	local shopBtn = makePixelButton(
		mainStack,
		"CarShopBtn",
		"CAR SHOP",
		"DEALERSHIP  •  CAR PARTS",
		Color3.fromRGB(38, 172, 88),
		Color3.fromRGB(102, 240, 148),
		nil
	)
	shopBtn.LayoutOrder = 3
	shopBtn.Size = UDim2.new(1, 0, 0, 68)

	-- Compact LiveOps & Monetization Quick-Access Strip (GIFTS / PASS / STORE / RANKS / CODES)
	local liveBar = Instance.new("Frame")
	liveBar.Name = "LiveOpsBar"
	liveBar.LayoutOrder = 4
	liveBar.Size = UDim2.new(1, 0, 0, 42)
	liveBar.BackgroundTransparency = 1
	liveBar.BorderSizePixel = 0
	liveBar.ZIndex = 7
	liveBar.Parent = mainStack

	local liveBtnDefs = {
		{ Id = "GIFTS", Label = "GIFTS", Modal = "REWARDS", Sub = "STREAK", Col = Color3.fromRGB(36, 152, 92) },
		{ Id = "PASS", Label = "PASS", Modal = "SEASON", Sub = nil, Col = Color3.fromRGB(218, 126, 28) },
		{ Id = "STORE", Label = "STORE", Modal = "STORE", Sub = "FEATURED", Col = Color3.fromRGB(212, 162, 24) },
		{ Id = "RANKS", Label = "RANKS", Modal = "RANKS", Sub = nil, Col = Color3.fromRGB(48, 118, 212) },
		{ Id = "CODES", Label = "CODES", Modal = "REWARDS", Sub = "CODES", Col = Color3.fromRGB(122, 68, 206) },
	}
	local liveBadges: { [string]: TextLabel } = {}
	for i, ld in ipairs(liveBtnDefs) do
		local lb = Instance.new("TextButton")
		lb.Name = "Live_" .. ld.Id
		lb.Size = UDim2.new(0.188, 0, 1, 0)
		lb.Position = UDim2.new((i - 1) * 0.203, 0, 0, 0)
		lb.BackgroundColor3 = ld.Col
		lb.BorderSizePixel = 0
		lb.Font = Enum.Font.GothamBlack
		lb.Text = ld.Label
		lb.TextColor3 = Color3.fromRGB(255, 255, 255)
		lb.TextSize = 11
		lb.Selectable = true
		lb.ZIndex = 7
		lb.Parent = liveBar
		stroke(lb, Color3.fromRGB(14, 16, 24), 2)

		local dot = Instance.new("TextLabel")
		dot.Name = "Badge"
		dot.AnchorPoint = Vector2.new(1, 0)
		dot.Size = UDim2.fromOffset(18, 16)
		dot.Position = UDim2.new(1, 3, 0, -5)
		dot.BackgroundColor3 = Color3.fromRGB(238, 42, 54)
		dot.BorderSizePixel = 0
		dot.Font = Enum.Font.GothamBlack
		dot.Text = "!"
		dot.TextColor3 = Color3.fromRGB(255, 255, 255)
		dot.TextSize = 10
		dot.Visible = false
		dot.ZIndex = 9
		dot.Parent = lb
		stroke(dot, Color3.fromRGB(14, 16, 24), 1.5)
		liveBadges[ld.Id] = dot

		lb.Activated:Connect(function()
			SoundController.PlayMenuClick(false)
			if callbacks.OnOpenLiveOps then
				callbacks.OnOpenLiveOps(ld.Modal, ld.Sub)
			end
		end)
	end

	playBtn.Activated:Connect(function()
		SoundController.PlayMenuClick(false)
		InputResponsive.PulseHaptic(0.10, 0.18, 0.05)
		callbacks.OnOpenPlayMenu()
	end)
	garageBtn.Activated:Connect(function()
		SoundController.PlayMenuClick(false)
		InputResponsive.PulseHaptic(0.10, 0.18, 0.05)
		callbacks.OnOpenGarage()
	end)
	shopBtn.Activated:Connect(function()
		SoundController.PlayMenuClick(false)
		InputResponsive.PulseHaptic(0.10, 0.18, 0.05)
		callbacks.OnOpenShop()
	end)

	-----------------------------------------------------------------
	-- 2. PLAY MENU CONTAINER
	-----------------------------------------------------------------
	local playPage = Instance.new("Frame")
	playPage.Name = "PlayMenuPage"
	playPage.Size = UDim2.fromScale(1, 1)
	playPage.BackgroundTransparency = 1
	playPage.BorderSizePixel = 0
	playPage.Visible = false
	playPage.Parent = safeRoot

	local playHeader = Instance.new("Frame")
	playHeader.Name = "PlayHeader"
	playHeader.AnchorPoint = Vector2.new(0.5, 0)
	playHeader.Position = UDim2.new(0.5, 0, 0.10, 0)
	playHeader.Size = UDim2.fromOffset(380, 66)
	playHeader.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	playHeader.BackgroundTransparency = 0.08
	playHeader.BorderSizePixel = 0
	playHeader.ZIndex = 5
	playHeader.Parent = playPage
	stroke(playHeader, Color3.fromRGB(255, 208, 62), 3)

	local playHeaderLbl = Instance.new("TextLabel")
	playHeaderLbl.Size = UDim2.new(1, -16, 0, 38)
	playHeaderLbl.Position = UDim2.fromOffset(8, 6)
	playHeaderLbl.BackgroundTransparency = 1
	playHeaderLbl.Font = Enum.Font.Arcade
	playHeaderLbl.Text = "PLAY MENU"
	playHeaderLbl.TextColor3 = Color3.fromRGB(255, 214, 68)
	playHeaderLbl.TextScaled = true
	playHeaderLbl.ZIndex = 6
	playHeaderLbl.Parent = playHeader
	local phTc = Instance.new("UITextSizeConstraint")
	phTc.MinTextSize = 16
	phTc.MaxTextSize = 30
	phTc.Parent = playHeaderLbl

	local playSubLbl = Instance.new("TextLabel")
	playSubLbl.Size = UDim2.new(1, -16, 0, 16)
	playSubLbl.Position = UDim2.new(0, 8, 1, -20)
	playSubLbl.BackgroundTransparency = 1
	playSubLbl.Font = Enum.Font.Code
	playSubLbl.Text = "SELECT YOUR RACE MODE"
	playSubLbl.TextColor3 = Color3.fromRGB(165, 200, 245)
	playSubLbl.TextSize = 11
	playSubLbl.ZIndex = 6
	playSubLbl.Parent = playHeader

	local playStack = Instance.new("Frame")
	playStack.Name = "PlayButtonStack"
	playStack.AnchorPoint = Vector2.new(0.5, 0)
	playStack.Position = UDim2.new(0.5, 0, 0.28, 0)
	playStack.Size = UDim2.fromOffset(360, 296)
	playStack.BackgroundTransparency = 1
	playStack.BorderSizePixel = 0
	playStack.ZIndex = 6
	playStack.Parent = playPage

	local playList = Instance.new("UIListLayout")
	playList.Padding = UDim.new(0, 14)
	playList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	playList.SortOrder = Enum.SortOrder.LayoutOrder
	playList.Parent = playStack

	local storyBtn = makePixelButton(
		playStack,
		"StoryBtn",
		"STORY",
		"STREET TO APEX  •  5 CHAPTERS",
		Color3.fromRGB(212, 48, 58),
		Color3.fromRGB(255, 118, 124),
		nil
	)
	storyBtn.LayoutOrder = 1
	storyBtn.Size = UDim2.new(1, 0, 0, 68)

	local raceNowBtn = makePixelButton(
		playStack,
		"RaceNowBtn",
		"RACE NOW",
		"QUICK RACE  •  LEAGUES  •  TOURNAMENTS",
		Color3.fromRGB(38, 172, 88),
		Color3.fromRGB(102, 240, 148),
		nil
	)
	raceNowBtn.LayoutOrder = 2
	raceNowBtn.Size = UDim2.new(1, 0, 0, 68)

	local pvpBtn = makePixelButton(
		playStack,
		"PvpBtn",
		"PVP",
		"QUICK PLAY  •  FRIENDS  •  WAGERS",
		Color3.fromRGB(40, 116, 222),
		Color3.fromRGB(108, 186, 255),
		"ONLINE LIVE"
	)
	pvpBtn.LayoutOrder = 3
	pvpBtn.Size = UDim2.new(1, 0, 0, 68)

	local backBtn = Instance.new("TextButton")
	backBtn.Name = "BackToMainBtn"
	backBtn.LayoutOrder = 4
	backBtn.Size = UDim2.new(0.62, 0, 0, 42)
	backBtn.BackgroundColor3 = Color3.fromRGB(32, 38, 56)
	backBtn.BorderSizePixel = 0
	backBtn.Font = Enum.Font.GothamBlack
	backBtn.Text = "◀ BACK TO MAIN MENU"
	backBtn.TextColor3 = Color3.fromRGB(225, 234, 250)
	backBtn.TextSize = 13
	backBtn.Selectable = true
	backBtn.Parent = playStack
	stroke(backBtn, Color3.fromRGB(92, 112, 152), 2)

	-- Shared Toast Banner & Gamepad Hint Bar
	local toastLbl = Instance.new("TextLabel")
	toastLbl.Name = "MenuToast"
	toastLbl.AnchorPoint = Vector2.new(0.5, 1)
	toastLbl.Position = UDim2.new(0.5, 0, 1, -36)
	toastLbl.Size = UDim2.fromOffset(420, 32)
	toastLbl.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	toastLbl.BorderSizePixel = 0
	toastLbl.Font = Enum.Font.GothamBold
	toastLbl.Text = ""
	toastLbl.TextColor3 = Color3.fromRGB(255, 215, 85)
	toastLbl.TextSize = 13
	toastLbl.TextTruncate = Enum.TextTruncate.AtEnd
	toastLbl.Visible = false
	toastLbl.ZIndex = 20
	toastLbl.Parent = safeRoot
	stroke(toastLbl, Color3.fromRGB(255, 195, 58), 2)

	local gamepadHint = Instance.new("TextLabel")
	gamepadHint.Name = "MenuGamepadHint"
	gamepadHint.AnchorPoint = Vector2.new(0.5, 1)
	gamepadHint.Position = UDim2.new(0.5, 0, 1, -4)
	gamepadHint.Size = UDim2.fromOffset(460, 22)
	gamepadHint.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	gamepadHint.BackgroundTransparency = 0.18
	gamepadHint.BorderSizePixel = 0
	gamepadHint.Font = Enum.Font.Code
	gamepadHint.Text = ""
	gamepadHint.TextColor3 = Color3.fromRGB(185, 215, 255)
	gamepadHint.TextSize = 11
	gamepadHint.Visible = false
	gamepadHint.ZIndex = 12
	gamepadHint.Parent = safeRoot

	local function showToast(msg: string, isError: boolean?)
		toastLbl.Text = msg
		toastLbl.TextColor3 = if isError then Color3.fromRGB(255, 110, 120) else Color3.fromRGB(255, 218, 88)
		toastLbl.Visible = true
		task.delay(2.5, function()
			if toastLbl.Text == msg then
				toastLbl.Visible = false
			end
		end)
	end

	storyBtn.Activated:Connect(function()
		SoundController.PlayMenuClick(false)
		InputResponsive.PulseHaptic(0.10, 0.18, 0.05)
		callbacks.OnOpenStory()
	end)
	raceNowBtn.Activated:Connect(function()
		SoundController.PlayMenuClick(false)
		InputResponsive.PulseHaptic(0.10, 0.18, 0.05)
		callbacks.OnOpenRaceNow()
	end)
	pvpBtn.Activated:Connect(function()
		SoundController.PlayMenuClick(false)
		InputResponsive.PulseHaptic(0.10, 0.18, 0.05)
		if callbacks.OnOpenPvP then
			callbacks.OnOpenPvP()
		else
			showToast("Online PvP is loading...", false)
		end
	end)
	backBtn.Activated:Connect(function()
		SoundController.PlayMenuClick(true)
		callbacks.OnBackToMain()
	end)

	-----------------------------------------------------------------
	-- 3. ANIMATED SKID MARKS + PIXEL SMOKE & IDLE TITLE SHIMMER
	-----------------------------------------------------------------
	local skidAnimToken = 0
	local skidTweenL: Tween? = nil
	local skidTweenR: Tween? = nil

	local function playTitleSkidAnim()
		skidAnimToken += 1
		local myToken = skidAnimToken
		if skidTweenL then
			skidTweenL:Cancel()
		end
		if skidTweenR then
			skidTweenR:Cancel()
		end

		local st = InputResponsive.GetState()
		local targetLeftW = if st.IsPortrait then 90 else math.clamp(math.floor(st.SafeSize.X * 0.24), 130, 260)
		local targetRightW = if st.IsPortrait then 60 else math.clamp(math.floor(st.SafeSize.X * 0.14), 80, 160)

		skidContainer.Size = UDim2.fromOffset(0, 56)
		rightSkidContainer.Size = UDim2.fromOffset(0, 56)

		skidTweenL = TweenService:Create(
			skidContainer,
			TweenInfo.new(0.80, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = UDim2.fromOffset(targetLeftW, 56) }
		)
		skidTweenR = TweenService:Create(
			rightSkidContainer,
			TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = UDim2.fromOffset(targetRightW, 56) }
		)
		skidTweenL:Play()
		task.delay(0.18, function()
			if myToken == skidAnimToken and skidTweenR then
				skidTweenR:Play()
			end
		end)

		-- Emit a burst of pixel smoke puffs as the skid marks draw out from the title!
		task.spawn(function()
			for step = 1, 14 do
				if myToken ~= skidAnimToken or currentView ~= "MAIN" then
					return
				end
				local frac = step / 14
				local areaW = titleArea.AbsoluteSize.X
				local spawnX = areaW * 0.16 - frac * targetLeftW * 0.85
				local spawnY = titleArea.AbsoluteSize.Y * 0.54
				spawnTitleSmoke(spawnX, spawnY - 12)
				spawnTitleSmoke(spawnX, spawnY + 12)
				task.wait(0.055)
			end
		end)
	end

	-- Per-frame update for title smoke + subtle idle golden shimmer
	RunService.RenderStepped:Connect(function(dt)
		if not gui.Enabled then
			return
		end
		local clampedDt = math.min(dt, 0.05)

		if currentView == "MAIN" then
			local pulse = (math.sin(os.clock() * 2.6) + 1) * 0.5
			titleMain.TextColor3 = Color3.fromRGB(255, 206 + math.floor(pulse * 22), 56 + math.floor(pulse * 46))
		end

		for _, p in ipairs(titleSmokePool) do
			if p.Active then
				p.Age += clampedDt
				if p.Age >= p.MaxAge then
					p.Active = false
					p.Frame.Visible = false
				else
					p.X += p.VX * clampedDt
					p.Y += p.VY * clampedDt
					local frac = p.Age / p.MaxAge
					local curSz = math.floor(p.Size * (1 + frac * 1.45))
					p.Frame.Position = UDim2.fromOffset(math.floor(p.X - curSz * 0.5), math.floor(p.Y - curSz * 0.5))
					p.Frame.Size = UDim2.fromOffset(curSz, curSz)
					p.Frame.BackgroundTransparency = 0.22 + frac * 0.76
				end
			end
		end
	end)

	-----------------------------------------------------------------
	-- 4. RESPONSIVE LAYOUT
	-----------------------------------------------------------------
	local function applyLayout(st: InputResponsive.LayoutState)
		local sw = st.SafeSize.X
		local sh = st.SafeSize.Y

		local stackW = if st.IsPortrait
			then math.clamp(sw - 32, 260, 380)
			else math.clamp(math.floor(sw * 0.36), 310, 410)
		local btnH = if st.IsCompact and not st.IsPortrait then 56 else 68
		local gap = if st.IsCompact and not st.IsPortrait then 10 else 14

		mainList.Padding = UDim.new(0, gap)
		playList.Padding = UDim.new(0, gap)

		for _, b in ipairs({ playBtn, garageBtn, shopBtn, storyBtn, raceNowBtn, pvpBtn }) do
			b.Size = UDim2.new(1, 0, 0, math.max(InputResponsive.MIN_TOUCH_TARGET, btnH))
		end
		backBtn.Size = UDim2.new(0.66, 0, 0, if st.IsTouchDevice then 44 elseif st.IsCompact and not st.IsPortrait then 36 else 44)

		-- Title sizing
		local titleW = math.clamp(sw - 24, 280, 680)
		local titleH = if st.IsCompact and not st.IsPortrait then 86 else 112
		titleArea.Size = UDim2.fromOffset(titleW, titleH)
		titleArea.Position = UDim2.new(0.5, 0, 0, if st.IsCompact and not st.IsPortrait then 8 else math.floor(sh * 0.07))
		titleBanner.Size = UDim2.new(if st.IsPortrait then 0.94 else 0.78, 0, 0, if st.IsCompact and not st.IsPortrait then 70 else 86)

		local mainStackTop = titleArea.Position.Y.Offset + titleH + (if st.IsCompact and not st.IsPortrait then 8 else 22)
		local totalMainH = btnH * 3 + gap * 3 + 46
		mainStack.Size = UDim2.fromOffset(stackW, totalMainH)
		mainStack.Position = UDim2.new(0.5, 0, 0, math.min(mainStackTop, math.max(10, sh - (totalMainH + 24))))

		-- Play Menu header & stack
		local phW = math.clamp(stackW + 24, 280, 440)
		local phH = if st.IsCompact and not st.IsPortrait then 54 else 68
		playHeader.Size = UDim2.fromOffset(phW, phH)
		playHeader.Position = UDim2.new(0.5, 0, 0, if st.IsCompact and not st.IsPortrait then 8 else math.floor(sh * 0.08))

		local playStackTop = playHeader.Position.Y.Offset + phH + (if st.IsCompact and not st.IsPortrait then 12 else 24)
		playStack.Size = UDim2.fromOffset(stackW, btnH * 3 + gap * 3 + 48)
		playStack.Position = UDim2.new(0.5, 0, 0, math.min(playStackTop, math.max(10, sh - (btnH * 3 + gap * 3 + 74))))

		toastLbl.Size = UDim2.fromOffset(math.min(420, sw - 16), 30)
		local showPad = (st.InputMode == "Gamepad")
		gamepadHint.Visible = showPad
		if showPad then
			gamepadHint.Size = UDim2.fromOffset(math.min(460, sw - 16), 20)
			gamepadHint.Text = string.format(
				"[D-PAD] MOVE  •  [%s] SELECT  •  [%s] BACK",
				InputResponsive.GetGlyph("CONFIRM", st),
				InputResponsive.GetGlyph("BACK", st)
			)
		end
	end

	applyLayout(InputResponsive.GetState())
	InputResponsive.OnChanged(applyLayout)

	-----------------------------------------------------------------
	-- 5. PUBLIC API
	-----------------------------------------------------------------
	local api = {}

	function api.GetView(): MenuView
		return currentView
	end

	function api.FocusDefault()
		if not gui.Enabled or InputResponsive.GetState().InputMode ~= "Gamepad" then
			return
		end
		if currentView == "MAIN" then
			GuiService.SelectedObject = playBtn
		elseif currentView == "PLAY" then
			GuiService.SelectedObject = storyBtn
		end
	end

	function api.SetView(view: MenuView)
		local prev = currentView
		currentView = view
		gui.Enabled = (view ~= "HIDDEN")
		mainPage.Visible = (view == "MAIN")
		playPage.Visible = (view == "PLAY")

		if view == "HIDDEN" then
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
			return
		end

		applyLayout(InputResponsive.GetState())
		if view == "MAIN" and prev ~= "MAIN" then
			playTitleSkidAnim()
		end
		task.defer(api.FocusDefault)
	end

	function api.ShowToast(msg: string, isError: boolean?)
		showToast(msg, isError)
	end

	function api.SetLiveOpsBadges(rewardsCount: number, seasonCount: number, starterAvailable: boolean)
		if liveBadges.GIFTS then
			liveBadges.GIFTS.Visible = rewardsCount > 0
			liveBadges.GIFTS.Text = if rewardsCount > 9 then "9+" else tostring(rewardsCount)
		end
		if liveBadges.PASS then
			liveBadges.PASS.Visible = seasonCount > 0
			liveBadges.PASS.Text = if seasonCount > 9 then "9+" else tostring(seasonCount)
		end
		if liveBadges.STORE then
			liveBadges.STORE.Visible = starterAvailable
			liveBadges.STORE.Text = "75%"
			liveBadges.STORE.Size = UDim2.fromOffset(28, 16)
		end
	end

	return api
end

return MainMenuUI
