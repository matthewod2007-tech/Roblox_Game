--!strict
-- DialogueUI.luau
-- Skippable pixel-styled pre-race & post-race character dialogue banners
-- featuring Wrench, Mina, and all 5 Story Mode chapter bosses.
-- Responsive across Desktop, Phone Landscape, Phone Portrait, and Gamepad.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local InputResponsive = require(script.Parent:WaitForChild("InputResponsive"))

local DialogueUI = {}

export type DialogueLine = {
	Speaker: string,
	Text: string,
}

local function corner(_parent: Instance, _radius: number)
	-- Pure 2D Pixel Art UI: crisp 0px retro corners!
end

local function stroke(parent: Instance, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 2
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.Parent = parent
	return s
end

-- Crisp 12x12 pixel-art character portrait builder for Story Mode speakers!
local SPEAKER_PALETTES: { [string]: { Skin: Color3, Hair: Color3, Jacket: Color3, Visor: Color3, Helmet: boolean } } = {
	Wrench = { Skin = Color3.fromRGB(224, 174, 134), Hair = Color3.fromRGB(115, 72, 42), Jacket = Color3.fromRGB(56, 86, 138), Visor = Color3.fromRGB(248, 178, 45), Helmet = false },
	Mina = { Skin = Color3.fromRGB(238, 194, 162), Hair = Color3.fromRGB(36, 44, 68), Jacket = Color3.fromRGB(38, 148, 198), Visor = Color3.fromRGB(85, 225, 255), Helmet = false },
	Sven = { Skin = Color3.fromRGB(236, 198, 174), Hair = Color3.fromRGB(224, 212, 168), Jacket = Color3.fromRGB(64, 118, 172), Visor = Color3.fromRGB(130, 220, 255), Helmet = false },
	Kenji = { Skin = Color3.fromRGB(224, 182, 148), Hair = Color3.fromRGB(36, 32, 48), Jacket = Color3.fromRGB(108, 52, 178), Visor = Color3.fromRGB(215, 130, 255), Helmet = true },
	Sara = { Skin = Color3.fromRGB(238, 192, 168), Hair = Color3.fromRGB(248, 65, 175), Jacket = Color3.fromRGB(40, 32, 58), Visor = Color3.fromRGB(65, 232, 255), Helmet = false },
	BigVic = { Skin = Color3.fromRGB(212, 158, 122), Hair = Color3.fromRGB(62, 42, 34), Jacket = Color3.fromRGB(178, 72, 34), Visor = Color3.fromRGB(30, 32, 40), Helmet = false },
	Rex = { Skin = Color3.fromRGB(226, 182, 146), Hair = Color3.fromRGB(255, 212, 56), Jacket = Color3.fromRGB(24, 26, 34), Visor = Color3.fromRGB(255, 215, 65), Helmet = true },
}

local function renderPixelPortrait(container: Frame, speakerKey: string, accent: Color3)
	for _, ch in ipairs(container:GetChildren()) do
		if not ch:IsA("UIStroke") then
			ch:Destroy()
		end
	end
	local pal = SPEAKER_PALETTES[speakerKey] or SPEAKER_PALETTES.Wrench
	local function px(gx: number, gy: number, gw: number, gh: number, col: Color3, z: number)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = col
		f.Position = UDim2.fromScale(gx / 12, gy / 12)
		f.Size = UDim2.fromScale(gw / 12, gh / 12)
		f.ZIndex = z
		f.Parent = container
	end

	-- Background diagonal pixel accent stripe
	px(0, 0, 12, 12, Color3.fromRGB(18, 22, 34), 4)
	px(0, 9, 12, 3, accent, 4)

	-- Shoulders / Racing Jacket
	px(1, 9, 10, 3, Color3.fromRGB(12, 14, 20), 5)
	px(2, 9, 8, 3, pal.Jacket, 6)
	px(5, 9, 2, 3, accent, 7) -- Racing zipper stripe

	-- Neck
	px(5, 8, 2, 1, pal.Skin, 6)

	-- Head outline + face or full racing helmet!
	px(2, 1, 8, 7, Color3.fromRGB(12, 14, 20), 5)
	if pal.Helmet then
		px(3, 1, 6, 6, pal.Jacket, 6)
		px(4, 1, 4, 1, accent, 7) -- Helmet crest stripe
		px(3, 3, 6, 2, pal.Visor, 7) -- Reflective helmet visor
		px(4, 3, 2, 1, Color3.fromRGB(245, 250, 255), 8) -- Visor glint
		px(4, 6, 4, 1, Color3.fromRGB(42, 46, 58), 7) -- Chin vent
	else
		-- Face
		px(3, 3, 6, 5, pal.Skin, 6)
		-- Hair / Cap
		px(3, 1, 6, 2, pal.Hair, 7)
		px(2, 2, 2, 2, pal.Hair, 7)
		px(8, 2, 2, 2, pal.Hair, 7)
		-- Eyes / Goggles / Shades
		if speakerKey == "Wrench" then
			-- Amber mechanic goggles perched on forehead!
			px(3, 2, 2, 1, pal.Visor, 8)
			px(7, 2, 2, 1, pal.Visor, 8)
			px(4, 4, 1, 1, Color3.fromRGB(18, 20, 28), 8)
			px(7, 4, 1, 1, Color3.fromRGB(18, 20, 28), 8)
		elseif speakerKey == "Sven" or speakerKey == "BigVic" then
			-- Cool pixel sunglasses!
			px(3, 4, 6, 1.4, pal.Visor, 8)
			px(4, 4, 1, 0.7, Color3.fromRGB(245, 250, 255), 9)
		else
			px(4, 4, 1, 1, Color3.fromRGB(18, 20, 28), 8)
			px(7, 4, 1, 1, Color3.fromRGB(18, 20, 28), 8)
			if speakerKey == "Mina" then
				-- Cyan headset mic!
				px(2, 4, 1, 2, pal.Visor, 8)
				px(3, 6, 2, 0.7, pal.Visor, 8)
			end
		end
		-- Mouth / Beard
		if speakerKey == "BigVic" then
			px(3, 6, 6, 2, pal.Hair, 7)
		else
			px(5, 6.4, 2, 0.7, Color3.fromRGB(145, 86, 76), 8)
		end
	end
end

function DialogueUI.Create(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PixelDialogueUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 40
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = playerGui

	-- Clickable translucent dimmer (covers 100% of screen edge-to-edge)
	local clickCatcher = Instance.new("TextButton")
	clickCatcher.Name = "Backdrop"
	clickCatcher.Size = UDim2.fromScale(1, 1)
	clickCatcher.BackgroundColor3 = Color3.fromRGB(6, 8, 14)
	clickCatcher.BackgroundTransparency = 0.55
	clickCatcher.Text = ""
	clickCatcher.AutoButtonColor = false
	clickCatcher.Selectable = false
	clickCatcher.ZIndex = 1
	clickCatcher.Parent = gui

	local safeRoot = InputResponsive.CreateSafeRoot(gui)
	safeRoot.ZIndex = 2

	-- Bottom-center pixel dialogue box
	local box = Instance.new("Frame")
	box.Name = "DialogueBox"
	box.AnchorPoint = Vector2.new(0.5, 1)
	box.Size = UDim2.new(0, 700, 0, 154)
	box.Position = UDim2.new(0.5, 0, 1, -14)
	box.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	box.ZIndex = 2
	box.Parent = safeRoot
	corner(box, 12)
	local boxStroke = stroke(box, Color3.fromRGB(248, 175, 45), 2.5)

	-- Speaker Portrait Card
	local portrait = Instance.new("Frame")
	portrait.Size = UDim2.new(0, 108, 0, 126)
	portrait.Position = UDim2.new(0, 14, 0.5, -63)
	portrait.BackgroundColor3 = Color3.fromRGB(26, 32, 48)
	portrait.ZIndex = 3
	portrait.Parent = box
	corner(portrait, 10)
	local portStroke = stroke(portrait, Color3.fromRGB(248, 175, 45), 2)

	local avatarCircle = Instance.new("Frame")
	avatarCircle.Name = "PixelPortrait"
	avatarCircle.Size = UDim2.new(0, 66, 0, 66)
	avatarCircle.Position = UDim2.new(0.5, -33, 0, 12)
	avatarCircle.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	avatarCircle.BorderSizePixel = 0
	avatarCircle.ZIndex = 4
	avatarCircle.Parent = portrait
	stroke(avatarCircle, Color3.fromRGB(248, 175, 45), 2)

	local roleLbl = Instance.new("TextLabel")
	roleLbl.Size = UDim2.new(1, -8, 0, 34)
	roleLbl.Position = UDim2.new(0, 4, 1, -38)
	roleLbl.BackgroundTransparency = 1
	roleLbl.Font = Enum.Font.Code
	roleLbl.TextWrapped = true
	roleLbl.Text = "CHIEF MECHANIC"
	roleLbl.TextColor3 = Color3.fromRGB(185, 200, 225)
	roleLbl.TextSize = 10
	roleLbl.ZIndex = 4
	roleLbl.Parent = portrait

	-- Speaker Header & Event Subtitle
	local speakerLbl = Instance.new("TextLabel")
	speakerLbl.Size = UDim2.new(0.55, 0, 0, 26)
	speakerLbl.Position = UDim2.new(0, 136, 0, 12)
	speakerLbl.BackgroundTransparency = 1
	speakerLbl.Font = Enum.Font.GothamBlack
	speakerLbl.TextXAlignment = Enum.TextXAlignment.Left
	speakerLbl.TextTruncate = Enum.TextTruncate.AtEnd
	speakerLbl.Text = "WRENCH"
	speakerLbl.TextColor3 = Color3.fromRGB(248, 175, 45)
	speakerLbl.TextSize = 18
	speakerLbl.ZIndex = 3
	speakerLbl.Parent = box

	local subLbl = Instance.new("TextLabel")
	subLbl.Size = UDim2.new(0.32, 0, 0, 22)
	subLbl.Position = UDim2.new(1, -14, 0, 14)
	subLbl.AnchorPoint = Vector2.new(1, 0)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.Code
	subLbl.TextXAlignment = Enum.TextXAlignment.Right
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.Text = "STORY EVENT"
	subLbl.TextColor3 = Color3.fromRGB(135, 165, 205)
	subLbl.TextSize = 11
	subLbl.ZIndex = 3
	subLbl.Parent = box

	-- Dialogue Body
	local bodyLbl = Instance.new("TextLabel")
	bodyLbl.Size = UDim2.new(1, -156, 0, 68)
	bodyLbl.Position = UDim2.new(0, 136, 0, 40)
	bodyLbl.BackgroundTransparency = 1
	bodyLbl.Font = Enum.Font.Gotham
	bodyLbl.TextXAlignment = Enum.TextXAlignment.Left
	bodyLbl.TextYAlignment = Enum.TextYAlignment.Top
	bodyLbl.TextWrapped = true
	bodyLbl.Text = ""
	bodyLbl.TextColor3 = Color3.fromRGB(238, 242, 252)
	bodyLbl.TextSize = 16
	bodyLbl.ZIndex = 3
	bodyLbl.Parent = box

	-- Progress counter + Next / Skip buttons
	local countLbl = Instance.new("TextLabel")
	countLbl.Size = UDim2.new(0, 220, 0, 24)
	countLbl.Position = UDim2.new(0, 136, 1, -34)
	countLbl.BackgroundTransparency = 1
	countLbl.Font = Enum.Font.Code
	countLbl.TextXAlignment = Enum.TextXAlignment.Left
	countLbl.TextTruncate = Enum.TextTruncate.AtEnd
	countLbl.Text = "1 / 2  •  [SPACE / CLICK]"
	countLbl.TextColor3 = Color3.fromRGB(130, 150, 185)
	countLbl.TextSize = 11
	countLbl.ZIndex = 3
	countLbl.Parent = box

	local skipBtn = Instance.new("TextButton")
	skipBtn.Name = "SkipBtn"
	skipBtn.Size = UDim2.new(0, 96, 0, 32)
	skipBtn.Position = UDim2.new(1, -234, 1, -40)
	skipBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 72)
	skipBtn.Font = Enum.Font.GothamBold
	skipBtn.Text = "SKIP >>"
	skipBtn.TextColor3 = Color3.fromRGB(215, 224, 242)
	skipBtn.TextSize = 12
	skipBtn.Selectable = true
	skipBtn.ZIndex = 4
	skipBtn.Parent = box
	corner(skipBtn, 7)

	local nextBtn = Instance.new("TextButton")
	nextBtn.Name = "NextBtn"
	nextBtn.Size = UDim2.new(0, 118, 0, 32)
	nextBtn.Position = UDim2.new(1, -130, 1, -40)
	nextBtn.BackgroundColor3 = Color3.fromRGB(45, 180, 95)
	nextBtn.Font = Enum.Font.GothamBlack
	nextBtn.Text = "CONTINUE"
	nextBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	nextBtn.TextSize = 12
	nextBtn.Selectable = true
	nextBtn.ZIndex = 4
	nextBtn.Parent = box
	corner(nextBtn, 7)

	-----------------------------------------------------------------
	-- STATE & FLOW
	-----------------------------------------------------------------
	local activeLines: { DialogueLine } = {}
	local currentIdx = 0
	local finishCallback: (() -> ())? = nil
	local isOpen = false
	local lastActionClock = 0

	local function updatePromptText(st: InputResponsive.LayoutState)
		if currentIdx <= 0 or #activeLines == 0 then
			return
		end
		if st.InputMode == "Gamepad" then
			local gNext = InputResponsive.GetGlyph("CONFIRM", st)
			local gSkip = InputResponsive.GetGlyph("SKIP", st)
			countLbl.Text = string.format("%d / %d  •  [%s] NEXT  [%s] SKIP", currentIdx, #activeLines, gNext, gSkip)
			skipBtn.Text = string.format("SKIP [%s]", gSkip)
			nextBtn.Text = if currentIdx >= #activeLines
				then string.format("LET'S GO! [%s]", gNext)
				else string.format("NEXT [%s]", gNext)
		elseif st.InputMode == "Touch" then
			countLbl.Text = string.format("%d / %d  •  TAP TO CONTINUE", currentIdx, #activeLines)
			skipBtn.Text = "SKIP >>"
			nextBtn.Text = if currentIdx >= #activeLines then "LET'S GO!" else "NEXT >"
		else
			countLbl.Text = string.format("%d / %d  •  [SPACE / CLICK]", currentIdx, #activeLines)
			skipBtn.Text = "SKIP >>"
			nextBtn.Text = if currentIdx >= #activeLines then "LET'S GO!" else "NEXT >"
		end
	end

	local function applyLayout(st: InputResponsive.LayoutState)
		local sw = st.SafeSize.X
		local sh = st.SafeSize.Y

		if st.IsPortrait or sw < 520 then
			-- Portrait / Narrow Phone: compact portrait top-left, roomy text & big bottom buttons
			local boxW = math.min(sw - 8, 480)
			local boxH = math.clamp(math.floor(sh * 0.28), 168, 210)
			box.Size = UDim2.fromOffset(boxW, boxH)
			box.Position = UDim2.new(0.5, 0, 1, -10)

			portrait.Size = UDim2.fromOffset(72, 92)
			portrait.Position = UDim2.fromOffset(10, 12)
			avatarCircle.Size = UDim2.fromOffset(48, 48)
			avatarCircle.Position = UDim2.new(0.5, -24, 0, 8)
			roleLbl.Size = UDim2.new(1, -6, 0, 28)
			roleLbl.Position = UDim2.new(0, 3, 1, -30)
			roleLbl.TextSize = 9

			speakerLbl.Position = UDim2.fromOffset(92, 10)
			speakerLbl.Size = UDim2.new(1, -104, 0, 22)
			speakerLbl.TextSize = 15

			subLbl.Visible = false

			bodyLbl.Position = UDim2.fromOffset(92, 34)
			bodyLbl.Size = UDim2.new(1, -104, 1, -92)
			bodyLbl.TextSize = 13

			countLbl.Position = UDim2.new(0, 12, 1, -56)
			countLbl.Size = UDim2.new(1, -24, 0, 16)
			countLbl.TextSize = 10

			skipBtn.Size = UDim2.new(0.45, -8, 0, 36)
			skipBtn.Position = UDim2.new(0, 10, 1, -40)
			skipBtn.TextSize = 12

			nextBtn.Size = UDim2.new(0.55, -14, 0, 36)
			nextBtn.Position = UDim2.new(0.45, 6, 1, -40)
			nextBtn.TextSize = 13
		elseif st.IsCompact then
			-- Landscape Phone / Small Tablet
			local boxW = math.min(sw - 16, 660)
			local boxH = math.min(134, math.max(114, math.floor(sh * 0.38)))
			box.Size = UDim2.fromOffset(boxW, boxH)
			box.Position = UDim2.new(0.5, 0, 1, -8)

			portrait.Size = UDim2.fromOffset(84, boxH - 20)
			portrait.Position = UDim2.new(0, 10, 0.5, -math.floor((boxH - 20) / 2))
			avatarCircle.Size = UDim2.fromOffset(52, 52)
			avatarCircle.Position = UDim2.new(0.5, -26, 0, 8)
			roleLbl.Size = UDim2.new(1, -6, 0, 28)
			roleLbl.Position = UDim2.new(0, 3, 1, -30)
			roleLbl.TextSize = 9

			speakerLbl.Position = UDim2.fromOffset(106, 8)
			speakerLbl.Size = UDim2.new(0.52, 0, 0, 22)
			speakerLbl.TextSize = 15

			subLbl.Visible = true
			subLbl.Position = UDim2.new(1, -12, 0, 10)
			subLbl.Size = UDim2.new(0.32, 0, 0, 18)
			subLbl.TextSize = 10

			bodyLbl.Position = UDim2.fromOffset(106, 32)
			bodyLbl.Size = UDim2.new(1, -118, 1, -72)
			bodyLbl.TextSize = 14

			countLbl.Position = UDim2.new(0, 106, 1, -30)
			countLbl.Size = UDim2.new(1, -330, 0, 20)
			countLbl.TextSize = 10

			skipBtn.Size = UDim2.fromOffset(92, 32)
			skipBtn.Position = UDim2.new(1, -218, 1, -38)
			skipBtn.TextSize = 11

			nextBtn.Size = UDim2.fromOffset(112, 32)
			nextBtn.Position = UDim2.new(1, -120, 1, -38)
			nextBtn.TextSize = 12
		else
			-- Desktop / Large Tablet
			box.Size = UDim2.fromOffset(700, 154)
			box.Position = UDim2.new(0.5, 0, 1, -18)

			portrait.Size = UDim2.fromOffset(108, 126)
			portrait.Position = UDim2.new(0, 14, 0.5, -63)
			avatarCircle.Size = UDim2.fromOffset(66, 66)
			avatarCircle.Position = UDim2.new(0.5, -33, 0, 12)
			roleLbl.Size = UDim2.new(1, -8, 0, 34)
			roleLbl.Position = UDim2.new(0, 4, 1, -38)
			roleLbl.TextSize = 10

			speakerLbl.Position = UDim2.fromOffset(136, 12)
			speakerLbl.Size = UDim2.new(0, 340, 0, 26)
			speakerLbl.TextSize = 18

			subLbl.Visible = true
			subLbl.Position = UDim2.new(1, -14, 0, 14)
			subLbl.Size = UDim2.new(0, 210, 0, 22)
			subLbl.TextSize = 11

			bodyLbl.Position = UDim2.fromOffset(136, 40)
			bodyLbl.Size = UDim2.new(1, -156, 0, 68)
			bodyLbl.TextSize = 16

			countLbl.Position = UDim2.new(0, 136, 1, -34)
			countLbl.Size = UDim2.new(0, 260, 0, 24)
			countLbl.TextSize = 11

			skipBtn.Size = UDim2.fromOffset(100, 32)
			skipBtn.Position = UDim2.new(1, -242, 1, -40)
			skipBtn.TextSize = 12

			nextBtn.Size = UDim2.fromOffset(124, 32)
			nextBtn.Position = UDim2.new(1, -134, 1, -40)
			nextBtn.TextSize = 12
		end

		updatePromptText(st)
	end

	applyLayout(InputResponsive.GetState())
	InputResponsive.OnChanged(applyLayout)

	local function closeAndFinish()
		if not isOpen then
			return
		end
		local now = os.clock()
		if now - lastActionClock < 0.08 then
			return
		end
		lastActionClock = now
		isOpen = false
		gui.Enabled = false
		if GuiService.SelectedObject == nextBtn or GuiService.SelectedObject == skipBtn then
			GuiService.SelectedObject = nil
		end
		local cb = finishCallback
		finishCallback = nil
		activeLines = {}
		currentIdx = 0
		if cb then
			cb()
		end
	end

	local function renderCurrentLine()
		local line = activeLines[currentIdx]
		if not line then
			closeAndFinish()
			return
		end
		local sp = GameConfig.GetStorySpeaker(line.Speaker)
		local accent = Color3.fromRGB(sp.Color[1], sp.Color[2], sp.Color[3])

		boxStroke.Color = accent
		portStroke.Color = accent
		local pStroke = avatarCircle:FindFirstChildOfClass("UIStroke")
		if pStroke then
			pStroke.Color = accent
		end
		renderPixelPortrait(avatarCircle, line.Speaker, accent)
		roleLbl.Text = sp.Role or "RACER"
		speakerLbl.Text = sp.Name or line.Speaker
		speakerLbl.TextColor3 = accent
		bodyLbl.Text = line.Text

		updatePromptText(InputResponsive.GetState())
	end

	local function advance()
		if not isOpen then
			return
		end
		local now = os.clock()
		if now - lastActionClock < 0.12 then
			return
		end
		lastActionClock = now
		currentIdx += 1
		if currentIdx > #activeLines then
			isOpen = false
			gui.Enabled = false
			if GuiService.SelectedObject == nextBtn or GuiService.SelectedObject == skipBtn then
				GuiService.SelectedObject = nil
			end
			local cb = finishCallback
			finishCallback = nil
			activeLines = {}
			currentIdx = 0
			if cb then
				cb()
			end
		else
			renderCurrentLine()
		end
	end

	nextBtn.Activated:Connect(advance)
	clickCatcher.Activated:Connect(advance)
	skipBtn.Activated:Connect(closeAndFinish)

	UserInputService.InputBegan:Connect(function(input, _gp)
		if not isOpen then
			return
		end
		local kc = input.KeyCode
		if kc == Enum.KeyCode.Space or kc == Enum.KeyCode.Return or kc == Enum.KeyCode.E or kc == Enum.KeyCode.ButtonA then
			advance()
		elseif kc == Enum.KeyCode.Escape or kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.ButtonX then
			closeAndFinish()
		end
	end)

	local api = {}

	function api.Show(lines: { DialogueLine }?, subtitle: string?, onComplete: () -> ())
		if not lines or #lines == 0 then
			onComplete()
			return
		end
		activeLines = lines
		currentIdx = 1
		finishCallback = onComplete
		subLbl.Text = string.upper(subtitle or "STREET TO APEX")
		isOpen = true
		lastActionClock = os.clock()
		gui.Enabled = true
		applyLayout(InputResponsive.GetState())
		renderCurrentLine()
		if InputResponsive.GetState().InputMode == "Gamepad" then
			GuiService.SelectedObject = nextBtn
		end
	end

	function api.Hide()
		isOpen = false
		gui.Enabled = false
		if GuiService.SelectedObject == nextBtn or GuiService.SelectedObject == skipBtn then
			GuiService.SelectedObject = nil
		end
		finishCallback = nil
		activeLines = {}
		currentIdx = 0
	end

	function api.IsVisible(): boolean
		return isOpen
	end

	return api
end

return DialogueUI
