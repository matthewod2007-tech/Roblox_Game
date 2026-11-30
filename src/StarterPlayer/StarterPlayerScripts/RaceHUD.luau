--!strict
-- RaceHUD.luau
-- Pixel Car Racer inspired racing HUD, Christmas tree lights, RPM shift bar, controls, and time slip.

local RaceHUD = {}

export type RaceHUDCallbacks = {
	OnGasChanged: (pressed: boolean) -> (),
	OnShiftUp: () -> (),
	OnShiftDown: () -> (),
	OnNosChanged: (pressed: boolean) -> (),
	OnStageFromBurnout: (() -> ())?,
	OnRaceAgain: () -> (),
	OnReturnGarage: () -> (),
}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 2
	s.Parent = parent
end

function RaceHUD.Create(playerGui: PlayerGui, callbacks: RaceHUDCallbacks)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PixelRaceHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.Parent = playerGui

	-----------------------------------------------------------------
	-- TOP PROGRESS BAR & RACE TIMER
	-----------------------------------------------------------------
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.new(0, 560, 0, 68)
	topBar.Position = UDim2.new(0.5, -280, 0, 18)
	topBar.BackgroundColor3 = Color3.fromRGB(16, 19, 28)
	topBar.BackgroundTransparency = 0.12
	topBar.Parent = gui
	corner(topBar, 10)
	stroke(topBar, Color3.fromRGB(58, 68, 92), 2)

	local timerLbl = Instance.new("TextLabel")
	timerLbl.Size = UDim2.new(0, 160, 0, 26)
	timerLbl.Position = UDim2.new(0.5, -80, 0, 4)
	timerLbl.BackgroundTransparency = 1
	timerLbl.Font = Enum.Font.Code
	timerLbl.Text = "0.000s"
	timerLbl.TextColor3 = Color3.fromRGB(255, 220, 75)
	timerLbl.TextSize = 22
	timerLbl.Parent = topBar

	local distLbl = Instance.new("TextLabel")
	distLbl.Size = UDim2.new(0, 210, 0, 22)
	distLbl.Position = UDim2.new(0, 14, 0, 6)
	distLbl.BackgroundTransparency = 1
	distLbl.Font = Enum.Font.GothamBold
	distLbl.TextXAlignment = Enum.TextXAlignment.Left
	distLbl.Text = "ALPINE HWY • 1/4 MILE"
	distLbl.TextColor3 = Color3.fromRGB(145, 195, 255)
	distLbl.TextSize = 13
	distLbl.Parent = topBar

	local transLbl = Instance.new("TextLabel")
	transLbl.Size = UDim2.new(0, 140, 0, 22)
	transLbl.Position = UDim2.new(1, -154, 0, 6)
	transLbl.BackgroundTransparency = 1
	transLbl.Font = Enum.Font.GothamBold
	transLbl.TextXAlignment = Enum.TextXAlignment.Right
	transLbl.Text = "MANUAL"
	transLbl.TextColor3 = Color3.fromRGB(185, 195, 215)
	transLbl.TextSize = 13
	transLbl.Parent = topBar

	local trackBg = Instance.new("Frame")
	trackBg.Size = UDim2.new(1, -28, 0, 18)
	trackBg.Position = UDim2.new(0, 14, 0, 38)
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

	-- Exit to Garage button (Top Right)
	local exitBtn = Instance.new("TextButton")
	exitBtn.Size = UDim2.new(0, 130, 0, 38)
	exitBtn.Position = UDim2.new(1, -148, 0, 22)
	exitBtn.BackgroundColor3 = Color3.fromRGB(40, 44, 58)
	exitBtn.Font = Enum.Font.GothamBold
	exitBtn.Text = "BACK TO GARAGE"
	exitBtn.TextColor3 = Color3.fromRGB(230, 235, 245)
	exitBtn.TextSize = 12
	exitBtn.Parent = gui
	corner(exitBtn, 8)
	stroke(exitBtn, Color3.fromRGB(90, 100, 125), 1.5)
	exitBtn.MouseButton1Click:Connect(function()
		callbacks.OnReturnGarage()
	end)

	-----------------------------------------------------------------
	-- STORY / SPECIALTY CHALLENGE OBJECTIVE BANNER
	-----------------------------------------------------------------
	local objectiveLbl = Instance.new("TextLabel")
	objectiveLbl.Name = "ObjectivePill"
	objectiveLbl.Size = UDim2.new(0, 460, 0, 26)
	objectiveLbl.Position = UDim2.new(0.5, -230, 0, 92)
	objectiveLbl.BackgroundColor3 = Color3.fromRGB(22, 30, 48)
	objectiveLbl.BackgroundTransparency = 0.08
	objectiveLbl.Font = Enum.Font.GothamBlack
	objectiveLbl.Text = ""
	objectiveLbl.TextColor3 = Color3.fromRGB(255, 225, 90)
	objectiveLbl.TextSize = 13
	objectiveLbl.Visible = false
	objectiveLbl.Parent = gui
	corner(objectiveLbl, 7)
	stroke(objectiveLbl, Color3.fromRGB(255, 195, 65), 1.5)

	-----------------------------------------------------------------
	-- PRE-STAGE BURNOUT BOX GAUGE (SHOWN BEFORE STAGING)
	-----------------------------------------------------------------
	local burnoutFrame = Instance.new("Frame")
	burnoutFrame.Name = "BurnoutBox"
	burnoutFrame.Size = UDim2.new(0, 390, 0, 128)
	burnoutFrame.Position = UDim2.new(0.5, -195, 0, 124)
	burnoutFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	burnoutFrame.BackgroundTransparency = 0.08
	burnoutFrame.Visible = false
	burnoutFrame.Parent = gui
	corner(burnoutFrame, 12)
	stroke(burnoutFrame, Color3.fromRGB(255, 165, 45), 2)

	local burnoutTitle = Instance.new("TextLabel")
	burnoutTitle.Size = UDim2.new(1, -24, 0, 22)
	burnoutTitle.Position = UDim2.new(0, 12, 0, 8)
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
	tempLbl.Size = UDim2.new(1, -24, 0, 20)
	tempLbl.Position = UDim2.new(0, 12, 0, 62)
	tempLbl.BackgroundTransparency = 1
	tempLbl.Font = Enum.Font.Code
	tempLbl.Text = "TIRE TEMP: 22% (COLD)  |  AUTO-STAGE: 5.0s"
	tempLbl.TextColor3 = Color3.fromRGB(210, 225, 248)
	tempLbl.TextSize = 13
	tempLbl.Parent = burnoutFrame

	local stageNowBtn = Instance.new("TextButton")
	stageNowBtn.Size = UDim2.new(0, 210, 0, 32)
	stageNowBtn.Position = UDim2.new(0.5, -105, 1, -40)
	stageNowBtn.BackgroundColor3 = Color3.fromRGB(45, 175, 95)
	stageNowBtn.Font = Enum.Font.GothamBlack
	stageNowBtn.Text = "ROLL TO STAGE [E]"
	stageNowBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	stageNowBtn.TextSize = 14
	stageNowBtn.Parent = burnoutFrame
	corner(stageNowBtn, 8)
	stageNowBtn.MouseButton1Click:Connect(function()
		if callbacks.OnStageFromBurnout then
			callbacks.OnStageFromBurnout()
		end
	end)

	-----------------------------------------------------------------
	-- CHRISTMAS TREE STAGING LIGHTS (CENTER-TOP)
	-----------------------------------------------------------------
	local treeFrame = Instance.new("Frame")
	treeFrame.Name = "ChristmasTree"
	treeFrame.Size = UDim2.new(0, 92, 0, 220)
	treeFrame.Position = UDim2.new(0.5, -46, 0, 124)
	treeFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	treeFrame.Parent = gui
	corner(treeFrame, 12)
	stroke(treeFrame, Color3.fromRGB(75, 82, 98), 2)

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
	calloutLbl.Size = UDim2.new(0, 620, 0, 44)
	calloutLbl.Position = UDim2.new(0.5, -310, 0.44, 0)
	calloutLbl.BackgroundTransparency = 1
	calloutLbl.Font = Enum.Font.GothamBlack
	calloutLbl.Text = ""
	calloutLbl.TextColor3 = Color3.fromRGB(255, 245, 130)
	calloutLbl.TextStrokeTransparency = 0.2
	calloutLbl.TextSize = 26
	calloutLbl.Parent = gui

	-----------------------------------------------------------------
	-- BOTTOM DASHBOARD CLUSTER (TACHOMETER, GEAR, MPH, PSI, NOS)
	-----------------------------------------------------------------
	local dash = Instance.new("Frame")
	dash.Name = "Dashboard"
	dash.Size = UDim2.new(0, 450, 0, 146)
	dash.Position = UDim2.new(0.5, -225, 1, -162)
	dash.BackgroundColor3 = Color3.fromRGB(14, 17, 25)
	dash.BackgroundTransparency = 0.08
	dash.Parent = gui
	corner(dash, 14)
	stroke(dash, Color3.fromRGB(65, 76, 102), 2)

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
	-- ON-SCREEN TOUCH / MOUSE PEDALS & SHIFTERS
	-----------------------------------------------------------------
	local function makeActionBtn(name: string, text: string, size: UDim2, pos: UDim2, bg: Color3): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = size
		btn.Position = pos
		btn.BackgroundColor3 = bg
		btn.Font = Enum.Font.GothamBlack
		btn.Text = text
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.TextSize = 16
		btn.AutoButtonColor = true
		btn.Parent = gui
		corner(btn, 12)
		stroke(btn, Color3.fromRGB(255, 255, 255), 1.5)
		return btn
	end

	local shiftDownBtn = makeActionBtn("ShiftDown", "SHIFT -\n[Q]", UDim2.new(0, 108, 0, 64), UDim2.new(0, 24, 1, -86), Color3.fromRGB(54, 62, 82))
	shiftDownBtn.MouseButton1Click:Connect(function()
		callbacks.OnShiftDown()
	end)

	local nosBtn = makeActionBtn("NosBtn", "NOS\n[F / SPACE]", UDim2.new(0, 108, 0, 64), UDim2.new(0, 24, 1, -162), Color3.fromRGB(45, 95, 235))
	nosBtn.MouseButton1Down:Connect(function()
		callbacks.OnNosChanged(true)
	end)
	nosBtn.MouseButton1Up:Connect(function()
		callbacks.OnNosChanged(false)
	end)
	nosBtn.MouseLeave:Connect(function()
		callbacks.OnNosChanged(false)
	end)

	local gasBtn = makeActionBtn("GasPedal", "GAS\n[HOLD W]", UDim2.new(0, 118, 0, 140), UDim2.new(1, -142, 1, -162), Color3.fromRGB(35, 165, 85))
	gasBtn.MouseButton1Down:Connect(function()
		callbacks.OnGasChanged(true)
	end)
	gasBtn.MouseButton1Up:Connect(function()
		callbacks.OnGasChanged(false)
	end)
	gasBtn.MouseLeave:Connect(function()
		callbacks.OnGasChanged(false)
	end)

	local shiftUpBtn = makeActionBtn("ShiftUp", "SHIFT +\n[E]", UDim2.new(0, 108, 0, 82), UDim2.new(1, -264, 1, -104), Color3.fromRGB(225, 145, 30))
	shiftUpBtn.MouseButton1Click:Connect(function()
		callbacks.OnShiftUp()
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
	slip.Size = UDim2.new(0, 456, 0, 448)
	slip.Position = UDim2.new(0.5, -228, 0.5, -224)
	slip.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
	slip.ZIndex = 21
	slip.Parent = resultsBackdrop
	corner(slip, 14)
	stroke(slip, Color3.fromRGB(85, 100, 135), 2.5)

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

	local raceAgainBtn = Instance.new("TextButton")
	raceAgainBtn.Size = UDim2.new(0, 188, 0, 50)
	raceAgainBtn.Position = UDim2.new(0, 24, 1, -72)
	raceAgainBtn.BackgroundColor3 = Color3.fromRGB(45, 180, 95)
	raceAgainBtn.Font = Enum.Font.GothamBlack
	raceAgainBtn.Text = "RACE AGAIN"
	raceAgainBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	raceAgainBtn.TextSize = 18
	raceAgainBtn.ZIndex = 22
	raceAgainBtn.Parent = slip
	corner(raceAgainBtn, 10)
	raceAgainBtn.MouseButton1Click:Connect(function()
		resultsBackdrop.Visible = false
		callbacks.OnRaceAgain()
	end)

	local toGarageBtn = Instance.new("TextButton")
	toGarageBtn.Size = UDim2.new(0, 188, 0, 50)
	toGarageBtn.Position = UDim2.new(1, -212, 1, -72)
	toGarageBtn.BackgroundColor3 = Color3.fromRGB(58, 68, 92)
	toGarageBtn.Font = Enum.Font.GothamBlack
	toGarageBtn.Text = "GARAGE"
	toGarageBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	toGarageBtn.TextSize = 18
	toGarageBtn.ZIndex = 22
	toGarageBtn.Parent = slip
	corner(toGarageBtn, 10)
	toGarageBtn.MouseButton1Click:Connect(function()
		resultsBackdrop.Visible = false
		callbacks.OnReturnGarage()
	end)

	-----------------------------------------------------------------
	-- PUBLIC CONTROLLER METHODS
	-----------------------------------------------------------------
	local hud = {}

	function hud.SetVisible(visible: boolean)
		gui.Enabled = visible
		if not visible then
			resultsBackdrop.Visible = false
		end
	end

	function hud.SetObjective(text: string?, color: Color3?)
		if text and text ~= "" then
			objectiveLbl.Text = text
			objectiveLbl.TextColor3 = color or Color3.fromRGB(255, 225, 90)
			objectiveLbl.Visible = true
		else
			objectiveLbl.Visible = false
		end
	end

	function hud.ConfigureRace(distName: string, isAuto: boolean, hasNos: boolean, trackShortName: string?)
		distLbl.Text = if trackShortName
			then string.format("%s • %s", string.upper(trackShortName), string.upper(distName))
			else string.upper(distName)
		transLbl.Text = if isAuto then "AUTO TRANS" else "MANUAL [E/Q]"
		nosBtn.Visible = hasNos
		resultsBackdrop.Visible = false
		burnoutFrame.Visible = false
		objectiveLbl.Visible = false
		treeFrame.Visible = true
		hud.SetTreeState(0, false, false)
	end

	function hud.SetBurnoutVisible(visible: boolean)
		burnoutFrame.Visible = visible
		if visible then
			treeFrame.Visible = false
		end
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
		NewRecord: boolean,
		TournamentBanner: string?,
		CrateLabel: string?,
		StoryBonusLines: { string }?,
		PrimaryButtonText: string?,
	})
		resultsBackdrop.Visible = true
		if res.FalseStart then
			resultBanner.Text = "FALSE START!"
			resultBanner.TextColor3 = Color3.fromRGB(255, 70, 80)
		elseif res.Won then
			resultBanner.Text = "VICTORY!"
			resultBanner.TextColor3 = Color3.fromRGB(75, 245, 135)
		else
			resultBanner.Text = "DEFEAT"
			resultBanner.TextColor3 = Color3.fromRGB(255, 115, 75)
		end

		raceAgainBtn.Text = res.PrimaryButtonText or "RACE AGAIN"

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

		local lines = {
			string.format("TRACK:          %s", res.TrackName or "Alpine Frost Highway"),
			string.format("DISTANCE:       %s", res.DistanceName),
			string.format("OPPONENT:       %s", res.OpponentName),
			"--------------------------------------",
			string.format("YOUR ET:        %.3fs  |  R/T: %.3fs", res.PlayerET, res.ReactionTime),
			string.format("OPPONENT ET:    %.3fs  |  60FT: %.3fs", res.OpponentET, res.SixtyFt),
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
		table.insert(lines, "--------------------------------------")
		table.insert(lines, string.format("CASH EARNED:    +$%d", res.Reward))
		slipText.Text = table.concat(lines, "\n")
	end

	return hud
end

return RaceHUD
