--!strict
-- RaceHUD.luau
-- Pixel Car Racer inspired racing HUD, Christmas tree lights, RPM shift bar,
-- multi-touch ergonomic controls, gamepad prompts, and responsive time slip.

local GuiService = game:GetService("GuiService")
local InputResponsive = require(script.Parent:WaitForChild("InputResponsive"))

local RaceHUD = {}

export type RaceHUDCallbacks = {
	OnGasChanged: (pressed: boolean) -> (),
	OnShiftUp: () -> (),
	OnShiftDown: () -> (),
	OnNosChanged: (pressed: boolean) -> (),
	OnStageFromBurnout: (() -> ())?,
	OnToggleMute: (() -> boolean)?,
	OnRaceAgain: () -> (),
	OnReturnGarage: () -> (),
	OnReturnMainMenu: (() -> ())?,
}

local function corner(_parent: Instance, _radius: number)
	-- Pure 2D Pixel Art UI: sharp 0px pixel-aligned corners!
end

local function stroke(parent: Instance, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 2
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.Parent = parent
end

function RaceHUD.Create(playerGui: PlayerGui, callbacks: RaceHUDCallbacks)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PixelRaceHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 15
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = playerGui

	local safeRoot = InputResponsive.CreateSafeRoot(gui)

	local isAutoCurrent = false
	local inBurnoutCurrent = false
	local lastPrimaryButtonText = "RACE AGAIN"

	-----------------------------------------------------------------
	-- TOP PROGRESS BAR, MUTE & EXIT BUTTONS
	-----------------------------------------------------------------
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"

	-- Subtle portrait-only racing hint pill (keeps racing playable in portrait while suggesting landscape)
	local rotateHintLbl = Instance.new("TextLabel")
	rotateHintLbl.Name = "RotateHint"
	rotateHintLbl.AnchorPoint = Vector2.new(0.5, 0)
	rotateHintLbl.Size = UDim2.fromOffset(210, 20)
	rotateHintLbl.Position = UDim2.new(0.5, 0, 0, 2)
	rotateHintLbl.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	rotateHintLbl.BackgroundTransparency = 0.25
	rotateHintLbl.Font = Enum.Font.Code
	rotateHintLbl.Text = "ROTATE FOR WIDER VIEW"
	rotateHintLbl.TextColor3 = Color3.fromRGB(165, 210, 255)
	rotateHintLbl.TextSize = 10
	rotateHintLbl.Visible = false
	rotateHintLbl.ZIndex = 12
	rotateHintLbl.Parent = safeRoot
	stroke(rotateHintLbl, Color3.fromRGB(72, 108, 165), 1)
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.Size = UDim2.new(0, 560, 0, 68)
	topBar.Position = UDim2.new(0.5, 0, 0, 0)
	topBar.BackgroundColor3 = Color3.fromRGB(16, 19, 28)
	topBar.BackgroundTransparency = 0.12
	topBar.Parent = safeRoot
	corner(topBar, 10)
	stroke(topBar, Color3.fromRGB(58, 68, 92), 2)

	local timerLbl = Instance.new("TextLabel")
	timerLbl.AnchorPoint = Vector2.new(0.5, 0)
	timerLbl.Size = UDim2.new(0.32, 0, 0, 26)
	timerLbl.Position = UDim2.new(0.5, 0, 0, 3)
	timerLbl.BackgroundTransparency = 1
	timerLbl.Font = Enum.Font.Code
	timerLbl.Text = "0.000s"
	timerLbl.TextColor3 = Color3.fromRGB(255, 220, 75)
	timerLbl.TextSize = 22
	timerLbl.Parent = topBar

	local distLbl = Instance.new("TextLabel")
	distLbl.Size = UDim2.new(0.36, -12, 0, 22)
	distLbl.Position = UDim2.new(0, 10, 0, 5)
	distLbl.BackgroundTransparency = 1
	distLbl.Font = Enum.Font.GothamBold
	distLbl.TextXAlignment = Enum.TextXAlignment.Left
	distLbl.TextTruncate = Enum.TextTruncate.AtEnd
	distLbl.Text = "ALPINE HWY • 1/4 MILE"
	distLbl.TextColor3 = Color3.fromRGB(145, 195, 255)
	distLbl.TextSize = 13
	distLbl.Parent = topBar

	local transLbl = Instance.new("TextLabel")
	transLbl.AnchorPoint = Vector2.new(1, 0)
	transLbl.Size = UDim2.new(0.34, -12, 0, 22)
	transLbl.Position = UDim2.new(1, -10, 0, 5)
	transLbl.BackgroundTransparency = 1
	transLbl.Font = Enum.Font.GothamBold
	transLbl.TextXAlignment = Enum.TextXAlignment.Right
	transLbl.TextTruncate = Enum.TextTruncate.AtEnd
	transLbl.Text = "MANUAL"
	transLbl.TextColor3 = Color3.fromRGB(185, 195, 215)
	transLbl.TextSize = 13
	transLbl.Parent = topBar

	local trackBg = Instance.new("Frame")
	trackBg.Size = UDim2.new(1, -24, 0, 18)
	trackBg.Position = UDim2.new(0, 12, 1, -24)
	trackBg.BackgroundColor3 = Color3.fromRGB(32, 37, 52)
	trackBg.Parent = topBar
	corner(trackBg, 5)

	local aiMarker = Instance.new("Frame")
	aiMarker.Size = UDim2.new(0, 16, 0, 8)
	aiMarker.Position = UDim2.new(0, 0, 0, 1)
	aiMarker.BackgroundColor3 = Color3.fromRGB(255, 85, 105)
	aiMarker.Parent = trackBg
	corner(aiMarker, 3)

	local playerMarker = Instance.new("Frame")
	playerMarker.Size = UDim2.new(0, 18, 0, 8)
	playerMarker.Position = UDim2.new(0, 0, 0, 9)
	playerMarker.BackgroundColor3 = Color3.fromRGB(70, 245, 145)
	playerMarker.Parent = trackBg
	corner(playerMarker, 3)

	-- Mute Audio button (Top Left)
	local muteBtn = Instance.new("TextButton")
	muteBtn.Name = "MuteBtn"
	muteBtn.Size = UDim2.fromOffset(44, 36)
	muteBtn.Position = UDim2.fromOffset(0, 4)
	muteBtn.BackgroundColor3 = Color3.fromRGB(34, 40, 56)
	muteBtn.Font = Enum.Font.GothamBlack
	muteBtn.Text = "SFX"
	muteBtn.TextColor3 = Color3.fromRGB(130, 240, 165)
	muteBtn.TextSize = 11
	muteBtn.Selectable = false
	muteBtn.Parent = safeRoot
	corner(muteBtn, 8)
	stroke(muteBtn, Color3.fromRGB(78, 92, 120), 1.5)
	muteBtn.Activated:Connect(function()
		if callbacks.OnToggleMute then
			local muted = callbacks.OnToggleMute()
			muteBtn.Text = if muted then "MUTE" else "SFX"
			muteBtn.TextColor3 = if muted then Color3.fromRGB(255, 105, 115) else Color3.fromRGB(130, 240, 165)
		end
	end)

	-- Exit to Garage button (Top Right)
	local exitBtn = Instance.new("TextButton")
	exitBtn.Name = "ExitBtn"
	exitBtn.AnchorPoint = Vector2.new(1, 0)
	exitBtn.Size = UDim2.fromOffset(130, 38)
	exitBtn.Position = UDim2.new(1, 0, 0, 4)
	exitBtn.BackgroundColor3 = Color3.fromRGB(40, 44, 58)
	exitBtn.Font = Enum.Font.GothamBold
	exitBtn.Text = "EXIT RACE"
	exitBtn.TextColor3 = Color3.fromRGB(230, 235, 245)
	exitBtn.TextSize = 12
	exitBtn.Selectable = false
	exitBtn.Parent = safeRoot
	corner(exitBtn, 8)
	stroke(exitBtn, Color3.fromRGB(90, 100, 125), 1.5)
	exitBtn.Activated:Connect(function()
		callbacks.OnReturnGarage()
	end)

	-----------------------------------------------------------------
	-- STORY / SPECIALTY CHALLENGE OBJECTIVE BANNER
	-----------------------------------------------------------------
	local objectiveLbl = Instance.new("TextLabel")
	objectiveLbl.Name = "ObjectivePill"
	objectiveLbl.AnchorPoint = Vector2.new(0.5, 0)
	objectiveLbl.Size = UDim2.new(0, 460, 0, 26)
	objectiveLbl.Position = UDim2.new(0.5, 0, 0, 74)
	objectiveLbl.BackgroundColor3 = Color3.fromRGB(22, 30, 48)
	objectiveLbl.BackgroundTransparency = 0.08
	objectiveLbl.Font = Enum.Font.GothamBlack
	objectiveLbl.Text = ""
	objectiveLbl.TextTruncate = Enum.TextTruncate.AtEnd
	objectiveLbl.TextColor3 = Color3.fromRGB(255, 225, 90)
	objectiveLbl.TextSize = 13
	objectiveLbl.Visible = false
	objectiveLbl.Parent = safeRoot
	corner(objectiveLbl, 7)
	stroke(objectiveLbl, Color3.fromRGB(255, 195, 65), 1.5)

	-----------------------------------------------------------------
	-- PRE-STAGE BURNOUT BOX GAUGE (SHOWN BEFORE STAGING)
	-----------------------------------------------------------------
	local burnoutFrame = Instance.new("Frame")
	burnoutFrame.Name = "BurnoutBox"
	burnoutFrame.AnchorPoint = Vector2.new(0.5, 0)
	burnoutFrame.Size = UDim2.new(0, 390, 0, 128)
	burnoutFrame.Position = UDim2.new(0.5, 0, 0, 104)
	burnoutFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	burnoutFrame.BackgroundTransparency = 0.08
	burnoutFrame.Visible = false
	burnoutFrame.Parent = safeRoot
	corner(burnoutFrame, 12)
	stroke(burnoutFrame, Color3.fromRGB(255, 165, 45), 2)

	local burnoutScale = Instance.new("UIScale")
	burnoutScale.Parent = burnoutFrame

	local burnoutTitle = Instance.new("TextLabel")
	burnoutTitle.Size = UDim2.new(1, -20, 0, 22)
	burnoutTitle.Position = UDim2.new(0, 10, 0, 8)
	burnoutTitle.BackgroundTransparency = 1
	burnoutTitle.Font = Enum.Font.GothamBlack
	burnoutTitle.Text = "BURNOUT BOX — HOLD [W] TO HEAT TIRES"
	burnoutTitle.TextColor3 = Color3.fromRGB(255, 210, 75)
	burnoutTitle.TextSize = 14
	burnoutTitle.Parent = burnoutFrame

	local tempTrack = Instance.new("Frame")
	tempTrack.Size = UDim2.new(1, -28, 0, 22)
	tempTrack.Position = UDim2.new(0, 14, 0, 36)
	tempTrack.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
	tempTrack.Parent = burnoutFrame
	corner(tempTrack, 6)

	-- Highlighted optimal 85%-100% green zone
	local optimalZone = Instance.new("Frame")
	optimalZone.Size = UDim2.new(0.15, 0, 1, 0)
	optimalZone.Position = UDim2.new(0.85, 0, 0, 0)
	optimalZone.BackgroundColor3 = Color3.fromRGB(55, 220, 120)
	optimalZone.BackgroundTransparency = 0.55
	optimalZone.BorderSizePixel = 0
	optimalZone.Parent = tempTrack
	corner(optimalZone, 4)

	local tempFill = Instance.new("Frame")
	tempFill.Size = UDim2.new(0.22, 0, 1, 0)
	tempFill.BackgroundColor3 = Color3.fromRGB(85, 185, 255)
	tempFill.BorderSizePixel = 0
	tempFill.Parent = tempTrack
	corner(tempFill, 6)

	local tempLbl = Instance.new("TextLabel")
	tempLbl.Size = UDim2.new(1, -20, 0, 20)
	tempLbl.Position = UDim2.new(0, 10, 0, 62)
	tempLbl.BackgroundTransparency = 1
	tempLbl.Font = Enum.Font.Code
	tempLbl.Text = "TIRE TEMP: 22% (COLD)  |  AUTO-STAGE: 5.0s"
	tempLbl.TextColor3 = Color3.fromRGB(210, 225, 248)
	tempLbl.TextSize = 13
	tempLbl.Parent = burnoutFrame

	local stageNowBtn = Instance.new("TextButton")
	stageNowBtn.Size = UDim2.new(0, 220, 0, 34)
	stageNowBtn.Position = UDim2.new(0.5, -110, 1, -41)
	stageNowBtn.BackgroundColor3 = Color3.fromRGB(45, 175, 95)
	stageNowBtn.Font = Enum.Font.GothamBlack
	stageNowBtn.Text = "ROLL TO STAGE [E]"
	stageNowBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	stageNowBtn.TextSize = 14
	stageNowBtn.Selectable = false
	stageNowBtn.Parent = burnoutFrame
	corner(stageNowBtn, 8)
	InputResponsive.BindInstantTapButton(stageNowBtn, function()
		if callbacks.OnStageFromBurnout then
			callbacks.OnStageFromBurnout()
		end
	end)

	-----------------------------------------------------------------
	-- CHRISTMAS TREE STAGING LIGHTS (CENTER-TOP)
	-----------------------------------------------------------------
	local treeFrame = Instance.new("Frame")
	treeFrame.Name = "ChristmasTree"
	treeFrame.AnchorPoint = Vector2.new(0.5, 0)
	treeFrame.Size = UDim2.new(0, 92, 0, 220)
	treeFrame.Position = UDim2.new(0.5, 0, 0, 104)
	treeFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	treeFrame.Parent = safeRoot
	corner(treeFrame, 12)
	stroke(treeFrame, Color3.fromRGB(75, 82, 98), 2)

	local treeScale = Instance.new("UIScale")
	treeScale.Parent = treeFrame

	local bulbDefs = {
		{ Name = "Amber1", Y = 14, Off = Color3.fromRGB(58, 45, 18), On = Color3.fromRGB(255, 195, 35) },
		{ Name = "Amber2", Y = 54, Off = Color3.fromRGB(58, 45, 18), On = Color3.fromRGB(255, 195, 35) },
		{ Name = "Amber3", Y = 94, Off = Color3.fromRGB(58, 45, 18), On = Color3.fromRGB(255, 195, 35) },
		{ Name = "Green", Y = 136, Off = Color3.fromRGB(20, 58, 32), On = Color3.fromRGB(55, 255, 115) },
		{ Name = "Red", Y = 178, Off = Color3.fromRGB(62, 22, 24), On = Color3.fromRGB(255, 45, 55) },
	}
	local bulbs: { [string]: { Frame: Frame, Off: Color3, On: Color3 } } = {}
	for _, b in ipairs(bulbDefs) do
		local f = Instance.new("Frame")
		f.Name = b.Name
		f.Size = UDim2.new(0, 32, 0, 32)
		f.Position = UDim2.new(0.5, -16, 0, b.Y)
		f.BackgroundColor3 = b.Off
		f.Parent = treeFrame
		corner(f, 16)
		stroke(f, Color3.fromRGB(45, 48, 56), 2)
		bulbs[b.Name] = { Frame = f, Off = b.Off, On = b.On }
	end

	-----------------------------------------------------------------
	-- CALLOUT BANNER (PERFECT SHIFT / LAUNCH HINT)
	-----------------------------------------------------------------
	local calloutLbl = Instance.new("TextLabel")
	calloutLbl.Name = "Callout"
	calloutLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	calloutLbl.Size = UDim2.new(0, 600, 0, 40)
	calloutLbl.Position = UDim2.new(0.5, 0, 0.44, 0)
	calloutLbl.BackgroundTransparency = 1
	calloutLbl.Font = Enum.Font.GothamBlack
	calloutLbl.Text = ""
	calloutLbl.TextScaled = true
	calloutLbl.TextColor3 = Color3.fromRGB(255, 245, 130)
	calloutLbl.TextStrokeTransparency = 0.2
	calloutLbl.Parent = safeRoot
	local calloutMaxTxt = Instance.new("UITextSizeConstraint")
	calloutMaxTxt.MinTextSize = 12
	calloutMaxTxt.MaxTextSize = 26
	calloutMaxTxt.Parent = calloutLbl

	-----------------------------------------------------------------
	-- BOTTOM DASHBOARD CLUSTER (TACHOMETER, GEAR, MPH, PSI, NOS)
	-----------------------------------------------------------------
	local dash = Instance.new("Frame")
	dash.Name = "Dashboard"
	dash.AnchorPoint = Vector2.new(0.5, 1)
	dash.Size = UDim2.new(0, 450, 0, 146)
	dash.Position = UDim2.new(0.5, 0, 1, -4)
	dash.BackgroundColor3 = Color3.fromRGB(14, 17, 25)
	dash.BackgroundTransparency = 0.08
	dash.Parent = safeRoot
	corner(dash, 14)
	stroke(dash, Color3.fromRGB(65, 76, 102), 2)

	local dashScale = Instance.new("UIScale")
	dashScale.Parent = dash

	-- 24 LED RPM Segments
	local rpmSegments: { Frame } = {}
	local SEG_COUNT = 24
	for i = 1, SEG_COUNT do
		local seg = Instance.new("Frame")
		seg.Size = UDim2.new(0, 14, 0, 26)
		seg.Position = UDim2.new(0, 18 + (i - 1) * 17.5, 0, 16)
		seg.BackgroundColor3 = Color3.fromRGB(32, 36, 48)
		seg.BorderSizePixel = 0
		seg.Parent = dash
		corner(seg, 3)
		rpmSegments[i] = seg
	end

	-- Shift Light indicator
	local shiftLight = Instance.new("TextLabel")
	shiftLight.Size = UDim2.new(0, 104, 0, 24)
	shiftLight.Position = UDim2.new(0.5, -52, 0, 48)
	shiftLight.BackgroundColor3 = Color3.fromRGB(36, 40, 52)
	shiftLight.Font = Enum.Font.GothamBlack
	shiftLight.Text = "SHIFT!"
	shiftLight.TextColor3 = Color3.fromRGB(95, 105, 125)
	shiftLight.TextSize = 14
	shiftLight.Parent = dash
	corner(shiftLight, 6)

	-- Digital Gear Box
	local gearBox = Instance.new("Frame")
	gearBox.Size = UDim2.new(0, 72, 0, 74)
	gearBox.Position = UDim2.new(0, 20, 0, 56)
	gearBox.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
	gearBox.Parent = dash
	corner(gearBox, 10)
	stroke(gearBox, Color3.fromRGB(90, 105, 140), 1.5)

	local gearTitle = Instance.new("TextLabel")
	gearTitle.Size = UDim2.new(1, 0, 0, 16)
	gearTitle.Position = UDim2.new(0, 0, 0, 4)
	gearTitle.BackgroundTransparency = 1
	gearTitle.Font = Enum.Font.GothamBold
	gearTitle.Text = "GEAR"
	gearTitle.TextColor3 = Color3.fromRGB(130, 145, 175)
	gearTitle.TextSize = 11
	gearTitle.Parent = gearBox

	local gearLbl = Instance.new("TextLabel")
	gearLbl.Size = UDim2.new(1, 0, 0, 52)
	gearLbl.Position = UDim2.new(0, 0, 0, 18)
	gearLbl.BackgroundTransparency = 1
	gearLbl.Font = Enum.Font.Code
	gearLbl.Text = "N"
	gearLbl.TextColor3 = Color3.fromRGB(255, 220, 70)
	gearLbl.TextSize = 44
	gearLbl.Parent = gearBox

	-- Speedometer (MPH + RPM)
	local mphLbl = Instance.new("TextLabel")
	mphLbl.Size = UDim2.new(0, 160, 0, 46)
	mphLbl.Position = UDim2.new(0, 106, 0, 72)
	mphLbl.BackgroundTransparency = 1
	mphLbl.Font = Enum.Font.Code
	mphLbl.TextXAlignment = Enum.TextXAlignment.Left
	mphLbl.Text = "0 MPH"
	mphLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
	mphLbl.TextSize = 32
	mphLbl.Parent = dash

	local rpmLbl = Instance.new("TextLabel")
	rpmLbl.Size = UDim2.new(0, 160, 0, 20)
	rpmLbl.Position = UDim2.new(0, 106, 0, 114)
	rpmLbl.BackgroundTransparency = 1
	rpmLbl.Font = Enum.Font.Code
	rpmLbl.TextXAlignment = Enum.TextXAlignment.Left
	rpmLbl.Text = "950 RPM"
	rpmLbl.TextColor3 = Color3.fromRGB(150, 165, 195)
	rpmLbl.TextSize = 14
	rpmLbl.Parent = dash

	-- Boost PSI Bar
	local psiTitle = Instance.new("TextLabel")
	psiTitle.Size = UDim2.new(0, 148, 0, 16)
	psiTitle.Position = UDim2.new(1, -166, 0, 62)
	psiTitle.BackgroundTransparency = 1
	psiTitle.Font = Enum.Font.GothamBold
	psiTitle.TextXAlignment = Enum.TextXAlignment.Left
	psiTitle.Text = "BOOST: 0.0 PSI"
	psiTitle.TextColor3 = Color3.fromRGB(115, 215, 255)
	psiTitle.TextSize = 12
	psiTitle.Parent = dash

	local psiBg = Instance.new("Frame")
	psiBg.Size = UDim2.new(0, 148, 0, 12)
	psiBg.Position = UDim2.new(1, -166, 0, 80)
	psiBg.BackgroundColor3 = Color3.fromRGB(30, 36, 50)
	psiBg.Parent = dash
	corner(psiBg, 4)

	local psiFill = Instance.new("Frame")
	psiFill.Size = UDim2.new(0, 0, 1, 0)
	psiFill.BackgroundColor3 = Color3.fromRGB(65, 210, 255)
	psiFill.Parent = psiBg
	corner(psiFill, 4)

	-- NOS Bar
	local nosTitle = Instance.new("TextLabel")
	nosTitle.Size = UDim2.new(0, 148, 0, 16)
	nosTitle.Position = UDim2.new(1, -166, 0, 100)
	nosTitle.BackgroundTransparency = 1
	nosTitle.Font = Enum.Font.GothamBold
	nosTitle.TextXAlignment = Enum.TextXAlignment.Left
	nosTitle.Text = "NOS: N/A"
	nosTitle.TextColor3 = Color3.fromRGB(130, 165, 255)
	nosTitle.TextSize = 12
	nosTitle.Parent = dash

	local nosBg = Instance.new("Frame")
	nosBg.Size = UDim2.new(0, 148, 0, 12)
	nosBg.Position = UDim2.new(1, -166, 0, 118)
	nosBg.BackgroundColor3 = Color3.fromRGB(30, 36, 50)
	nosBg.Parent = dash
	corner(nosBg, 4)

	local nosFill = Instance.new("Frame")
	nosFill.Size = UDim2.new(0, 0, 1, 0)
	nosFill.BackgroundColor3 = Color3.fromRGB(80, 130, 255)
	nosFill.Parent = nosBg
	corner(nosFill, 4)

	-----------------------------------------------------------------
	-- ERGONOMIC TWO-THUMB MULTI-TOUCH PEDALS & SHIFTERS
	-- Left thumb: SHIFT +, SHIFT -, NOS  |  Right thumb: BIG GAS PEDAL
	-----------------------------------------------------------------
	local function makeActionBtn(name: string, text: string, bg: Color3): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.BackgroundColor3 = bg
		btn.Font = Enum.Font.GothamBlack
		btn.Text = text
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.TextScaled = true
		btn.AutoButtonColor = true
		btn.Selectable = false
		btn.Parent = safeRoot
		corner(btn, 12)
		stroke(btn, Color3.fromRGB(255, 255, 255), 1.5)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 6)
		pad.PaddingRight = UDim.new(0, 6)
		pad.PaddingTop = UDim.new(0, 6)
		pad.PaddingBottom = UDim.new(0, 6)
		pad.Parent = btn
		local tc = Instance.new("UITextSizeConstraint")
		tc.MinTextSize = 10
		tc.MaxTextSize = 17
		tc.Parent = btn
		return btn
	end

	local shiftUpBtn = makeActionBtn("ShiftUp", "SHIFT +\n[E]", Color3.fromRGB(225, 145, 30))
	shiftUpBtn.AnchorPoint = Vector2.new(0, 1)
	InputResponsive.BindInstantTapButton(shiftUpBtn, function()
		callbacks.OnShiftUp()
	end)

	local shiftDownBtn = makeActionBtn("ShiftDown", "SHIFT -\n[Q]", Color3.fromRGB(54, 62, 82))
	shiftDownBtn.AnchorPoint = Vector2.new(0, 1)
	InputResponsive.BindInstantTapButton(shiftDownBtn, function()
		callbacks.OnShiftDown()
	end)

	local nosBtn = makeActionBtn("NosBtn", "NOS\n[F]", Color3.fromRGB(45, 95, 235))
	nosBtn.AnchorPoint = Vector2.new(0, 1)
	local clearNosHold = InputResponsive.BindHoldButton(nosBtn, function(pressed)
		callbacks.OnNosChanged(pressed)
	end)

	local gasBtn = makeActionBtn("GasPedal", "GAS\n[HOLD W]", Color3.fromRGB(35, 165, 85))
	gasBtn.AnchorPoint = Vector2.new(1, 1)
	local clearGasHold = InputResponsive.BindHoldButton(gasBtn, function(pressed)
		callbacks.OnGasChanged(pressed)
	end)

	-----------------------------------------------------------------
	-- FINISH TIME SLIP RESULTS MODAL
	-----------------------------------------------------------------
	local resultsBackdrop = Instance.new("Frame")
	resultsBackdrop.Name = "ResultsModal"
	resultsBackdrop.Size = UDim2.fromScale(1, 1)
	resultsBackdrop.BackgroundColor3 = Color3.fromRGB(6, 8, 14)
	resultsBackdrop.BackgroundTransparency = 0.45
	resultsBackdrop.Visible = false
	resultsBackdrop.ZIndex = 20
	resultsBackdrop.Parent = gui

	local slip = Instance.new("Frame")
	slip.AnchorPoint = Vector2.new(0.5, 0.5)
	slip.Size = UDim2.new(0, 456, 0, 492)
	slip.Position = UDim2.fromScale(0.5, 0.5)
	slip.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
	slip.ZIndex = 21
	slip.Parent = resultsBackdrop
	corner(slip, 14)
	stroke(slip, Color3.fromRGB(85, 100, 135), 2.5)

	local slipScale = Instance.new("UIScale")
	slipScale.Parent = slip

	local resultBanner = Instance.new("TextLabel")
	resultBanner.Size = UDim2.new(1, -24, 0, 52)
	resultBanner.Position = UDim2.new(0, 12, 0, 14)
	resultBanner.BackgroundTransparency = 1
	resultBanner.Font = Enum.Font.GothamBlack
	resultBanner.Text = "VICTORY!"
	resultBanner.TextColor3 = Color3.fromRGB(80, 250, 140)
	resultBanner.TextSize = 36
	resultBanner.ZIndex = 22
	resultBanner.Parent = slip

	local recordBadge = Instance.new("TextLabel")
	recordBadge.Size = UDim2.new(0, 220, 0, 24)
	recordBadge.Position = UDim2.new(0.5, -110, 0, 66)
	recordBadge.BackgroundColor3 = Color3.fromRGB(235, 185, 35)
	recordBadge.Font = Enum.Font.GothamBlack
	recordBadge.Text = "NEW PERSONAL BEST!"
	recordBadge.TextColor3 = Color3.fromRGB(20, 22, 28)
	recordBadge.TextSize = 13
	recordBadge.Visible = false
	recordBadge.ZIndex = 22
	recordBadge.Parent = slip
	corner(recordBadge, 6)

	local slipText = Instance.new("TextLabel")
	slipText.Size = UDim2.new(1, -48, 0, 248)
	slipText.Position = UDim2.new(0, 24, 0, 100)
	slipText.BackgroundColor3 = Color3.fromRGB(12, 15, 22)
	slipText.Font = Enum.Font.Code
	slipText.TextXAlignment = Enum.TextXAlignment.Left
	slipText.TextYAlignment = Enum.TextYAlignment.Top
	slipText.TextColor3 = Color3.fromRGB(225, 232, 245)
	slipText.TextSize = 15
	slipText.Text = ""
	slipText.ZIndex = 22
	slipText.Parent = slip
	corner(slipText, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 16)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = slipText

	local toGarageBtn: TextButton
	local toMainMenuBtn: TextButton

	local raceAgainBtn = Instance.new("TextButton")
	raceAgainBtn.Name = "RaceAgainBtn"
	raceAgainBtn.Size = UDim2.new(0, 198, 0, 46)
	raceAgainBtn.Position = UDim2.new(0, 24, 1, -110)
	raceAgainBtn.BackgroundColor3 = Color3.fromRGB(45, 180, 95)
	raceAgainBtn.Font = Enum.Font.GothamBlack
	raceAgainBtn.Text = "RACE AGAIN"
	raceAgainBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	raceAgainBtn.TextSize = 15
	raceAgainBtn.Selectable = true
	raceAgainBtn.ZIndex = 22
	raceAgainBtn.Parent = slip
	corner(raceAgainBtn, 10)
	raceAgainBtn.Activated:Connect(function()
		resultsBackdrop.Visible = false
		if GuiService.SelectedObject == raceAgainBtn or GuiService.SelectedObject == toGarageBtn or GuiService.SelectedObject == toMainMenuBtn then
			GuiService.SelectedObject = nil
		end
		callbacks.OnRaceAgain()
	end)

	toGarageBtn = Instance.new("TextButton")
	toGarageBtn.Name = "ToGarageBtn"
	toGarageBtn.Size = UDim2.new(0, 198, 0, 46)
	toGarageBtn.Position = UDim2.new(1, -222, 1, -110)
	toGarageBtn.BackgroundColor3 = Color3.fromRGB(58, 92, 160)
	toGarageBtn.Font = Enum.Font.GothamBlack
	toGarageBtn.Text = "CONTINUE"
	toGarageBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	toGarageBtn.TextSize = 15
	toGarageBtn.Selectable = true
	toGarageBtn.ZIndex = 22
	toGarageBtn.Parent = slip
	corner(toGarageBtn, 10)
	toGarageBtn.Activated:Connect(function()
		resultsBackdrop.Visible = false
		if GuiService.SelectedObject == raceAgainBtn or GuiService.SelectedObject == toGarageBtn or GuiService.SelectedObject == toMainMenuBtn then
			GuiService.SelectedObject = nil
		end
		callbacks.OnReturnGarage()
	end)

	toMainMenuBtn = Instance.new("TextButton")
	toMainMenuBtn.Name = "ToMainMenuBtn"
	toMainMenuBtn.Size = UDim2.new(1, -48, 0, 38)
	toMainMenuBtn.Position = UDim2.new(0, 24, 1, -54)
	toMainMenuBtn.BackgroundColor3 = Color3.fromRGB(44, 50, 68)
	toMainMenuBtn.Font = Enum.Font.GothamBlack
	toMainMenuBtn.Text = "MAIN MENU"
	toMainMenuBtn.TextColor3 = Color3.fromRGB(220, 230, 248)
	toMainMenuBtn.TextSize = 13
	toMainMenuBtn.Selectable = true
	toMainMenuBtn.ZIndex = 22
	toMainMenuBtn.Parent = slip
	corner(toMainMenuBtn, 8)
	toMainMenuBtn.Activated:Connect(function()
		resultsBackdrop.Visible = false
		if GuiService.SelectedObject == raceAgainBtn or GuiService.SelectedObject == toGarageBtn or GuiService.SelectedObject == toMainMenuBtn then
			GuiService.SelectedObject = nil
		end
		if callbacks.OnReturnMainMenu then
			callbacks.OnReturnMainMenu()
		else
			callbacks.OnReturnGarage()
		end
	end)

	-----------------------------------------------------------------
	-- DYNAMIC INPUT PROMPTS & RESPONSIVE LAYOUT ENGINE
	-----------------------------------------------------------------
	local function refreshInputLabels(st: InputResponsive.LayoutState)
		local gGas = InputResponsive.GetGlyph("GAS", st)
		local gUp = InputResponsive.GetGlyph("SHIFT_UP", st)
		local gDn = InputResponsive.GetGlyph("SHIFT_DOWN", st)
		local gNos = InputResponsive.GetGlyph("NOS", st)
		local gStage = InputResponsive.GetGlyph("STAGE", st)
		local gOk = InputResponsive.GetGlyph("CONFIRM", st)
		local gBack = InputResponsive.GetGlyph("BACK", st)

		if st.InputMode == "Touch" then
			gasBtn.Text = "GAS\nHOLD"
			shiftUpBtn.Text = if inBurnoutCurrent then "STAGE!" else "SHIFT +"
			shiftDownBtn.Text = "SHIFT -"
			nosBtn.Text = "NOS"
			burnoutTitle.Text = "BURNOUT BOX — HOLD GAS TO HEAT TIRES"
			stageNowBtn.Text = "ROLL TO STAGE"
			transLbl.Text = if isAutoCurrent then "AUTO" else "MANUAL"
		elseif st.InputMode == "Gamepad" then
			gasBtn.Text = string.format("GAS\n[%s]", gGas)
			shiftUpBtn.Text = if inBurnoutCurrent
				then string.format("STAGE\n[%s]", gStage)
				else string.format("SHIFT +\n[%s]", gUp)
			shiftDownBtn.Text = string.format("SHIFT -\n[%s]", gDn)
			nosBtn.Text = string.format("NOS\n[%s]", gNos)
			burnoutTitle.Text = string.format("BURNOUT BOX — HOLD [%s] TO HEAT TIRES", gGas)
			stageNowBtn.Text = string.format("ROLL TO STAGE [%s]", gStage)
			transLbl.Text = if isAutoCurrent then "AUTO" else string.format("MANUAL [%s]", gUp)
		else
			gasBtn.Text = "GAS\n[HOLD W]"
			shiftUpBtn.Text = if inBurnoutCurrent then "STAGE!\n[E]" else "SHIFT +\n[E]"
			shiftDownBtn.Text = "SHIFT -\n[Q]"
			nosBtn.Text = "NOS\n[F / SPACE]"
			burnoutTitle.Text = "BURNOUT BOX — HOLD [W] TO HEAT TIRES"
			stageNowBtn.Text = "ROLL TO STAGE [E]"
			transLbl.Text = if isAutoCurrent then "AUTO TRANS" else "MANUAL [E/Q]"
		end

		if st.InputMode == "Gamepad" then
			raceAgainBtn.Text = string.format("%s [%s]", lastPrimaryButtonText, gOk)
			toGarageBtn.Text = string.format("CONTINUE [%s]", gBack)
			-- Slightly translucent prompt badges when playing on controller
			gasBtn.BackgroundTransparency = 0.25
			shiftUpBtn.BackgroundTransparency = 0.25
			shiftDownBtn.BackgroundTransparency = 0.28
			nosBtn.BackgroundTransparency = 0.25
		else
			raceAgainBtn.Text = lastPrimaryButtonText
			toGarageBtn.Text = "CONTINUE"
			gasBtn.BackgroundTransparency = 0
			shiftUpBtn.BackgroundTransparency = 0
			shiftDownBtn.BackgroundTransparency = 0
			nosBtn.BackgroundTransparency = 0
		end
	end

	local function applyLayout(st: InputResponsive.LayoutState)
		local sw = st.SafeSize.X
		local sh = st.SafeSize.Y
		local topUsedH = 74
		local bottomUsedH = 152

		-- 1. TOP BAR + MUTE + EXIT (enforce >= 44px height on touch devices)
		local touchBtnH = if st.IsTouchDevice then 44 else 32
		rotateHintLbl.Visible = st.IsPortrait
		if st.IsPortrait or sw < 520 then
			muteBtn.Size = UDim2.fromOffset(math.max(48, touchBtnH), touchBtnH)
			muteBtn.Position = UDim2.fromOffset(0, 0)

			exitBtn.Size = UDim2.fromOffset(82, touchBtnH)
			exitBtn.Position = UDim2.new(1, 0, 0, 0)
			exitBtn.Text = "MENU"
			exitBtn.TextSize = 11

			rotateHintLbl.Position = UDim2.new(0.5, 0, 0, math.floor((touchBtnH - 20) * 0.5))
			topBar.Size = UDim2.fromOffset(sw, 54)
			topBar.Position = UDim2.new(0.5, 0, 0, touchBtnH + 4)
			timerLbl.TextSize = 18
			distLbl.TextSize = 11
			transLbl.TextSize = 11
			trackBg.Size = UDim2.new(1, -18, 0, 16)
			trackBg.Position = UDim2.new(0, 9, 1, -21)
			topUsedH = touchBtnH + 62
		elseif st.IsCompact then
			local cmpBtnH = if st.IsTouchDevice then 44 else 34
			muteBtn.Size = UDim2.fromOffset(44, cmpBtnH)
			muteBtn.Position = UDim2.fromOffset(0, 4)

			exitBtn.Size = UDim2.fromOffset(78, cmpBtnH)
			exitBtn.Position = UDim2.new(1, 0, 0, 4)
			exitBtn.Text = "MENU"
			exitBtn.TextSize = 11

			local tbW = math.clamp(sw - 140, 260, 460)
			topBar.Size = UDim2.fromOffset(tbW, 52)
			topBar.Position = UDim2.new(0.5, -16, 0, 0)
			timerLbl.TextSize = 18
			distLbl.TextSize = 11
			transLbl.TextSize = 11
			trackBg.Size = UDim2.new(1, -18, 0, 15)
			trackBg.Position = UDim2.new(0, 9, 1, -20)
			topUsedH = 56
		else
			muteBtn.Size = UDim2.fromOffset(48, 38)
			muteBtn.Position = UDim2.fromOffset(0, 4)

			exitBtn.Size = UDim2.fromOffset(132, 38)
			exitBtn.Position = UDim2.new(1, 0, 0, 4)
			exitBtn.Text = "EXIT RACE"
			exitBtn.TextSize = 12

			local tbW = math.min(560, sw - 290)
			topBar.Size = UDim2.fromOffset(tbW, 68)
			topBar.Position = UDim2.new(0.5, 0, 0, 0)
			timerLbl.TextSize = 22
			distLbl.TextSize = 13
			transLbl.TextSize = 13
			trackBg.Size = UDim2.new(1, -24, 0, 18)
			trackBg.Position = UDim2.new(0, 12, 1, -24)
			topUsedH = 74
		end

		-- 2. OBJECTIVE PILL
		objectiveLbl.Size = UDim2.fromOffset(math.min(440, sw - 12), if st.IsCompact then 22 else 26)
		objectiveLbl.Position = UDim2.new(0.5, 0, 0, topUsedH + 2)
		objectiveLbl.TextSize = if st.IsCompact then 11 else 13

		-- 3. BOTTOM DASHBOARD & ERGONOMIC CONTROLS (ZERO OVERLAP)
		if st.IsPortrait or sw < 520 then
			-- Portrait phone: Big thumb controls at very bottom, Dashboard cleanly above them!
			local ctrlH = 118
			local gasW = math.clamp(math.floor(sw * 0.31), 98, 132)
			gasBtn.Size = UDim2.fromOffset(gasW, ctrlH)
			gasBtn.Position = UDim2.new(1, 0, 1, 0)

			local upW = math.clamp(math.floor(sw * 0.30), 96, 128)
			local dnW = math.clamp(math.floor(sw * 0.21), 66, 88)
			shiftUpBtn.Size = UDim2.fromOffset(upW, 68)
			shiftUpBtn.Position = UDim2.new(0, 0, 1, 0)

			shiftDownBtn.Size = UDim2.fromOffset(dnW, 48)
			shiftDownBtn.Position = UDim2.new(0, upW + 8, 1, 0)

			nosBtn.Size = UDim2.fromOffset(upW, 44)
			nosBtn.Position = UDim2.new(0, 0, 1, -74)

			local dScale = math.clamp((sw - 4) / 450, 0.58, 0.96)
			dashScale.Scale = dScale
			dash.Position = UDim2.new(0.5, 0, 1, -(ctrlH + 8))
			bottomUsedH = ctrlH + 8 + math.floor(146 * dScale) + 6
		elseif st.IsCompact then
			-- Landscape phone: Left = SHIFT+ / SHIFT- / NOS, Right = GAS, Center = scaled Dash
			local gasW = math.clamp(math.floor(sw * 0.145), 86, 114)
			local gasH = math.clamp(math.floor(sh * 0.36), 94, 126)
			gasBtn.Size = UDim2.fromOffset(gasW, gasH)
			gasBtn.Position = UDim2.new(1, 0, 1, 0)

			local upW = math.clamp(math.floor(sw * 0.135), 82, 108)
			local upH = math.clamp(math.floor(sh * 0.20), 54, 72)
			local dnW = math.clamp(math.floor(sw * 0.088), 52, 70)
			local dnH = math.clamp(math.floor(sh * 0.14), if st.IsTouchDevice then 44 else 40, 52)
			local nosH = math.clamp(math.floor(sh * 0.14), if st.IsTouchDevice then 44 else 38, 52)

			shiftUpBtn.Size = UDim2.fromOffset(upW, upH)
			shiftUpBtn.Position = UDim2.new(0, 0, 1, 0)

			shiftDownBtn.Size = UDim2.fromOffset(dnW, dnH)
			shiftDownBtn.Position = UDim2.new(0, upW + 6, 1, 0)

			nosBtn.Size = UDim2.fromOffset(upW, nosH)
			nosBtn.Position = UDim2.new(0, 0, 1, -(upH + 6))

			local leftFootprint = upW + 6 + dnW
			local rightFootprint = gasW
			local availMidW = math.max(180, sw - leftFootprint - rightFootprint - 14)
			local dScale = math.clamp(math.min(availMidW / 450, (sh * 0.38) / 146), 0.52, 0.92)
			dashScale.Scale = dScale
			local midCenterX = leftFootprint + 7 + (availMidW * 0.5)
			dash.Position = UDim2.new(0, math.floor(midCenterX), 1, 0)
			bottomUsedH = math.max(gasH, math.floor(146 * dScale)) + 6
		else
			-- Desktop / Large Tablet
			gasBtn.Size = UDim2.fromOffset(124, 144)
			gasBtn.Position = UDim2.new(1, -6, 1, -4)

			shiftUpBtn.Size = UDim2.fromOffset(118, 76)
			shiftUpBtn.Position = UDim2.new(0, 6, 1, -4)

			shiftDownBtn.Size = UDim2.fromOffset(82, 54)
			shiftDownBtn.Position = UDim2.new(0, 132, 1, -4)

			nosBtn.Size = UDim2.fromOffset(118, 58)
			nosBtn.Position = UDim2.new(0, 6, 1, -88)

			dashScale.Scale = 1
			dash.Position = UDim2.new(0.5, 0, 1, -4)
			bottomUsedH = 154
		end

		-- 4. MIDDLE ELEMENTS (BURNOUT BOX, CHRISTMAS TREE, CALLOUT) — GUARANTEED CLEARANCE
		local objOffset = if objectiveLbl.Visible then (if st.IsCompact then 26 else 32) else 4
		local midTop = topUsedH + objOffset
		local midH = math.max(96, sh - midTop - bottomUsedH - 6)

		local bScale = math.clamp(math.min((sw - 16) / 390, (midH - 6) / 128), 0.60, 1.0)
		burnoutScale.Scale = bScale
		burnoutFrame.Position = UDim2.new(0.5, 0, 0, midTop + 2)

		local tScale = math.clamp((midH - 6) / 220, 0.52, 1.0)
		treeScale.Scale = tScale
		treeFrame.Position = UDim2.new(0.5, 0, 0, midTop + 2)

		calloutLbl.Size = UDim2.fromOffset(math.min(600, sw - 20), if st.IsCompact then 30 else 40)
		calloutLbl.Position = UDim2.new(0.5, 0, 0, math.floor(midTop + midH * 0.52))

		-- 5. FINISH RESULTS TIME SLIP MODAL
		local sScale = math.clamp(math.min((sw - 14) / 456, (sh - 14) / 492), 0.52, 1.0)
		slipScale.Scale = sScale
		local centerX = st.SafeLeft + st.SafeSize.X * 0.5
		local centerY = st.SafeTop + st.SafeSize.Y * 0.5
		slip.Position = UDim2.fromOffset(math.floor(centerX), math.floor(centerY))

		refreshInputLabels(st)
	end

	applyLayout(InputResponsive.GetState())
	InputResponsive.OnChanged(applyLayout)

	-----------------------------------------------------------------
	-- PUBLIC CONTROLLER METHODS
	-----------------------------------------------------------------
	local hud = {}

	function hud.SetVisible(visible: boolean)
		gui.Enabled = visible
		if not visible then
			resultsBackdrop.Visible = false
			clearGasHold()
			clearNosHold()
			if GuiService.SelectedObject == raceAgainBtn or GuiService.SelectedObject == toGarageBtn or GuiService.SelectedObject == toMainMenuBtn then
				GuiService.SelectedObject = nil
			end
		else
			applyLayout(InputResponsive.GetState())
		end
	end

	function hud.SetMutedVisual(muted: boolean)
		muteBtn.Text = if muted then "MUTE" else "SFX"
		muteBtn.TextColor3 = if muted then Color3.fromRGB(255, 105, 115) else Color3.fromRGB(130, 240, 165)
	end

	function hud.IsResultsVisible(): boolean
		return gui.Enabled and resultsBackdrop.Visible
	end

	function hud.SetObjective(text: string?, color: Color3?)
		if text and text ~= "" then
			objectiveLbl.Text = text
			objectiveLbl.TextColor3 = color or Color3.fromRGB(255, 225, 90)
			objectiveLbl.Visible = true
		else
			objectiveLbl.Visible = false
		end
		applyLayout(InputResponsive.GetState())
	end

	function hud.ConfigureRace(distName: string, isAuto: boolean, hasNos: boolean, trackShortName: string?)
		isAutoCurrent = isAuto
		inBurnoutCurrent = false
		clearGasHold()
		clearNosHold()

		distLbl.Text = if trackShortName
			then string.format("%s • %s", string.upper(trackShortName), string.upper(distName))
			else string.upper(distName)
		nosBtn.Visible = hasNos
		resultsBackdrop.Visible = false
		burnoutFrame.Visible = false
		objectiveLbl.Visible = false
		treeFrame.Visible = true
		hud.SetTreeState(0, false, false)
		applyLayout(InputResponsive.GetState())
	end

	function hud.SetBurnoutVisible(visible: boolean)
		inBurnoutCurrent = visible
		burnoutFrame.Visible = visible
		if visible then
			treeFrame.Visible = false
		end
		refreshInputLabels(InputResponsive.GetState())
	end

	function hud.UpdateBurnout(tireTemp: number, timeLeft: number)
		local pct = math.clamp(tireTemp / 100, 0, 1)
		tempFill.Size = UDim2.new(pct, 0, 1, 0)
		local zoneText = "COLD"
		if tireTemp >= 85 then
			tempFill.BackgroundColor3 = Color3.fromRGB(65, 245, 130)
			zoneText = "OPTIMAL (+14% GRIP!)"
		elseif tireTemp >= 55 then
			tempFill.BackgroundColor3 = Color3.fromRGB(255, 195, 55)
			zoneText = "WARMING"
		else
			tempFill.BackgroundColor3 = Color3.fromRGB(85, 185, 255)
		end
		tempLbl.Text = string.format("TIRE TEMP: %d%% %s  |  %.1fs", math.floor(tireTemp + 0.5), zoneText, math.max(0, timeLeft))
	end

	function hud.SetTreeVisible(visible: boolean)
		treeFrame.Visible = visible
	end

	-- amberCount: 0..3, greenOn: boolean, redOn: boolean
	function hud.SetTreeState(amberCount: number, greenOn: boolean, redOn: boolean)
		for i = 1, 3 do
			local b = bulbs["Amber" .. i]
			b.Frame.BackgroundColor3 = if amberCount >= i then b.On else b.Off
		end
		bulbs.Green.Frame.BackgroundColor3 = if greenOn then bulbs.Green.On else bulbs.Green.Off
		bulbs.Red.Frame.BackgroundColor3 = if redOn then bulbs.Red.On else bulbs.Red.Off
	end

	function hud.ShowCallout(text: string, color: Color3?)
		calloutLbl.Text = text
		calloutLbl.TextColor3 = color or Color3.fromRGB(255, 235, 110)
	end

	function hud.UpdateTelemetry(data: {
		ElapsedTime: number,
		PlayerProgress: number,
		AIProgress: number,
		RPM: number,
		Redline: number,
		Gear: number,
		SpeedMPH: number,
		BoostPSI: number,
		MaxPSI: number,
		NosRemaining: number,
		NosDuration: number,
	})
		timerLbl.Text = string.format("%.3fs", data.ElapsedTime)
		local pProg = math.clamp(data.PlayerProgress, 0, 1)
		local aProg = math.clamp(data.AIProgress, 0, 1)
		playerMarker.Position = UDim2.new(pProg, -math.floor(pProg * 18), 0, 9)
		aiMarker.Position = UDim2.new(aProg, -math.floor(aProg * 16), 0, 1)

		gearLbl.Text = if data.Gear == 0 then "N" else tostring(data.Gear)
		mphLbl.Text = string.format("%d MPH", math.floor(data.SpeedMPH + 0.5))
		rpmLbl.Text = string.format("%d RPM", math.floor(data.RPM + 0.5))

		local rpmFrac = math.clamp(data.RPM / math.max(1, data.Redline), 0, 1)
		local litCount = math.floor(rpmFrac * SEG_COUNT + 0.5)
		for i = 1, SEG_COUNT do
			local seg = rpmSegments[i]
			if i <= litCount then
				if i >= 21 then
					seg.BackgroundColor3 = Color3.fromRGB(255, 55, 70)
				elseif i >= 17 then
					seg.BackgroundColor3 = Color3.fromRGB(255, 200, 45)
				else
					seg.BackgroundColor3 = Color3.fromRGB(60, 235, 125)
				end
			else
				seg.BackgroundColor3 = Color3.fromRGB(30, 34, 46)
			end
		end

		local inShiftZone = (rpmFrac >= 0.87 and rpmFrac <= 0.965)
		if inShiftZone then
			shiftLight.BackgroundColor3 = Color3.fromRGB(60, 245, 120)
			shiftLight.TextColor3 = Color3.fromRGB(14, 18, 24)
			shiftLight.Text = "SHIFT NOW!"
		elseif rpmFrac > 0.965 then
			shiftLight.BackgroundColor3 = Color3.fromRGB(255, 50, 65)
			shiftLight.TextColor3 = Color3.fromRGB(255, 255, 255)
			shiftLight.Text = "REDLINE!"
		else
			shiftLight.BackgroundColor3 = Color3.fromRGB(32, 36, 48)
			shiftLight.TextColor3 = Color3.fromRGB(90, 100, 122)
			shiftLight.Text = "SHIFT"
		end

		if data.MaxPSI > 0 then
			psiTitle.Text = string.format("BOOST: %.1f / %d PSI", data.BoostPSI, data.MaxPSI)
			psiFill.Size = UDim2.new(math.clamp(data.BoostPSI / data.MaxPSI, 0, 1), 0, 1, 0)
		else
			psiTitle.Text = "BOOST: N/A (NO TURBO)"
			psiFill.Size = UDim2.new(0, 0, 1, 0)
		end

		if data.NosDuration > 0 then
			local pct = math.clamp(data.NosRemaining / data.NosDuration, 0, 1)
			nosTitle.Text = string.format("NOS: %d%%", math.floor(pct * 100 + 0.5))
			nosFill.Size = UDim2.new(pct, 0, 1, 0)
		else
			nosTitle.Text = "NOS: NOT INSTALLED"
			nosFill.Size = UDim2.new(0, 0, 1, 0)
		end
	end

	function hud.ShowResults(res: {
		Won: boolean,
		IsDraw: boolean?,
		FalseStart: boolean,
		TrackName: string?,
		OpponentName: string,
		DistanceName: string,
		PlayerET: number,
		OpponentET: number,
		ReactionTime: number,
		SixtyFt: number,
		TrapMPH: number,
		PerfectShifts: number,
		Reward: number,
		ShiftBonus: number,
		JumpStartFine: number?,
		AntiCheatRejected: boolean?,
		NewRecord: boolean,
		TournamentBanner: string?,
		CrateLabel: string?,
		StoryBonusLines: { string }?,
		BonusLines: { string }?,
		PrimaryButtonText: string?,
	})
		clearGasHold()
		clearNosHold()
		resultsBackdrop.Visible = true
		if res.IsDraw then
			resultBanner.Text = "DRAW!"
			resultBanner.TextColor3 = Color3.fromRGB(255, 218, 78)
		elseif res.FalseStart then
			resultBanner.Text = "FALSE START!"
			resultBanner.TextColor3 = Color3.fromRGB(255, 70, 80)
		elseif res.Won then
			resultBanner.Text = "VICTORY!"
			resultBanner.TextColor3 = Color3.fromRGB(75, 245, 135)
		else
			resultBanner.Text = "DEFEAT"
			resultBanner.TextColor3 = Color3.fromRGB(255, 115, 75)
		end

		lastPrimaryButtonText = res.PrimaryButtonText or "RACE AGAIN"

		if res.TournamentBanner and res.TournamentBanner ~= "" then
			recordBadge.Visible = true
			recordBadge.Text = res.TournamentBanner
			recordBadge.Size = UDim2.new(0, 396, 0, 24)
			recordBadge.Position = UDim2.new(0.5, -198, 0, 66)
		elseif res.NewRecord == true then
			recordBadge.Visible = true
			recordBadge.Text = "NEW PERSONAL BEST!"
			recordBadge.Size = UDim2.new(0, 220, 0, 24)
			recordBadge.Position = UDim2.new(0.5, -110, 0, 66)
		else
			recordBadge.Visible = false
		end

		local pEtStr = if res.FalseStart
			then "RED LIGHT"
			elseif res.PlayerET >= 90 then "DNF"
			else string.format("%.3fs", res.PlayerET)
		local oEtStr = if res.OpponentET >= 90
			then "DNF / FOUL"
			else string.format("%.3fs", res.OpponentET)

		local lines = {
			string.format("TRACK:          %s", res.TrackName or "Alpine Frost Highway"),
			string.format("DISTANCE:       %s", res.DistanceName),
			string.format("OPPONENT:       %s", res.OpponentName),
			"--------------------------------------",
			string.format("YOUR ET:        %s  |  R/T: %.3fs", pEtStr, res.ReactionTime),
			string.format("OPPONENT ET:    %s  |  60FT: %.3fs", oEtStr, res.SixtyFt),
			string.format("TRAP SPEED:     %.1f MPH", res.TrapMPH),
			string.format("PERFECT SHIFTS: %d (+$%d)", res.PerfectShifts, res.ShiftBonus),
		}
		if res.CrateLabel and res.CrateLabel ~= "" then
			table.insert(lines, "CRATE BONUS:    " .. res.CrateLabel)
		end
		if res.StoryBonusLines then
			for _, sl in ipairs(res.StoryBonusLines) do
				table.insert(lines, sl)
			end
		end
		if res.BonusLines then
			for _, bl in ipairs(res.BonusLines) do
				table.insert(lines, bl)
			end
		end
		table.insert(lines, "--------------------------------------")
		if res.AntiCheatRejected then
			table.insert(lines, "TELEMETRY:      RUN REJECTED (INVALID)")
		end
		if (res.JumpStartFine or 0) > 0 then
			table.insert(lines, string.format("JUMP START FINE: -$%d", math.floor(res.JumpStartFine or 0)))
		end
		if res.Reward > 0 then
			table.insert(lines, string.format("CASH EARNED:    +$%d", res.Reward))
		elseif res.FalseStart then
			table.insert(lines, "CASH EARNED:    $0 (FALSE START)")
		elseif not res.Won and not res.IsDraw then
			table.insert(lines, "CASH EARNED:    $0 (LOSS)")
		else
			table.insert(lines, "CASH EARNED:    +$0")
		end
		slipText.Text = table.concat(lines, "\n")

		local st = InputResponsive.GetState()
		applyLayout(st)
		if st.InputMode == "Gamepad" then
			GuiService.SelectedObject = raceAgainBtn
		end
	end

	return hud
end

return RaceHUD
