--!strict
-- TopBarUI.luau
-- Slim, auto-hiding pixel status bar positioned inside the Roblox topbar strip
-- (to the right of the Roblox menu & chat buttons). Slides away after idle and
-- returns on hover near the top edge, tapping the pull-tab, pressing Select/View
-- on Gamepad, or whenever Cash changes.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local InputResponsive = require(script.Parent:WaitForChild("InputResponsive"))
local DataStoreStatusRemote = Remotes:WaitForChild("DataStoreStatus") :: RemoteEvent

local TopBarUI = {}

export type TopBarCallbacks = {
	OnToggleMute: (() -> boolean)?,
	OnOpenStore: (() -> ())?,
	OnSaveSettings: ((settings: any) -> ())?,
}

local AUTO_HIDE_SECONDS = 4.0

local function stroke(parent: Instance, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 2
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.Parent = parent
end

local function formatMoney(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local rev = string.reverse(s)
	local spaced = string.gsub(rev, "(%d%d%d)", "%1,")
	local res = string.reverse(spaced)
	if string.sub(res, 1, 1) == "," then
		res = string.sub(res, 2)
	end
	return "$" .. res
end

function TopBarUI.Create(playerGui: PlayerGui, callbacks: TopBarCallbacks)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PixelTopBarUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = true
	gui.Parent = playerGui

	local isRevealed = true
	local isHovering = false
	local hideToken = 0
	local lastCash: number? = nil
	local currentBarLeft = 160
	local currentBarWidth = 600
	local currentBarTop = 6
	local currentBarHeight = 40

	-- Invisible hover sensor across the topbar region (PC mouse-to-top reveal)
	local hoverZone = Instance.new("Frame")
	hoverZone.Name = "TopHoverZone"
	hoverZone.BackgroundTransparency = 1
	hoverZone.BorderSizePixel = 0
	hoverZone.Position = UDim2.fromOffset(160, 0)
	hoverZone.Size = UDim2.fromOffset(600, 58)
	hoverZone.ZIndex = 1
	hoverZone.Parent = gui

	-- Small pixel pull-tab shown only when the main bar is tucked away
	local pullTab = Instance.new("TextButton")
	pullTab.Name = "PullTab"
	pullTab.AnchorPoint = Vector2.new(0.5, 0)
	pullTab.Position = UDim2.fromOffset(460, 4)
	pullTab.Size = UDim2.fromOffset(156, 22)
	pullTab.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	pullTab.BackgroundTransparency = 0.12
	pullTab.BorderSizePixel = 0
	pullTab.Font = Enum.Font.Code
	pullTab.Text = "▼ $3,500"
	pullTab.TextColor3 = Color3.fromRGB(125, 245, 165)
	pullTab.TextSize = 11
	pullTab.AutoButtonColor = true
	pullTab.Selectable = false
	pullTab.Visible = false
	pullTab.ZIndex = 8
	pullTab.Parent = gui
	stroke(pullTab, Color3.fromRGB(72, 92, 128), 1.5)

	-- Compact DataStore Offline Safe-Mode / Sync Retrying status pill (hidden when ONLINE)
	local dsStatusPill = Instance.new("TextLabel")
	dsStatusPill.Name = "DataStoreStatusPill"
	dsStatusPill.AnchorPoint = Vector2.new(0.5, 0)
	dsStatusPill.Position = UDim2.fromOffset(460, 50)
	dsStatusPill.Size = UDim2.fromOffset(250, 20)
	dsStatusPill.BackgroundColor3 = Color3.fromRGB(58, 28, 16)
	dsStatusPill.BackgroundTransparency = 0.08
	dsStatusPill.BorderSizePixel = 0
	dsStatusPill.Font = Enum.Font.Code
	dsStatusPill.Text = "OFFLINE SAFE-MODE — SAVES PAUSED"
	dsStatusPill.TextColor3 = Color3.fromRGB(255, 206, 102)
	dsStatusPill.TextSize = 10
	dsStatusPill.Visible = false
	dsStatusPill.ZIndex = 15
	dsStatusPill.Parent = gui
	stroke(dsStatusPill, Color3.fromRGB(235, 145, 52), 1.5)

	local function applyDataStoreStatus(status: string, message: string?)
		if status == "OFFLINE_SAFE" then
			dsStatusPill.Text = if message and message ~= "" then message else "OFFLINE SAFE-MODE — SAVES PAUSED"
			dsStatusPill.BackgroundColor3 = Color3.fromRGB(62, 24, 20)
			dsStatusPill.TextColor3 = Color3.fromRGB(255, 198, 96)
			dsStatusPill.Visible = true
		elseif status == "RETRYING" then
			dsStatusPill.Text = if message and message ~= "" then message else "SYNC RETRYING..."
			dsStatusPill.BackgroundColor3 = Color3.fromRGB(52, 42, 16)
			dsStatusPill.TextColor3 = Color3.fromRGB(255, 230, 110)
			dsStatusPill.Visible = true
		else
			dsStatusPill.Visible = false
		end
	end

	DataStoreStatusRemote.OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" then
			applyDataStoreStatus(tostring(payload.Status or "ONLINE"), tostring(payload.Message or ""))
		end
	end)

	-- Main slim bar inside the Roblox topbar strip
	local bar = Instance.new("Frame")
	bar.Name = "StatusBar"
	bar.Position = UDim2.fromOffset(160, 6)
	bar.Size = UDim2.fromOffset(600, 40)
	bar.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	bar.BackgroundTransparency = 0.08
	bar.BorderSizePixel = 0
	bar.ClipsDescendants = true
	bar.ZIndex = 10
	bar.Parent = gui
	stroke(bar, Color3.fromRGB(72, 88, 124), 2)

	-- Left: Active car badge
	local carBadge = Instance.new("TextLabel")
	carBadge.Name = "CarBadge"
	carBadge.Position = UDim2.fromOffset(8, 4)
	carBadge.Size = UDim2.new(0.42, 0, 1, -8)
	carBadge.BackgroundColor3 = Color3.fromRGB(24, 30, 46)
	carBadge.BorderSizePixel = 0
	carBadge.Font = Enum.Font.Code
	carBadge.TextXAlignment = Enum.TextXAlignment.Left
	carBadge.TextTruncate = Enum.TextTruncate.AtEnd
	carBadge.Text = "[D] CIVIC HATCH '92 | 175 HP"
	carBadge.TextColor3 = Color3.fromRGB(235, 242, 255)
	carBadge.TextSize = 12
	carBadge.ZIndex = 11
	carBadge.Parent = bar
	stroke(carBadge, Color3.fromRGB(64, 80, 112), 1)
	local carPad = Instance.new("UIPadding")
	carPad.PaddingLeft = UDim.new(0, 7)
	carPad.PaddingRight = UDim.new(0, 7)
	carPad.Parent = carBadge

	-- Middle: Career stats (desktop / wide screens)
	local statsLbl = Instance.new("TextLabel")
	statsLbl.Name = "StatsLbl"
	statsLbl.Position = UDim2.new(0.43, 6, 0, 0)
	statsLbl.Size = UDim2.new(0.28, -10, 1, 0)
	statsLbl.BackgroundTransparency = 1
	statsLbl.Font = Enum.Font.Code
	statsLbl.TextXAlignment = Enum.TextXAlignment.Left
	statsLbl.TextTruncate = Enum.TextTruncate.AtEnd
	statsLbl.Text = "W:0 | C:0 | 1/4:--"
	statsLbl.TextColor3 = Color3.fromRGB(165, 182, 214)
	statsLbl.TextSize = 11
	statsLbl.ZIndex = 11
	statsLbl.Parent = bar

	-- Right: Hide chevron button
	local hideBtn = Instance.new("TextButton")
	hideBtn.Name = "HideBtn"
	hideBtn.AnchorPoint = Vector2.new(1, 0.5)
	hideBtn.Size = UDim2.fromOffset(26, 28)
	hideBtn.Position = UDim2.new(1, -6, 0.5, 0)
	hideBtn.BackgroundColor3 = Color3.fromRGB(30, 36, 52)
	hideBtn.BorderSizePixel = 0
	hideBtn.Font = Enum.Font.GothamBlack
	hideBtn.Text = "▲"
	hideBtn.TextColor3 = Color3.fromRGB(180, 195, 224)
	hideBtn.TextSize = 10
	hideBtn.Selectable = false
	hideBtn.ZIndex = 12
	hideBtn.Parent = bar
	stroke(hideBtn, Color3.fromRGB(68, 82, 112), 1)

	-- Right (left of hide): CFG (Controls & Haptics Settings) button
	local cfgBtn = Instance.new("TextButton")
	cfgBtn.Name = "CfgBtn"
	cfgBtn.AnchorPoint = Vector2.new(1, 0.5)
	cfgBtn.Size = UDim2.fromOffset(38, 28)
	cfgBtn.Position = UDim2.new(1, -36, 0.5, 0)
	cfgBtn.BackgroundColor3 = Color3.fromRGB(34, 42, 64)
	cfgBtn.BorderSizePixel = 0
	cfgBtn.Font = Enum.Font.GothamBlack
	cfgBtn.Text = "CFG"
	cfgBtn.TextColor3 = Color3.fromRGB(165, 210, 255)
	cfgBtn.TextSize = 10
	cfgBtn.Selectable = false
	cfgBtn.ZIndex = 12
	cfgBtn.Parent = bar
	stroke(cfgBtn, Color3.fromRGB(76, 98, 138), 1.5)

	-- Right (left of cfg): SFX / MUTE button
	local muteBtn = Instance.new("TextButton")
	muteBtn.Name = "MuteBtn"
	muteBtn.AnchorPoint = Vector2.new(1, 0.5)
	muteBtn.Size = UDim2.fromOffset(44, 28)
	muteBtn.Position = UDim2.new(1, -80, 0.5, 0)
	muteBtn.BackgroundColor3 = Color3.fromRGB(32, 38, 56)
	muteBtn.BorderSizePixel = 0
	muteBtn.Font = Enum.Font.GothamBlack
	muteBtn.Text = "SFX"
	muteBtn.TextColor3 = Color3.fromRGB(130, 240, 165)
	muteBtn.TextSize = 10
	muteBtn.Selectable = false
	muteBtn.ZIndex = 12
	muteBtn.Parent = bar
	stroke(muteBtn, Color3.fromRGB(76, 92, 124), 1.5)

	-----------------------------------------------------------------
	-- CONTROLS & HAPTICS SETTINGS MODAL (KEYBOARD + GAMEPAD + VIBRATION)
	-----------------------------------------------------------------
	local settingsBackdrop = Instance.new("Frame")
	settingsBackdrop.Name = "SettingsModal"
	settingsBackdrop.Size = UDim2.fromScale(1, 1)
	settingsBackdrop.BackgroundColor3 = Color3.fromRGB(6, 9, 16)
	settingsBackdrop.BackgroundTransparency = 0.35
	settingsBackdrop.Visible = false
	settingsBackdrop.ZIndex = 40
	settingsBackdrop.Parent = gui

	local settingsBox = Instance.new("Frame")
	settingsBox.AnchorPoint = Vector2.new(0.5, 0.5)
	settingsBox.Size = UDim2.fromOffset(440, 420)
	settingsBox.Position = UDim2.fromScale(0.5, 0.5)
	settingsBox.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	settingsBox.ZIndex = 41
	settingsBox.Parent = settingsBackdrop
	stroke(settingsBox, Color3.fromRGB(105, 175, 255), 2.5)

	local settingsTitle = Instance.new("TextLabel")
	settingsTitle.Size = UDim2.new(1, -56, 0, 32)
	settingsTitle.Position = UDim2.fromOffset(14, 10)
	settingsTitle.BackgroundTransparency = 1
	settingsTitle.Font = Enum.Font.GothamBlack
	settingsTitle.TextXAlignment = Enum.TextXAlignment.Left
	settingsTitle.Text = "CONTROLS & HAPTICS"
	settingsTitle.TextColor3 = Color3.fromRGB(255, 224, 90)
	settingsTitle.TextSize = 17
	settingsTitle.ZIndex = 42
	settingsTitle.Parent = settingsBox

	local closeCfgBtn = Instance.new("TextButton")
	closeCfgBtn.Size = UDim2.fromOffset(44, 44)
	closeCfgBtn.Position = UDim2.new(1, -50, 0, 4)
	closeCfgBtn.BackgroundColor3 = Color3.fromRGB(52, 58, 78)
	closeCfgBtn.Font = Enum.Font.GothamBlack
	closeCfgBtn.Text = "X"
	closeCfgBtn.TextColor3 = Color3.fromRGB(240, 244, 255)
	closeCfgBtn.TextSize = 16
	closeCfgBtn.ZIndex = 42
	closeCfgBtn.Parent = settingsBox

	local settingsScroll = Instance.new("ScrollingFrame")
	settingsScroll.Size = UDim2.new(1, -24, 1, -112)
	settingsScroll.Position = UDim2.fromOffset(12, 50)
	settingsScroll.BackgroundColor3 = Color3.fromRGB(11, 14, 22)
	settingsScroll.BorderSizePixel = 0
	settingsScroll.ScrollBarThickness = 6
	settingsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	settingsScroll.CanvasSize = UDim2.fromOffset(0, 0)
	settingsScroll.ZIndex = 42
	settingsScroll.Parent = settingsBox
	stroke(settingsScroll, Color3.fromRGB(48, 58, 82), 1.5)

	local sList = Instance.new("UIListLayout")
	sList.Padding = UDim.new(0, 6)
	sList.SortOrder = Enum.SortOrder.LayoutOrder
	sList.Parent = settingsScroll
	local sPad = Instance.new("UIPadding")
	sPad.PaddingLeft = UDim.new(0, 8)
	sPad.PaddingRight = UDim.new(0, 8)
	sPad.PaddingTop = UDim.new(0, 8)
	sPad.PaddingBottom = UDim.new(0, 8)
	sPad.Parent = settingsScroll

	local settingsFooter = Instance.new("Frame")
	settingsFooter.Size = UDim2.new(1, -24, 0, 48)
	settingsFooter.Position = UDim2.new(0, 12, 1, -56)
	settingsFooter.BackgroundTransparency = 1
	settingsFooter.ZIndex = 42
	settingsFooter.Parent = settingsBox

	local draftSettings: any = InputResponsive.GetSettings()
	local listeningBind: { Group: "Keybinds" | "GamepadBinds", Action: string }? = nil

	local function renderSettingsModal()
		for _, ch in ipairs(settingsScroll:GetChildren()) do
			if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") then
				ch:Destroy()
			end
		end
		for _, ch in ipairs(settingsFooter:GetChildren()) do
			ch:Destroy()
		end

		local hapBtn = Instance.new("TextButton")
		hapBtn.Size = UDim2.new(1, 0, 0, 44)
		hapBtn.BackgroundColor3 = if draftSettings.HapticsEnabled then Color3.fromRGB(36, 138, 78) else Color3.fromRGB(78, 42, 48)
		hapBtn.Font = Enum.Font.GothamBlack
		hapBtn.Text = if draftSettings.HapticsEnabled then "CONTROLLER HAPTICS / VIBRATION: ON" else "CONTROLLER HAPTICS / VIBRATION: OFF"
		hapBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		hapBtn.TextSize = 12
		hapBtn.ZIndex = 43
		hapBtn.Parent = settingsScroll
		hapBtn.Activated:Connect(function()
			draftSettings.HapticsEnabled = not draftSettings.HapticsEnabled
			renderSettingsModal()
		end)

		local actions = {
			{ Key = "Throttle", Label = "THROTTLE / GAS" },
			{ Key = "ShiftUp", Label = "SHIFT UP / STAGE" },
			{ Key = "ShiftDown", Label = "SHIFT DOWN" },
			{ Key = "NOS", Label = "NITROUS (NOS)" },
		}

		local function addBindSection(titleText: string, groupKey: "Keybinds" | "GamepadBinds")
			local hdr = Instance.new("TextLabel")
			hdr.Size = UDim2.new(1, 0, 0, 22)
			hdr.BackgroundTransparency = 1
			hdr.Font = Enum.Font.GothamBlack
			hdr.TextXAlignment = Enum.TextXAlignment.Left
			hdr.Text = titleText
			hdr.TextColor3 = Color3.fromRGB(145, 210, 255)
			hdr.TextSize = 11
			hdr.ZIndex = 43
			hdr.Parent = settingsScroll

			for _, act in ipairs(actions) do
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 44)
				row.BackgroundColor3 = Color3.fromRGB(22, 27, 42)
				row.ZIndex = 43
				row.Parent = settingsScroll
				stroke(row, Color3.fromRGB(52, 62, 86), 1)

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(0.55, -8, 1, 0)
				lbl.Position = UDim2.fromOffset(10, 0)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.Code
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Text = act.Label
				lbl.TextColor3 = Color3.fromRGB(225, 232, 248)
				lbl.TextSize = 12
				lbl.ZIndex = 44
				lbl.Parent = row

				local isListening = listeningBind ~= nil and listeningBind.Group == groupKey and listeningBind.Action == act.Key
				local bindBtn = Instance.new("TextButton")
				bindBtn.AnchorPoint = Vector2.new(1, 0.5)
				bindBtn.Size = UDim2.new(0.42, -8, 0, 36)
				bindBtn.Position = UDim2.new(1, -6, 0.5, 0)
				bindBtn.BackgroundColor3 = if isListening then Color3.fromRGB(235, 165, 40) else Color3.fromRGB(40, 52, 78)
				bindBtn.Font = Enum.Font.GothamBlack
				bindBtn.Text = if isListening then "PRESS KEY..." else tostring(draftSettings[groupKey][act.Key] or "?")
				bindBtn.TextColor3 = if isListening then Color3.fromRGB(16, 18, 26) else Color3.fromRGB(255, 232, 120)
				bindBtn.TextSize = 11
				bindBtn.ZIndex = 44
				bindBtn.Parent = row
				bindBtn.Activated:Connect(function()
					listeningBind = { Group = groupKey, Action = act.Key }
					renderSettingsModal()
				end)
			end
		end

		addBindSection("KEYBOARD BINDINGS (CLICK THEN PRESS KEY)", "Keybinds")
		addBindSection("GAMEPAD BINDINGS (CLICK THEN PRESS BUTTON)", "GamepadBinds")

		local resetBtn = Instance.new("TextButton")
		resetBtn.Size = UDim2.new(0.44, -4, 0, 44)
		resetBtn.Position = UDim2.new(0, 0, 0, 2)
		resetBtn.BackgroundColor3 = Color3.fromRGB(110, 52, 62)
		resetBtn.Font = Enum.Font.GothamBlack
		resetBtn.Text = "RESET DEFAULTS"
		resetBtn.TextColor3 = Color3.fromRGB(255, 235, 235)
		resetBtn.TextSize = 12
		resetBtn.ZIndex = 43
		resetBtn.Parent = settingsFooter
		resetBtn.Activated:Connect(function()
			listeningBind = nil
			draftSettings = InputResponsive.GetDefaultSettings()
			renderSettingsModal()
		end)

		local saveBtn = Instance.new("TextButton")
		saveBtn.Size = UDim2.new(0.54, 0, 0, 44)
		saveBtn.Position = UDim2.new(0.46, 0, 0, 2)
		saveBtn.BackgroundColor3 = Color3.fromRGB(46, 178, 92)
		saveBtn.Font = Enum.Font.GothamBlack
		saveBtn.Text = "SAVE & CLOSE"
		saveBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		saveBtn.TextSize = 13
		saveBtn.ZIndex = 43
		saveBtn.Parent = settingsFooter
		saveBtn.Activated:Connect(function()
			listeningBind = nil
			settingsBackdrop.Visible = false
			InputResponsive.ApplySettings(draftSettings)
			if callbacks.OnSaveSettings then
				callbacks.OnSaveSettings(draftSettings)
			end
		end)
	end

	closeCfgBtn.Activated:Connect(function()
		listeningBind = nil
		settingsBackdrop.Visible = false
	end)

	cfgBtn.Activated:Connect(function()
		reveal(false)
		listeningBind = nil
		draftSettings = InputResponsive.GetSettings()
		renderSettingsModal()
		settingsBackdrop.Visible = true
	end)

	UserInputService.InputBegan:Connect(function(input)
		if not settingsBackdrop.Visible or not listeningBind then
			return
		end
		local kc = input.KeyCode
		if kc == Enum.KeyCode.Escape then
			listeningBind = nil
			renderSettingsModal()
			return
		end
		if kc == Enum.KeyCode.Unknown then
			return
		end
		local isGp = tostring(input.UserInputType):sub(1, 7) == "Gamepad"
		if listeningBind.Group == "GamepadBinds" and isGp then
			draftSettings.GamepadBinds[listeningBind.Action] = kc.Name
			listeningBind = nil
			renderSettingsModal()
		elseif listeningBind.Group == "Keybinds" and input.UserInputType == Enum.UserInputType.Keyboard then
			draftSettings.Keybinds[listeningBind.Action] = kc.Name
			listeningBind = nil
			renderSettingsModal()
		end
	end)

	-- Right (left of mute): Clickable Cash pill (tapping opens Robux Cash Store!)
	local cashLbl = Instance.new("TextButton")
	cashLbl.Name = "CashLbl"
	cashLbl.AnchorPoint = Vector2.new(1, 0.5)
	cashLbl.Size = UDim2.fromOffset(118, 28)
	cashLbl.Position = UDim2.new(1, -88, 0.5, 0)
	cashLbl.BackgroundColor3 = Color3.fromRGB(22, 60, 40)
	cashLbl.BorderSizePixel = 0
	cashLbl.AutoButtonColor = true
	cashLbl.Selectable = false
	cashLbl.Font = Enum.Font.Code
	cashLbl.Text = "$3,500 +"
	cashLbl.TextColor3 = Color3.fromRGB(95, 250, 145)
	cashLbl.TextScaled = true
	cashLbl.ZIndex = 12
	cashLbl.Parent = bar
	stroke(cashLbl, Color3.fromRGB(65, 195, 115), 1.5)
	cashLbl.Activated:Connect(function()
		if callbacks.OnOpenStore then
			callbacks.OnOpenStore()
		end
	end)
	local cashPad = Instance.new("UIPadding")
	cashPad.PaddingLeft = UDim.new(0, 6)
	cashPad.PaddingRight = UDim.new(0, 6)
	cashPad.Parent = cashLbl
	local cashTc = Instance.new("UITextSizeConstraint")
	cashTc.MinTextSize = 10
	cashTc.MaxTextSize = 17
	cashTc.Parent = cashLbl

	-- Floating cash delta flash label ("+$1,200" / "-$500")
	local cashDeltaLbl = Instance.new("TextLabel")
	cashDeltaLbl.Name = "CashDelta"
	cashDeltaLbl.AnchorPoint = Vector2.new(1, 0)
	cashDeltaLbl.Position = UDim2.new(1, -88, 1, 4)
	cashDeltaLbl.Size = UDim2.fromOffset(118, 20)
	cashDeltaLbl.BackgroundTransparency = 1
	cashDeltaLbl.Font = Enum.Font.GothamBlack
	cashDeltaLbl.TextXAlignment = Enum.TextXAlignment.Right
	cashDeltaLbl.Text = ""
	cashDeltaLbl.TextColor3 = Color3.fromRGB(115, 255, 155)
	cashDeltaLbl.TextSize = 13
	cashDeltaLbl.Visible = false
	cashDeltaLbl.ZIndex = 15
	cashDeltaLbl.Parent = gui

	local activeTween: Tween? = nil
	local function tweenBarTo(targetY: number, showPullTabAfter: boolean)
		if activeTween then
			activeTween:Cancel()
		end
		if not showPullTabAfter then
			pullTab.Visible = false
		end
		local tw = TweenService:Create(
			bar,
			TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.fromOffset(currentBarLeft, targetY) }
		)
		activeTween = tw
		tw.Completed:Connect(function(playbackState)
			if playbackState == Enum.PlaybackState.Completed and showPullTabAfter and not isRevealed and gui.Enabled then
				pullTab.Visible = true
			end
		end)
		tw:Play()
	end

	local function scheduleAutoHide()
		hideToken += 1
		local myToken = hideToken
		task.delay(AUTO_HIDE_SECONDS, function()
			if myToken ~= hideToken then
				return
			end
			if isHovering or not gui.Enabled or not isRevealed then
				return
			end
			isRevealed = false
			tweenBarTo(-currentBarHeight - 10, true)
		end)
	end

	local function reveal(stayAutoHide: boolean?)
		if not gui.Enabled then
			return
		end
		isRevealed = true
		pullTab.Visible = false
		tweenBarTo(currentBarTop, false)
		if stayAutoHide ~= false then
			scheduleAutoHide()
		end
	end

	local function hideNow()
		hideToken += 1
		isRevealed = false
		tweenBarTo(-currentBarHeight - 10, true)
	end

	-- Compute exact geometry inside the Roblox topbar strip (to the right of Roblox buttons)
	local function applyLayout(st: InputResponsive.LayoutState)
		local vp = st.ViewportSize
		local leftEdge = 156
		local rightEdge = vp.X - 10
		local topY = 6
		local barH = 40

		local okTop, insetRect = pcall(function()
			return GuiService.TopbarInset
		end)
		if okTop and typeof(insetRect) == "Rect" and insetRect.Height >= 24 then
			-- TopbarInset covers the FREE space next to Roblox's topbar icons!
			-- On some Studio setups Min.X can be 0 when experience controls aren't reported; keep >= 148px safety margin.
			leftEdge = math.max(148, math.floor(insetRect.Min.X) + 8)
			if insetRect.Max.X > leftEdge + 180 then
				rightEdge = math.floor(insetRect.Max.X) - 8
			else
				rightEdge = vp.X - 10
			end
			barH = math.clamp(math.floor(insetRect.Height) - 10, 32, 42)
			topY = math.max(4, math.floor((insetRect.Height - barH) * 0.5))
		else
			local okInset, tl = pcall(function()
				local topLeft, _br = GuiService:GetGuiInset()
				return topLeft
			end)
			local insetH = if okInset and typeof(tl) == "Vector2" and tl.Y >= 28 then tl.Y else 48
			barH = math.clamp(math.floor(insetH) - 10, 32, 40)
			topY = math.max(4, math.floor((insetH - barH) * 0.5))
			leftEdge = if st.IsPortrait then 132 else 156
		end

		local availW = math.max(190, rightEdge - leftEdge)
		currentBarLeft = leftEdge
		currentBarWidth = availW
		currentBarTop = topY
		currentBarHeight = barH

		bar.Size = UDim2.fromOffset(currentBarWidth, currentBarHeight)
		if isRevealed then
			bar.Position = UDim2.fromOffset(currentBarLeft, currentBarTop)
		else
			bar.Position = UDim2.fromOffset(currentBarLeft, -currentBarHeight - 10)
		end

		hoverZone.Position = UDim2.fromOffset(currentBarLeft, 0)
		hoverZone.Size = UDim2.fromOffset(currentBarWidth, currentBarTop + currentBarHeight + 16)

		local pullW = math.clamp(math.floor(currentBarWidth * 0.34), 124, 176)
		pullTab.Size = UDim2.fromOffset(pullW, 22)
		pullTab.Position = UDim2.fromOffset(currentBarLeft + math.floor(currentBarWidth * 0.5), math.max(2, topY))

		local dsW = math.clamp(currentBarWidth - 16, 200, 290)
		dsStatusPill.Size = UDim2.fromOffset(dsW, 20)
		dsStatusPill.Position = UDim2.fromOffset(
			currentBarLeft + math.floor(currentBarWidth * 0.5),
			currentBarTop + currentBarHeight + 4
		)

		-- Responsive inner layout inside the slim topbar
		local innerH = math.max(24, barH - 8)
		local hideW = 24
		local cfgW = if availW < 340 then 34 else 38
		local muteW = if availW < 340 then 36 else 44
		local cashW = if availW < 320 then 80 elseif availW < 520 then 102 else 124

		hideBtn.Size = UDim2.fromOffset(hideW, innerH)
		hideBtn.Position = UDim2.new(1, -5, 0.5, 0)

		cfgBtn.Size = UDim2.fromOffset(cfgW, innerH)
		cfgBtn.Position = UDim2.new(1, -(hideW + 10), 0.5, 0)

		muteBtn.Size = UDim2.fromOffset(muteW, innerH)
		muteBtn.Position = UDim2.new(1, -(hideW + cfgW + 15), 0.5, 0)

		cashLbl.Size = UDim2.fromOffset(cashW, innerH)
		cashLbl.Position = UDim2.new(1, -(hideW + cfgW + muteW + 21), 0.5, 0)

		cashDeltaLbl.Position = UDim2.fromOffset(currentBarLeft + currentBarWidth - (hideW + cfgW + muteW + 21), currentBarTop + currentBarHeight + 2)
		cashDeltaLbl.Size = UDim2.fromOffset(cashW, 20)

		local modalW = math.clamp(st.SafeSize.X - 24, 290, 440)
		local modalH = math.clamp(st.SafeSize.Y - 28, 320, 430)
		settingsBox.Size = UDim2.fromOffset(modalW, modalH)

		local rightClusterW = hideW + cfgW + muteW + cashW + 30
		local leftSpace = availW - rightClusterW - 10

		if leftSpace >= 360 then
			local carW = math.floor(leftSpace * 0.56)
			carBadge.Visible = true
			carBadge.Position = UDim2.fromOffset(6, math.floor((barH - innerH) * 0.5))
			carBadge.Size = UDim2.fromOffset(carW, innerH)
			carBadge.TextSize = 12

			statsLbl.Visible = true
			statsLbl.Position = UDim2.fromOffset(carW + 14, 0)
			statsLbl.Size = UDim2.fromOffset(leftSpace - carW - 10, barH)
			statsLbl.TextSize = 11
		elseif leftSpace >= 120 then
			carBadge.Visible = true
			carBadge.Position = UDim2.fromOffset(6, math.floor((barH - innerH) * 0.5))
			carBadge.Size = UDim2.fromOffset(leftSpace, innerH)
			carBadge.TextSize = if leftSpace < 190 then 10 else 11
			statsLbl.Visible = false
		else
			carBadge.Visible = false
			statsLbl.Visible = false
		end
	end

	-- Interactions
	muteBtn.Activated:Connect(function()
		reveal(true)
		if callbacks.OnToggleMute then
			local muted = callbacks.OnToggleMute()
			muteBtn.Text = if muted then "MUTE" else "SFX"
			muteBtn.TextColor3 = if muted then Color3.fromRGB(255, 105, 115) else Color3.fromRGB(130, 240, 165)
		end
	end)

	hideBtn.Activated:Connect(function()
		isHovering = false
		hideNow()
	end)

	pullTab.Activated:Connect(function()
		reveal(true)
	end)

	bar.MouseEnter:Connect(function()
		isHovering = true
		if not isRevealed then
			reveal(false)
		end
	end)

	bar.MouseLeave:Connect(function()
		isHovering = false
		if isRevealed then
			scheduleAutoHide()
		end
	end)

	hoverZone.MouseEnter:Connect(function()
		isHovering = true
		if not isRevealed then
			reveal(false)
		end
	end)

	hoverZone.MouseLeave:Connect(function()
		isHovering = false
		if isRevealed then
			scheduleAutoHide()
		end
	end)

	-- Also wake on PC mouse movement into the top 56px strip (works even if another Gui covers hoverZone)
	UserInputService.InputChanged:Connect(function(input)
		if not gui.Enabled or input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local pos = input.Position
		if pos.Y <= (currentBarTop + currentBarHeight + 14) and pos.X >= currentBarLeft - 12 and pos.X <= (currentBarLeft + currentBarWidth + 12) then
			if not isRevealed then
				reveal(true)
			end
		end
	end)

	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(function()
			applyLayout(InputResponsive.GetState())
		end)
	end)

	applyLayout(InputResponsive.GetState())
	InputResponsive.OnChanged(applyLayout)

	-----------------------------------------------------------------
	-- PUBLIC API
	-----------------------------------------------------------------
	local api = {}

	function api.SetVisible(visible: boolean)
		gui.Enabled = visible
		if visible then
			applyLayout(InputResponsive.GetState())
			reveal(true)
		else
			hideToken += 1
			pullTab.Visible = false
			cashDeltaLbl.Visible = false
		end
	end

	function api.Reveal()
		reveal(true)
	end

	function api.Hide()
		hideNow()
	end

	function api.Toggle()
		if isRevealed then
			hideNow()
		else
			reveal(true)
		end
	end

	function api.SetDataStoreStatus(status: string, message: string?)
		applyDataStoreStatus(status, message)
	end

	function api.SetMutedVisual(muted: boolean)
		muteBtn.Text = if muted then "MUTE" else "SFX"
		muteBtn.TextColor3 = if muted then Color3.fromRGB(255, 105, 115) else Color3.fromRGB(130, 240, 165)
	end

	function api.UpdateProfile(profile: any)
		local car = GameConfig.GetCarById(profile.SelectedCar)
		local stats = CarPhysics.ComputeStats(profile)
		local newCash = math.floor((profile.Cash or 0) + 0.5)
		local moneyStr = formatMoney(newCash)
		local isVip = profile.Monetization and profile.Monetization.OwnedPasses and profile.Monetization.OwnedPasses.VIPClub == true
		local streak = (profile.Retention and profile.Retention.WinStreak) or 0

		cashLbl.Text = moneyStr .. " +"
		pullTab.Text = "▼ " .. moneyStr
		carBadge.Text = string.format(
			"%s[%s] %s | %d HP",
			if isVip then "[VIP] " else "",
			stats.ClassLetter,
			string.upper(car.Name),
			stats.TotalHP
		)
		carBadge.TextColor3 = if isVip then Color3.fromRGB(255, 224, 98) else Color3.fromRGB(235, 242, 255)

		local best14 = if (profile.Stats.BestQuarterET or 99) < 90
			then string.format("%.2fs", profile.Stats.BestQuarterET)
			else "--"
		local streakTag = if streak >= 2 then string.format(" | STK:%d", streak) else ""
		statsLbl.Text = string.format(
			"W:%d%s | 1/4:%s | %.0f MPH",
			profile.Stats.Wins or 0,
			streakTag,
			best14,
			profile.Stats.BestTrapMPH or 0
		)

		-- Reveal & flash delta whenever cash changes!
		if lastCash ~= nil and newCash ~= lastCash and gui.Enabled then
			local diff = newCash - lastCash
			local sign = if diff > 0 then "+" else "-"
			cashDeltaLbl.Text = sign .. formatMoney(math.abs(diff))
			cashDeltaLbl.TextColor3 = if diff > 0 then Color3.fromRGB(100, 255, 155) else Color3.fromRGB(255, 115, 115)
			cashDeltaLbl.Visible = true
			reveal(true)
			local flashMsg = cashDeltaLbl.Text
			task.delay(2.0, function()
				if cashDeltaLbl.Text == flashMsg then
					cashDeltaLbl.Visible = false
				end
			end)
		end
		if profile._ReadOnlyOffline == true then
			applyDataStoreStatus("OFFLINE_SAFE", "OFFLINE SAFE-MODE — SAVES PAUSED")
		end
		lastCash = newCash
	end

	return api
end

return TopBarUI
