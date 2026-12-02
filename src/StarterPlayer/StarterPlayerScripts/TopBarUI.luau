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
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local InputResponsive = require(script.Parent:WaitForChild("InputResponsive"))

local TopBarUI = {}

export type TopBarCallbacks = {
	OnToggleMute: (() -> boolean)?,
	OnOpenStore: (() -> ())?,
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

	-- Right (left of hide): SFX / MUTE button
	local muteBtn = Instance.new("TextButton")
	muteBtn.Name = "MuteBtn"
	muteBtn.AnchorPoint = Vector2.new(1, 0.5)
	muteBtn.Size = UDim2.fromOffset(44, 28)
	muteBtn.Position = UDim2.new(1, -38, 0.5, 0)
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

		-- Responsive inner layout inside the slim topbar
		local innerH = math.max(24, barH - 8)
		local hideW = 24
		local muteW = if availW < 340 then 38 else 44
		local cashW = if availW < 320 then 84 elseif availW < 520 then 104 else 124

		hideBtn.Size = UDim2.fromOffset(hideW, innerH)
		hideBtn.Position = UDim2.new(1, -5, 0.5, 0)

		muteBtn.Size = UDim2.fromOffset(muteW, innerH)
		muteBtn.Position = UDim2.new(1, -(hideW + 10), 0.5, 0)

		cashLbl.Size = UDim2.fromOffset(cashW, innerH)
		cashLbl.Position = UDim2.new(1, -(hideW + muteW + 16), 0.5, 0)

		cashDeltaLbl.Position = UDim2.fromOffset(currentBarLeft + currentBarWidth - (hideW + muteW + 16), currentBarTop + currentBarHeight + 2)
		cashDeltaLbl.Size = UDim2.fromOffset(cashW, 20)

		local rightClusterW = hideW + muteW + cashW + 26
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
		lastCash = newCash
	end

	return api
end

return TopBarUI
