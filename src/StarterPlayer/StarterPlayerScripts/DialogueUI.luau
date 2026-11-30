--!strict
-- DialogueUI.luau
-- Skippable pixel-styled pre-race & post-race character dialogue banners
-- featuring Wrench, Mina, and all 5 Story Mode chapter bosses.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))

local DialogueUI = {}

export type DialogueLine = {
	Speaker: string,
	Text: string,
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
	return s
end

function DialogueUI.Create(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PixelDialogueUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 40
	gui.Enabled = false
	gui.Parent = playerGui

	-- Clickable translucent dimmer (lets players click anywhere to advance!)
	local clickCatcher = Instance.new("TextButton")
	clickCatcher.Name = "Backdrop"
	clickCatcher.Size = UDim2.fromScale(1, 1)
	clickCatcher.BackgroundColor3 = Color3.fromRGB(6, 8, 14)
	clickCatcher.BackgroundTransparency = 0.55
	clickCatcher.Text = ""
	clickCatcher.AutoButtonColor = false
	clickCatcher.ZIndex = 1
	clickCatcher.Parent = gui

	-- Bottom-center pixel dialogue box
	local box = Instance.new("Frame")
	box.Name = "DialogueBox"
	box.Size = UDim2.new(0, 700, 0, 154)
	box.Position = UDim2.new(0.5, -350, 1, -184)
	box.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	box.ZIndex = 2
	box.Parent = gui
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

	local avatarCircle = Instance.new("TextLabel")
	avatarCircle.Size = UDim2.new(0, 66, 0, 66)
	avatarCircle.Position = UDim2.new(0.5, -33, 0, 12)
	avatarCircle.BackgroundColor3 = Color3.fromRGB(248, 175, 45)
	avatarCircle.Font = Enum.Font.GothamBlack
	avatarCircle.Text = "WR"
	avatarCircle.TextColor3 = Color3.fromRGB(16, 18, 26)
	avatarCircle.TextSize = 26
	avatarCircle.ZIndex = 4
	avatarCircle.Parent = portrait
	corner(avatarCircle, 33)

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
	speakerLbl.Size = UDim2.new(0, 340, 0, 26)
	speakerLbl.Position = UDim2.new(0, 136, 0, 12)
	speakerLbl.BackgroundTransparency = 1
	speakerLbl.Font = Enum.Font.GothamBlack
	speakerLbl.TextXAlignment = Enum.TextXAlignment.Left
	speakerLbl.Text = "WRENCH"
	speakerLbl.TextColor3 = Color3.fromRGB(248, 175, 45)
	speakerLbl.TextSize = 18
	speakerLbl.ZIndex = 3
	speakerLbl.Parent = box

	local subLbl = Instance.new("TextLabel")
	subLbl.Size = UDim2.new(0, 210, 0, 22)
	subLbl.Position = UDim2.new(1, -224, 0, 14)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.Code
	subLbl.TextXAlignment = Enum.TextXAlignment.Right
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
	countLbl.Size = UDim2.new(0, 180, 0, 24)
	countLbl.Position = UDim2.new(0, 136, 1, -34)
	countLbl.BackgroundTransparency = 1
	countLbl.Font = Enum.Font.Code
	countLbl.TextXAlignment = Enum.TextXAlignment.Left
	countLbl.Text = "1 / 2  •  [SPACE / CLICK]"
	countLbl.TextColor3 = Color3.fromRGB(130, 150, 185)
	countLbl.TextSize = 11
	countLbl.ZIndex = 3
	countLbl.Parent = box

	local skipBtn = Instance.new("TextButton")
	skipBtn.Size = UDim2.new(0, 96, 0, 30)
	skipBtn.Position = UDim2.new(1, -234, 1, -38)
	skipBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 72)
	skipBtn.Font = Enum.Font.GothamBold
	skipBtn.Text = "SKIP >>"
	skipBtn.TextColor3 = Color3.fromRGB(215, 224, 242)
	skipBtn.TextSize = 12
	skipBtn.ZIndex = 4
	skipBtn.Parent = box
	corner(skipBtn, 7)

	local nextBtn = Instance.new("TextButton")
	nextBtn.Size = UDim2.new(0, 118, 0, 30)
	nextBtn.Position = UDim2.new(1, -130, 1, -38)
	nextBtn.BackgroundColor3 = Color3.fromRGB(45, 180, 95)
	nextBtn.Font = Enum.Font.GothamBlack
	nextBtn.Text = "CONTINUE"
	nextBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	nextBtn.TextSize = 12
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

	local function closeAndFinish()
		if not isOpen then
			return
		end
		isOpen = false
		gui.Enabled = false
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
		avatarCircle.BackgroundColor3 = accent
		avatarCircle.Text = sp.Initials or "??"
		roleLbl.Text = sp.Role or "RACER"
		speakerLbl.Text = sp.Name or line.Speaker
		speakerLbl.TextColor3 = accent
		bodyLbl.Text = line.Text

		countLbl.Text = string.format("%d / %d  •  [SPACE / CLICK]", currentIdx, #activeLines)
		nextBtn.Text = if currentIdx >= #activeLines then "LET'S GO!" else "NEXT >"
	end

	local function advance()
		if not isOpen then
			return
		end
		currentIdx += 1
		if currentIdx > #activeLines then
			closeAndFinish()
		else
			renderCurrentLine()
		end
	end

	nextBtn.MouseButton1Click:Connect(advance)
	clickCatcher.MouseButton1Click:Connect(advance)
	skipBtn.MouseButton1Click:Connect(closeAndFinish)

	UserInputService.InputBegan:Connect(function(input, gp)
		if not isOpen then
			return
		end
		local kc = input.KeyCode
		if kc == Enum.KeyCode.Space or kc == Enum.KeyCode.Return or kc == Enum.KeyCode.E then
			advance()
		elseif kc == Enum.KeyCode.Escape then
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
		gui.Enabled = true
		renderCurrentLine()
	end

	function api.Hide()
		isOpen = false
		gui.Enabled = false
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
