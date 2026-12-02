--!strict
-- LiveOpsUI.luau
-- Pure 2D Pixel-Art LiveOps, Rewards, Season Pass, Robux Store, Mystery Crates,
-- Global Leaderboards, Onboarding Guide, Playtime Gift Pill, Contextual Top-Up,
-- and Server Flex Ticker (DisplayOrder = 25).

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PixelCar2D = require(Modules:WaitForChild("PixelCar2D"))
local InputResponsive = require(script.Parent:WaitForChild("InputResponsive"))
local SoundController = require(script.Parent:WaitForChild("SoundController"))

local RetentionData = GameConfig.RETENTION
local MonetizationData = GameConfig.MONETIZATION

local LiveOpsUI = {}

export type LiveOpsModal = "NONE" | "REWARDS" | "SEASON" | "STORE" | "RANKS"

export type LiveOpsCallbacks = {
	OnQuickStartOnboarding: () -> (),
	OnClaimDailyStreak: () -> (),
	OnClaimPlaytimeGift: (giftId: string) -> (),
	OnClaimContract: (contractId: string) -> (),
	OnRedeemCode: (code: string) -> (),
	OnClaimGroupReward: () -> (),
	OnClaimSeasonTier: (tierNum: number, track: string) -> (),
	OnOpenCrate: () -> (),
	OnPurchaseGamepass: (passKey: string) -> (),
	OnPurchaseProduct: (productKey: string) -> (),
	OnRequestLeaderboards: () -> (),
	OnBuyCarFromOffer: (carId: string) -> (),
	OnModalChanged: ((open: boolean) -> ())?,
}

local function stroke(parent: Instance, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 2
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.Parent = parent
	return s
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

local function formatClock(sec: number): string
	local s = math.max(0, math.floor(sec))
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	local r = s % 60
	if h > 0 then
		return string.format("%dh %02dm", h, m)
	end
	return string.format("%02d:%02d", m, r)
end

-- Dynamic Roblox Robux price cache (via GetProductInfoAsync when real IDs are set)
local priceCache: { [string]: number } = {}
local function getRobuxPrice(kind: string, key: string, assetId: number, fallback: number): number
	local ck = kind .. "_" .. key
	if priceCache[ck] then
		return priceCache[ck]
	end
	if assetId and assetId > 0 then
		task.spawn(function()
			local ok, info = pcall(function()
				local infoType = if kind == "GAMEPASS" then Enum.InfoType.GamePass else Enum.InfoType.Product
				return MarketplaceService:GetProductInfo(assetId, infoType)
			end)
			if ok and type(info) == "table" and tonumber(info.PriceInRobux) then
				priceCache[ck] = tonumber(info.PriceInRobux) :: number
			end
		end)
	end
	return fallback
end

function LiveOpsUI.Create(playerGui: PlayerGui, callbacks: LiveOpsCallbacks)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PixelLiveOpsUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 25
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = true
	gui.Parent = playerGui

	local safeRoot = InputResponsive.CreateSafeRoot(gui)

	local profile: any = GameConfig.CreateDefaultProfile()
	local retState: any = nil
	local monState: any = nil
	local leaderboardData: any = nil
	local syncedAtClock = os.clock()
	local hudAllowed = true
	local onboardingDismissed = false

	local currentModal: LiveOpsModal = "NONE"
	local rewardsSubTab: "STREAK" | "CONTRACTS" | "CODES" = "STREAK"
	local storeSubTab: "FEATURED" | "CRATES" | "CASH" | "PASSES" = "FEATURED"
	local rankSubTab: "QuarterET" | "TrapMPH" | "Wins" | "PvpELO" = "QuarterET"
	local lastCrateResult: any = nil
	local isSpinningCrate = false

	-----------------------------------------------------------------
	-- 1. SERVER FLEX NEWS TICKER (Top-Center Announcement Banner)
	-----------------------------------------------------------------
	local ticker = Instance.new("Frame")
	ticker.Name = "FlexTicker"
	ticker.AnchorPoint = Vector2.new(0.5, 0)
	ticker.Size = UDim2.new(0, 460, 0, 44)
	ticker.Position = UDim2.new(0.5, 0, 0, -60)
	ticker.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
	ticker.BorderSizePixel = 0
	ticker.Visible = false
	ticker.ZIndex = 40
	ticker.Parent = safeRoot
	local tickerStroke = stroke(ticker, Color3.fromRGB(255, 205, 55), 2.5)

	local tickerTitle = Instance.new("TextLabel")
	tickerTitle.Size = UDim2.new(1, -16, 0, 18)
	tickerTitle.Position = UDim2.fromOffset(8, 3)
	tickerTitle.BackgroundTransparency = 1
	tickerTitle.Font = Enum.Font.GothamBlack
	tickerTitle.Text = "SERVER FLEX!"
	tickerTitle.TextColor3 = Color3.fromRGB(255, 215, 72)
	tickerTitle.TextSize = 12
	tickerTitle.ZIndex = 41
	tickerTitle.Parent = ticker

	local tickerDetail = Instance.new("TextLabel")
	tickerDetail.Size = UDim2.new(1, -16, 0, 18)
	tickerDetail.Position = UDim2.fromOffset(8, 22)
	tickerDetail.BackgroundTransparency = 1
	tickerDetail.Font = Enum.Font.Code
	tickerDetail.TextTruncate = Enum.TextTruncate.AtEnd
	tickerDetail.Text = ""
	tickerDetail.TextColor3 = Color3.fromRGB(238, 244, 255)
	tickerDetail.TextSize = 12
	tickerDetail.ZIndex = 41
	tickerDetail.Parent = ticker

	local tickerToken = 0
	local function showTicker(title: string, detail: string, accentRGB: { number }?)
		tickerToken += 1
		local tok = tickerToken
		local col = if accentRGB and #accentRGB >= 3
			then Color3.fromRGB(accentRGB[1], accentRGB[2], accentRGB[3])
			else Color3.fromRGB(255, 205, 55)
		tickerStroke.Color = col
		tickerTitle.TextColor3 = col
		tickerTitle.Text = string.upper(title)
		tickerDetail.Text = detail
		ticker.Visible = true
		ticker.Position = UDim2.new(0.5, 0, 0, -56)
		TweenService:Create(ticker, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, 12),
		}):Play()
		task.delay(4.2, function()
			if tickerToken ~= tok then
				return
			end
			local tw = TweenService:Create(ticker, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.new(0.5, 0, 0, -56),
			})
			tw:Play()
			tw.Completed:Once(function()
				if tickerToken == tok then
					ticker.Visible = false
				end
			end)
		end)
	end

	-----------------------------------------------------------------
	-- 2. FLOATING PLAYTIME GIFT PILL (Bottom-Left on Non-Race Screens)
	-----------------------------------------------------------------
	local giftPill = Instance.new("TextButton")
	giftPill.Name = "PlaytimeGiftPill"
	giftPill.AnchorPoint = Vector2.new(0, 1)
	giftPill.Size = UDim2.fromOffset(146, 40)
	giftPill.Position = UDim2.new(0, 12, 1, -12)
	giftPill.BackgroundColor3 = Color3.fromRGB(20, 28, 44)
	giftPill.BorderSizePixel = 0
	giftPill.AutoButtonColor = true
	giftPill.Font = Enum.Font.GothamBlack
	giftPill.Text = "GIFT: 05:00"
	giftPill.TextColor3 = Color3.fromRGB(145, 220, 255)
	giftPill.TextSize = 12
	giftPill.Visible = false
	giftPill.ZIndex = 12
	giftPill.Parent = safeRoot
	local giftPillStroke = stroke(giftPill, Color3.fromRGB(72, 138, 225), 2)

	local nextClaimableGiftId: string? = nil

	-----------------------------------------------------------------
	-- 3. FIRST-60-SECONDS ONBOARDING GUIDE CARD
	-----------------------------------------------------------------
	local onboardCard = Instance.new("Frame")
	onboardCard.Name = "OnboardingCard"
	onboardCard.AnchorPoint = Vector2.new(0.5, 1)
	onboardCard.Size = UDim2.fromOffset(390, 82)
	onboardCard.Position = UDim2.new(0.5, 0, 1, -12)
	onboardCard.BackgroundColor3 = Color3.fromRGB(18, 28, 44)
	onboardCard.BorderSizePixel = 0
	onboardCard.Visible = false
	onboardCard.ZIndex = 14
	onboardCard.Parent = safeRoot
	stroke(onboardCard, Color3.fromRGB(78, 232, 146), 2.5)

	local obTitle = Instance.new("TextLabel")
	obTitle.Size = UDim2.new(1, -148, 0, 22)
	obTitle.Position = UDim2.fromOffset(12, 8)
	obTitle.BackgroundTransparency = 1
	obTitle.Font = Enum.Font.GothamBlack
	obTitle.TextXAlignment = Enum.TextXAlignment.Left
	obTitle.Text = "ROOKIE FAST-START BONUS!"
	obTitle.TextColor3 = Color3.fromRGB(115, 248, 168)
	obTitle.TextSize = 13
	obTitle.ZIndex = 15
	obTitle.Parent = onboardCard

	local obSub = Instance.new("TextLabel")
	obSub.Size = UDim2.new(1, -148, 0, 42)
	obSub.Position = UDim2.fromOffset(12, 30)
	obSub.BackgroundTransparency = 1
	obSub.Font = Enum.Font.Gotham
	obSub.TextWrapped = true
	obSub.TextXAlignment = Enum.TextXAlignment.Left
	obSub.Text = "Run your 1st 1/8 Mile race now & win +$2,500 Cash + 1 Free Crate Key!"
	obSub.TextColor3 = Color3.fromRGB(218, 232, 250)
	obSub.TextSize = 11
	obSub.ZIndex = 15
	obSub.Parent = onboardCard

	local obGoBtn = Instance.new("TextButton")
	obGoBtn.AnchorPoint = Vector2.new(1, 0.5)
	obGoBtn.Size = UDim2.fromOffset(116, 46)
	obGoBtn.Position = UDim2.new(1, -10, 0.5, 6)
	obGoBtn.BackgroundColor3 = Color3.fromRGB(42, 186, 98)
	obGoBtn.BorderSizePixel = 0
	obGoBtn.Font = Enum.Font.GothamBlack
	obGoBtn.Text = "RACE NOW ▶"
	obGoBtn.TextColor3 = Color3.fromRGB(12, 22, 16)
	obGoBtn.TextSize = 13
	obGoBtn.ZIndex = 16
	obGoBtn.Parent = onboardCard
	stroke(obGoBtn, Color3.fromRGB(145, 255, 185), 2)
	obGoBtn.Activated:Connect(function()
		SoundController.PlayMenuClick(false)
		onboardCard.Visible = false
		callbacks.OnQuickStartOnboarding()
	end)

	local obClose = Instance.new("TextButton")
	obClose.Size = UDim2.fromOffset(20, 20)
	obClose.Position = UDim2.new(1, -24, 0, 4)
	obClose.BackgroundColor3 = Color3.fromRGB(48, 56, 76)
	obClose.BorderSizePixel = 0
	obClose.Font = Enum.Font.GothamBlack
	obClose.Text = "X"
	obClose.TextColor3 = Color3.fromRGB(220, 228, 245)
	obClose.TextSize = 11
	obClose.ZIndex = 16
	obClose.Parent = onboardCard
	obClose.Activated:Connect(function()
		onboardingDismissed = true
		onboardCard.Visible = false
	end)

	-----------------------------------------------------------------
	-- 4. MAIN SCALABLE LIVEOPS MODAL SHELL
	-----------------------------------------------------------------
	local backdrop = Instance.new("Frame")
	backdrop.Name = "LiveOpsBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(6, 9, 16)
	backdrop.BackgroundTransparency = 0.32
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 20
	backdrop.Parent = gui

	local modalBox = Instance.new("Frame")
	modalBox.Name = "ModalBox"
	modalBox.AnchorPoint = Vector2.new(0.5, 0.5)
	modalBox.Size = UDim2.fromOffset(740, 468)
	modalBox.Position = UDim2.fromScale(0.5, 0.5)
	modalBox.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
	modalBox.BorderSizePixel = 0
	modalBox.ZIndex = 21
	modalBox.Parent = backdrop
	local modalStroke = stroke(modalBox, Color3.fromRGB(82, 165, 255), 2.5)

	local modalScale = Instance.new("UIScale")
	modalScale.Parent = modalBox

	local modalHeader = Instance.new("Frame")
	modalHeader.Size = UDim2.new(1, 0, 0, 48)
	modalHeader.BackgroundColor3 = Color3.fromRGB(20, 26, 42)
	modalHeader.BorderSizePixel = 0
	modalHeader.ZIndex = 22
	modalHeader.Parent = modalBox

	local modalTitle = Instance.new("TextLabel")
	modalTitle.Size = UDim2.new(1, -180, 1, 0)
	modalTitle.Position = UDim2.fromOffset(16, 0)
	modalTitle.BackgroundTransparency = 1
	modalTitle.Font = Enum.Font.GothamBlack
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.Text = "REWARDS HUB"
	modalTitle.TextColor3 = Color3.fromRGB(255, 224, 92)
	modalTitle.TextSize = 18
	modalTitle.ZIndex = 23
	modalTitle.Parent = modalHeader

	local modalCurrency = Instance.new("TextLabel")
	modalCurrency.AnchorPoint = Vector2.new(1, 0.5)
	modalCurrency.Size = UDim2.fromOffset(195, 28)
	modalCurrency.Position = UDim2.new(1, -56, 0.5, 0)
	modalCurrency.BackgroundColor3 = Color3.fromRGB(14, 22, 34)
	modalCurrency.BorderSizePixel = 0
	modalCurrency.Font = Enum.Font.Code
	modalCurrency.Text = "$3,500 | KEYS: 0"
	modalCurrency.TextColor3 = Color3.fromRGB(115, 245, 165)
	modalCurrency.TextSize = 12
	modalCurrency.ZIndex = 23
	modalCurrency.Parent = modalHeader
	stroke(modalCurrency, Color3.fromRGB(58, 92, 128), 1.5)

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Size = UDim2.fromOffset(36, 36)
	closeBtn.Position = UDim2.new(1, -10, 0.5, 0)
	closeBtn.BackgroundColor3 = Color3.fromRGB(185, 48, 56)
	closeBtn.BorderSizePixel = 0
	closeBtn.Font = Enum.Font.GothamBlack
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.TextSize = 16
	closeBtn.ZIndex = 23
	closeBtn.Parent = modalHeader
	stroke(closeBtn, Color3.fromRGB(255, 145, 152), 1.5)

	local tabRow = Instance.new("Frame")
	tabRow.Size = UDim2.new(1, -24, 0, 34)
	tabRow.Position = UDim2.fromOffset(12, 54)
	tabRow.BackgroundTransparency = 1
	tabRow.ZIndex = 22
	tabRow.Parent = modalBox

	local bodyScroll = Instance.new("ScrollingFrame")
	bodyScroll.Size = UDim2.new(1, -24, 1, -102)
	bodyScroll.Position = UDim2.fromOffset(12, 92)
	bodyScroll.BackgroundColor3 = Color3.fromRGB(10, 13, 22)
	bodyScroll.BorderSizePixel = 0
	bodyScroll.ScrollBarThickness = 6
	bodyScroll.CanvasSize = UDim2.fromOffset(0, 0)
	bodyScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	bodyScroll.ZIndex = 22
	bodyScroll.Parent = modalBox
	stroke(bodyScroll, Color3.fromRGB(46, 58, 84), 1.5)

	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.Padding = UDim.new(0, 8)
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Parent = bodyScroll

	local bodyPad = Instance.new("UIPadding")
	bodyPad.PaddingLeft = UDim.new(0, 10)
	bodyPad.PaddingRight = UDim.new(0, 10)
	bodyPad.PaddingTop = UDim.new(0, 10)
	bodyPad.PaddingBottom = UDim.new(0, 10)
	bodyPad.Parent = bodyScroll

	-----------------------------------------------------------------
	-- 5. CONTEXTUAL POPUP (Short on Cash / Post-Test-Drive Offer / Crate Win)
	-----------------------------------------------------------------
	local popupBackdrop = Instance.new("Frame")
	popupBackdrop.Name = "ContextualPopup"
	popupBackdrop.Size = UDim2.fromScale(1, 1)
	popupBackdrop.BackgroundColor3 = Color3.fromRGB(4, 6, 12)
	popupBackdrop.BackgroundTransparency = 0.35
	popupBackdrop.BorderSizePixel = 0
	popupBackdrop.Visible = false
	popupBackdrop.ZIndex = 35
	popupBackdrop.Parent = gui

	local popupBox = Instance.new("Frame")
	popupBox.AnchorPoint = Vector2.new(0.5, 0.5)
	popupBox.Size = UDim2.fromOffset(420, 265)
	popupBox.Position = UDim2.fromScale(0.5, 0.5)
	popupBox.BackgroundColor3 = Color3.fromRGB(16, 22, 36)
	popupBox.BorderSizePixel = 0
	popupBox.ZIndex = 36
	popupBox.Parent = popupBackdrop
	local popupStroke = stroke(popupBox, Color3.fromRGB(255, 200, 52), 2.5)
	local popupScale = Instance.new("UIScale")
	popupScale.Parent = popupBox

	local popupContent = Instance.new("Frame")
	popupContent.Size = UDim2.fromScale(1, 1)
	popupContent.BackgroundTransparency = 1
	popupContent.ZIndex = 37
	popupContent.Parent = popupBox

	local function clearGuiChildren(p: Instance)
		for _, ch in ipairs(p:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
	end

	local function closeModal()
		currentModal = "NONE"
		backdrop.Visible = false
		if callbacks.OnModalChanged then
			callbacks.OnModalChanged(false)
		end
	end

	closeBtn.Activated:Connect(function()
		SoundController.PlayMenuClick(true)
		closeModal()
	end)

	local function makeSubTabs(defs: { { Id: string, Label: string } }, activeId: string, onPick: (string) -> ())
		clearGuiChildren(tabRow)
		local count = math.max(1, #defs)
		local step = 1 / count
		for i, d in ipairs(defs) do
			local active = (d.Id == activeId)
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(step - 0.015, 0, 1, 0)
			b.Position = UDim2.new((i - 1) * step, 0, 0, 0)
			b.BackgroundColor3 = if active then Color3.fromRGB(48, 138, 232) else Color3.fromRGB(26, 32, 48)
			b.BorderSizePixel = 0
			b.Font = Enum.Font.GothamBlack
			b.Text = d.Label
			b.TextColor3 = if active then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(178, 195, 222)
			b.TextSize = 12
			b.ZIndex = 23
			b.Parent = tabRow
			stroke(b, if active then Color3.fromRGB(142, 212, 255) else Color3.fromRGB(54, 66, 94), 1.5)
			b.Activated:Connect(function()
				SoundController.PlayMenuClick(false)
				onPick(d.Id)
			end)
		end
	end

	local function addMiniCarPreview(parent: Instance, carId: string, pos: UDim2, size: UDim2)
		local bay = Instance.new("Frame")
		bay.Position = pos
		bay.Size = size
		bay.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
		bay.BorderSizePixel = 0
		bay.ClipsDescendants = true
		bay.ZIndex = 24
		bay.Parent = parent
		stroke(bay, Color3.fromRGB(56, 72, 104), 1.5)

		local carDef = GameConfig.GetCarById(carId)
		local sig = carDef.DefaultCosmetics or carDef.BossCosmetics
		local sp = PixelCar2D.Build({
			CarId = carId,
			Paint = (sig and sig.Paint) or carDef.DefaultColor,
			RimColor = (sig and sig.RimColor) or { 212, 218, 226 },
			Spoiler = (sig and sig.Spoiler) or "gt_wing",
			RideHeight = if sig and type(sig.RideHeight) == "number" then sig.RideHeight else -0.22,
			Livery = (sig and sig.Livery) or "none",
			UnderglowEnabled = if sig and sig.UnderglowEnabled == true then true else false,
			UnderglowColor = (sig and sig.UnderglowColor) or { 45, 225, 255 },
			TireLettering = (sig and sig.TireLettering) or "none",
			TireVisual = "Sport",
		}, bay)
		sp.Root.AnchorPoint = Vector2.new(0.5, 0.5)
		sp.Root.Position = UDim2.fromScale(0.5, 0.54)
		sp.Root.Size = UDim2.fromScale(0.92, 0.88)
	end

	local renderModal: () -> ()

	-----------------------------------------------------------------
	-- MODAL RENDERERS
	-----------------------------------------------------------------
	local function renderRewardsModal()
		modalTitle.Text = "DAILY REWARDS, CONTRACTS & CODES"
		modalStroke.Color = Color3.fromRGB(78, 225, 148)
		makeSubTabs({
			{ Id = "STREAK", Label = "7-DAY STREAK & GIFTS" },
			{ Id = "CONTRACTS", Label = "DAILY CONTRACTS" },
			{ Id = "CODES", Label = "CODES & CLUB" },
		}, rewardsSubTab, function(id)
			rewardsSubTab = id :: any
			renderModal()
		end)

		local rs = retState
		if rewardsSubTab == "STREAK" then
			-- 7-Day Login Streak Grid
			local hdr = Instance.new("TextLabel")
			hdr.Size = UDim2.new(1, 0, 0, 22)
			hdr.BackgroundTransparency = 1
			hdr.Font = Enum.Font.GothamBlack
			hdr.TextXAlignment = Enum.TextXAlignment.Left
			hdr.Text = "7-DAY LOGIN STREAK (VIP GETS +50% STREAK CASH!)"
			hdr.TextColor3 = Color3.fromRGB(255, 220, 92)
			hdr.TextSize = 13
			hdr.ZIndex = 23
			hdr.Parent = bodyScroll

			local grid = Instance.new("Frame")
			grid.Size = UDim2.new(1, 0, 0, 126)
			grid.BackgroundTransparency = 1
			grid.ZIndex = 23
			grid.Parent = bodyScroll

			local curDay = if rs then (rs.StreakDay or 1) else 1
			local canClaim = if rs then (rs.CanClaimStreak == true) else false

			for i, dayDef in ipairs(RetentionData.LOGIN_STREAK) do
				local card = Instance.new("Frame")
				card.Size = UDim2.new(1 / 7 - 0.01, 0, 1, 0)
				card.Position = UDim2.new((i - 1) / 7, 0, 0, 0)
				local isToday = (i == curDay)
				local isPast = (i < curDay) or (isToday and not canClaim)
				card.BackgroundColor3 = if isToday and canClaim
					then Color3.fromRGB(28, 72, 48)
					elseif isPast then Color3.fromRGB(20, 32, 28)
					else Color3.fromRGB(22, 28, 44)
				card.BorderSizePixel = 0
				card.ZIndex = 23
				card.Parent = grid
				stroke(card, if isToday and canClaim then Color3.fromRGB(92, 255, 152) else Color3.fromRGB(54, 68, 96), if isToday then 2 else 1.5)

				local dLbl = Instance.new("TextLabel")
				dLbl.Size = UDim2.new(1, 0, 0, 22)
				dLbl.Position = UDim2.fromOffset(0, 6)
				dLbl.BackgroundTransparency = 1
				dLbl.Font = Enum.Font.GothamBlack
				dLbl.Text = "DAY " .. tostring(dayDef.Day)
				dLbl.TextColor3 = if i == 7 then Color3.fromRGB(255, 205, 55) else Color3.fromRGB(165, 212, 255)
				dLbl.TextSize = 12
				dLbl.ZIndex = 24
				dLbl.Parent = card

				local rLbl = Instance.new("TextLabel")
				rLbl.Size = UDim2.new(1, -6, 0, 46)
				rLbl.Position = UDim2.fromOffset(3, 30)
				rLbl.BackgroundTransparency = 1
				rLbl.Font = Enum.Font.Code
				rLbl.TextWrapped = true
				rLbl.Text = dayDef.Label
				rLbl.TextColor3 = Color3.fromRGB(240, 246, 255)
				rLbl.TextSize = 11
				rLbl.ZIndex = 24
				rLbl.Parent = card

				local stBtn = Instance.new("TextButton")
				stBtn.Size = UDim2.new(1, -10, 0, 28)
				stBtn.Position = UDim2.new(0, 5, 1, -34)
				stBtn.BorderSizePixel = 0
				stBtn.Font = Enum.Font.GothamBlack
				stBtn.TextSize = 11
				stBtn.ZIndex = 24
				stBtn.Parent = card
				if isToday and canClaim then
					stBtn.BackgroundColor3 = Color3.fromRGB(48, 205, 108)
					stBtn.Text = "CLAIM!"
					stBtn.TextColor3 = Color3.fromRGB(12, 24, 16)
					stBtn.Activated:Connect(function()
						SoundController.PlayCashRegister()
						callbacks.OnClaimDailyStreak()
					end)
				elseif isPast then
					stBtn.BackgroundColor3 = Color3.fromRGB(36, 56, 46)
					stBtn.Text = "CLAIMED"
					stBtn.TextColor3 = Color3.fromRGB(130, 215, 165)
				else
					stBtn.BackgroundColor3 = Color3.fromRGB(34, 40, 58)
					stBtn.Text = "LOCKED"
					stBtn.TextColor3 = Color3.fromRGB(135, 148, 175)
				end
			end

			-- In-Session Playtime Milestone Gifts
			local ptHdr = Instance.new("TextLabel")
			ptHdr.Size = UDim2.new(1, 0, 0, 22)
			ptHdr.BackgroundTransparency = 1
			ptHdr.Font = Enum.Font.GothamBlack
			ptHdr.TextXAlignment = Enum.TextXAlignment.Left
			ptHdr.Text = "SESSION PLAYTIME GIFTS (STAY & RACE TO UNLOCK FREE KEYS!)"
			ptHdr.TextColor3 = Color3.fromRGB(125, 215, 255)
			ptHdr.TextSize = 13
			ptHdr.ZIndex = 23
			ptHdr.Parent = bodyScroll

			local ptRow = Instance.new("Frame")
			ptRow.Size = UDim2.new(1, 0, 0, 106)
			ptRow.BackgroundTransparency = 1
			ptRow.ZIndex = 23
			ptRow.Parent = bodyScroll

			local elapsed = if rs then (rs.SessionElapsedSec + (os.clock() - syncedAtClock)) else 0
			local ptClaimed = if rs and rs.PlaytimeClaimed then rs.PlaytimeClaimed else {}

			for i, g in ipairs(RetentionData.PLAYTIME_GIFTS) do
				local c = Instance.new("Frame")
				c.Size = UDim2.new(0.24, 0, 1, 0)
				c.Position = UDim2.new((i - 1) * 0.253, 0, 0, 0)
				local isClaimed = ptClaimed[g.Id] == true
				local ready = (elapsed >= g.Seconds) and not isClaimed
				c.BackgroundColor3 = if ready then Color3.fromRGB(26, 66, 46) else Color3.fromRGB(22, 28, 44)
				c.BorderSizePixel = 0
				c.ZIndex = 23
				c.Parent = ptRow
				stroke(c, if ready then Color3.fromRGB(92, 255, 152) else Color3.fromRGB(54, 68, 96), 1.5)

				local mLbl = Instance.new("TextLabel")
				mLbl.Size = UDim2.new(1, 0, 0, 22)
				mLbl.Position = UDim2.fromOffset(0, 8)
				mLbl.BackgroundTransparency = 1
				mLbl.Font = Enum.Font.GothamBlack
				mLbl.Text = tostring(g.Minutes) .. " MIN GIFT"
				mLbl.TextColor3 = Color3.fromRGB(255, 220, 92)
				mLbl.TextSize = 12
				mLbl.ZIndex = 24
				mLbl.Parent = c

				local rewLbl = Instance.new("TextLabel")
				rewLbl.Size = UDim2.new(1, -8, 0, 28)
				rewLbl.Position = UDim2.fromOffset(4, 32)
				rewLbl.BackgroundTransparency = 1
				rewLbl.Font = Enum.Font.Code
				rewLbl.Text = g.Label
				rewLbl.TextColor3 = Color3.fromRGB(238, 245, 255)
				rewLbl.TextSize = 13
				rewLbl.ZIndex = 24
				rewLbl.Parent = c

				local gb = Instance.new("TextButton")
				gb.Size = UDim2.new(1, -14, 0, 30)
				gb.Position = UDim2.new(0, 7, 1, -38)
				gb.BorderSizePixel = 0
				gb.Font = Enum.Font.GothamBlack
				gb.TextSize = 11
				gb.ZIndex = 24
				gb.Parent = c
				if isClaimed then
					gb.BackgroundColor3 = Color3.fromRGB(36, 56, 46)
					gb.Text = "CLAIMED ✓"
					gb.TextColor3 = Color3.fromRGB(130, 215, 165)
				elseif ready then
					gb.BackgroundColor3 = Color3.fromRGB(48, 205, 108)
					gb.Text = "CLAIM NOW!"
					gb.TextColor3 = Color3.fromRGB(12, 24, 16)
					gb.Activated:Connect(function()
						SoundController.PlayCashRegister()
						callbacks.OnClaimPlaytimeGift(g.Id)
					end)
				else
					gb.BackgroundColor3 = Color3.fromRGB(34, 42, 60)
					gb.Text = formatClock(g.Seconds - elapsed)
					gb.TextColor3 = Color3.fromRGB(165, 195, 232)
				end
			end

		elseif rewardsSubTab == "CONTRACTS" then
			local contracts = if rs and rs.Contracts then rs.Contracts else {}
			for _, cv in ipairs(contracts) do
				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, 0, 0, 76)
				card.BackgroundColor3 = if cv.Completed and not cv.Claimed then Color3.fromRGB(24, 58, 42) else Color3.fromRGB(22, 28, 44)
				card.BorderSizePixel = 0
				card.ZIndex = 23
				card.Parent = bodyScroll
				stroke(card, if cv.Completed and not cv.Claimed then Color3.fromRGB(88, 245, 152) else Color3.fromRGB(54, 68, 96), 1.5)

				local tLbl = Instance.new("TextLabel")
				tLbl.Size = UDim2.new(0.68, 0, 0, 22)
				tLbl.Position = UDim2.fromOffset(12, 6)
				tLbl.BackgroundTransparency = 1
				tLbl.Font = Enum.Font.GothamBlack
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.Text = string.upper(cv.Title)
				tLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
				tLbl.TextSize = 14
				tLbl.ZIndex = 24
				tLbl.Parent = card

				local dLbl = Instance.new("TextLabel")
				dLbl.Size = UDim2.new(0.68, 0, 0, 18)
				dLbl.Position = UDim2.fromOffset(12, 28)
				dLbl.BackgroundTransparency = 1
				dLbl.Font = Enum.Font.Gotham
				dLbl.TextXAlignment = Enum.TextXAlignment.Left
				dLbl.Text = string.format("%s  (%d / %d)", cv.Description, cv.Progress, cv.Target)
				dLbl.TextColor3 = Color3.fromRGB(178, 202, 234)
				dLbl.TextSize = 11
				dLbl.ZIndex = 24
				dLbl.Parent = card

				-- Progress Bar
				local pBg = Instance.new("Frame")
				pBg.Size = UDim2.new(0.65, 0, 0, 12)
				pBg.Position = UDim2.fromOffset(12, 52)
				pBg.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
				pBg.BorderSizePixel = 0
				pBg.ZIndex = 24
				pBg.Parent = card
				local pFill = Instance.new("Frame")
				pFill.Size = UDim2.fromScale(math.clamp(cv.Progress / math.max(1, cv.Target), 0, 1), 1)
				pFill.BackgroundColor3 = if cv.Completed then Color3.fromRGB(72, 232, 138) else Color3.fromRGB(62, 162, 255)
				pFill.BorderSizePixel = 0
				pFill.ZIndex = 25
				pFill.Parent = pBg

				local cb = Instance.new("TextButton")
				cb.AnchorPoint = Vector2.new(1, 0.5)
				cb.Size = UDim2.new(0.28, 0, 0, 44)
				cb.Position = UDim2.new(1, -10, 0.5, 0)
				cb.BorderSizePixel = 0
				cb.Font = Enum.Font.GothamBlack
				cb.TextSize = 11
				cb.ZIndex = 24
				cb.Parent = card
				if cv.Claimed then
					cb.BackgroundColor3 = Color3.fromRGB(36, 56, 46)
					cb.Text = "CLAIMED ✓"
					cb.TextColor3 = Color3.fromRGB(130, 215, 165)
				elseif cv.Completed then
					cb.BackgroundColor3 = Color3.fromRGB(48, 205, 108)
					cb.Text = string.format("CLAIM %s\n+%d XP", formatMoney(cv.Cash), cv.SeasonXP)
					cb.TextColor3 = Color3.fromRGB(12, 24, 16)
					cb.Activated:Connect(function()
						SoundController.PlayCashRegister()
						callbacks.OnClaimContract(cv.Id)
					end)
				else
					cb.BackgroundColor3 = Color3.fromRGB(34, 42, 60)
					cb.Text = string.format("%s\n+%d XP", formatMoney(cv.Cash), cv.SeasonXP)
					cb.TextColor3 = Color3.fromRGB(178, 196, 224)
				end
			end

			-- Complete All 3 Bonus Card
			local claimedAll = if rs then (rs.AllContractsClaimedCount or 0) else 0
			local bonusClaimed = if rs then (rs.AllContractsBonusClaimed == true) else false
			local allReady = (claimedAll >= 3) and not bonusClaimed
			local bCard = Instance.new("Frame")
			bCard.Size = UDim2.new(1, 0, 0, 66)
			bCard.BackgroundColor3 = if allReady then Color3.fromRGB(48, 40, 18) else Color3.fromRGB(24, 28, 42)
			bCard.BorderSizePixel = 0
			bCard.ZIndex = 23
			bCard.Parent = bodyScroll
			stroke(bCard, Color3.fromRGB(255, 202, 56), 2)

			local bLbl = Instance.new("TextLabel")
			bLbl.Size = UDim2.new(0.68, 0, 1, 0)
			bLbl.Position = UDim2.fromOffset(12, 0)
			bLbl.BackgroundTransparency = 1
			bLbl.Font = Enum.Font.GothamBlack
			bLbl.TextXAlignment = Enum.TextXAlignment.Left
			bLbl.Text = string.format("ALL-3 DAILY CLEAR BONUS (%d/3): +$5,000 & +1x CRATE KEY!", claimedAll)
			bLbl.TextColor3 = Color3.fromRGB(255, 224, 98)
			bLbl.TextSize = 13
			bLbl.ZIndex = 24
			bLbl.Parent = bCard

			local bBtn = Instance.new("TextButton")
			bBtn.AnchorPoint = Vector2.new(1, 0.5)
			bBtn.Size = UDim2.new(0.28, 0, 0, 40)
			bBtn.Position = UDim2.new(1, -10, 0.5, 0)
			bBtn.BorderSizePixel = 0
			bBtn.Font = Enum.Font.GothamBlack
			bBtn.TextSize = 12
			bBtn.ZIndex = 24
			bBtn.Parent = bCard
			if bonusClaimed then
				bBtn.BackgroundColor3 = Color3.fromRGB(36, 56, 46)
				bBtn.Text = "CLAIMED ✓"
				bBtn.TextColor3 = Color3.fromRGB(130, 215, 165)
			elseif allReady then
				bBtn.BackgroundColor3 = Color3.fromRGB(248, 192, 42)
				bBtn.Text = "CLAIM KEY!"
				bBtn.TextColor3 = Color3.fromRGB(20, 18, 10)
				bBtn.Activated:Connect(function()
					SoundController.PlayCashRegister()
					callbacks.OnClaimContract("ALL_BONUS")
				end)
			else
				bBtn.BackgroundColor3 = Color3.fromRGB(40, 46, 66)
				bBtn.Text = tostring(claimedAll) .. " / 3"
				bBtn.TextColor3 = Color3.fromRGB(165, 178, 204)
			end

		else
			-- Promo Codes + Group/Club Chest + Friend Co-Play Status
			local codeCard = Instance.new("Frame")
			codeCard.Size = UDim2.new(1, 0, 0, 96)
			codeCard.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
			codeCard.BorderSizePixel = 0
			codeCard.ZIndex = 23
			codeCard.Parent = bodyScroll
			stroke(codeCard, Color3.fromRGB(82, 168, 255), 1.5)

			local cHdr = Instance.new("TextLabel")
			cHdr.Size = UDim2.new(1, -24, 0, 22)
			cHdr.Position = UDim2.fromOffset(12, 8)
			cHdr.BackgroundTransparency = 1
			cHdr.Font = Enum.Font.GothamBlack
			cHdr.TextXAlignment = Enum.TextXAlignment.Left
			cHdr.Text = "REDEEM PROMO CODE (TRY: RELEASE, TURBO, M3GTR)"
			cHdr.TextColor3 = Color3.fromRGB(142, 216, 255)
			cHdr.TextSize = 13
			cHdr.ZIndex = 24
			cHdr.Parent = codeCard

			local codeBox = Instance.new("TextBox")
			codeBox.Size = UDim2.new(0.68, 0, 0, 40)
			codeBox.Position = UDim2.fromOffset(12, 40)
			codeBox.BackgroundColor3 = Color3.fromRGB(12, 16, 28)
			codeBox.BorderSizePixel = 0
			codeBox.Font = Enum.Font.Code
			codeBox.PlaceholderText = "ENTER CODE HERE..."
			codeBox.Text = ""
			codeBox.TextColor3 = Color3.fromRGB(255, 255, 255)
			codeBox.TextSize = 15
			codeBox.ClearTextOnFocus = false
			codeBox.ZIndex = 24
			codeBox.Parent = codeCard
			stroke(codeBox, Color3.fromRGB(68, 92, 134), 1.5)

			local redBtn = Instance.new("TextButton")
			redBtn.AnchorPoint = Vector2.new(1, 0)
			redBtn.Size = UDim2.new(0.27, 0, 0, 40)
			redBtn.Position = UDim2.new(1, -12, 0, 40)
			redBtn.BackgroundColor3 = Color3.fromRGB(48, 198, 106)
			redBtn.BorderSizePixel = 0
			redBtn.Font = Enum.Font.GothamBlack
			redBtn.Text = "REDEEM"
			redBtn.TextColor3 = Color3.fromRGB(12, 24, 16)
			redBtn.TextSize = 14
			redBtn.ZIndex = 24
			redBtn.Parent = codeCard
			redBtn.Activated:Connect(function()
				SoundController.PlayMenuClick(false)
				callbacks.OnRedeemCode(codeBox.Text)
				codeBox.Text = ""
			end)

			-- Group / Like Community Chest
			local grpClaimed = if rs then (rs.GroupRewardClaimed == true) else false
			local grpCard = Instance.new("Frame")
			grpCard.Size = UDim2.new(1, 0, 0, 74)
			grpCard.BackgroundColor3 = Color3.fromRGB(24, 30, 48)
			grpCard.BorderSizePixel = 0
			grpCard.ZIndex = 23
			grpCard.Parent = bodyScroll
			stroke(grpCard, Color3.fromRGB(245, 190, 52), 1.5)

			local gTitle = Instance.new("TextLabel")
			gTitle.Size = UDim2.new(0.66, 0, 0, 22)
			gTitle.Position = UDim2.fromOffset(12, 10)
			gTitle.BackgroundTransparency = 1
			gTitle.Font = Enum.Font.GothamBlack
			gTitle.TextXAlignment = Enum.TextXAlignment.Left
			gTitle.Text = "COMMUNITY CLUB CHEST (+$5,000 + 1x CRATE KEY)"
			gTitle.TextColor3 = Color3.fromRGB(255, 222, 92)
			gTitle.TextSize = 13
			gTitle.ZIndex = 24
			gTitle.Parent = grpCard

			local gSub = Instance.new("TextLabel")
			gSub.Size = UDim2.new(0.66, 0, 0, 24)
			gSub.Position = UDim2.fromOffset(12, 36)
			gSub.BackgroundTransparency = 1
			gSub.Font = Enum.Font.Gotham
			gSub.TextXAlignment = Enum.TextXAlignment.Left
			gSub.Text = "Join our Roblox Group & Like the game to unlock this one-time reward!"
			gSub.TextColor3 = Color3.fromRGB(185, 202, 232)
			gSub.TextSize = 11
			gSub.ZIndex = 24
			gSub.Parent = grpCard

			local gBtn = Instance.new("TextButton")
			gBtn.AnchorPoint = Vector2.new(1, 0.5)
			gBtn.Size = UDim2.new(0.28, 0, 0, 42)
			gBtn.Position = UDim2.new(1, -12, 0.5, 0)
			gBtn.BackgroundColor3 = if grpClaimed then Color3.fromRGB(36, 56, 46) else Color3.fromRGB(242, 178, 40)
			gBtn.BorderSizePixel = 0
			gBtn.Font = Enum.Font.GothamBlack
			gBtn.Text = if grpClaimed then "CLAIMED ✓" else "CLAIM CHEST"
			gBtn.TextColor3 = if grpClaimed then Color3.fromRGB(130, 215, 165) else Color3.fromRGB(20, 18, 10)
			gBtn.TextSize = 12
			gBtn.ZIndex = 24
			gBtn.Parent = grpCard
			gBtn.Activated:Connect(function()
				if not grpClaimed then
					SoundController.PlayCashRegister()
					callbacks.OnClaimGroupReward()
				end
			end)

			-- Friend Co-Play Live Status Card
			local fCount = if rs then (rs.FriendCount or 0) else 0
			local fActive = fCount >= 1
			local fCard = Instance.new("Frame")
			fCard.Size = UDim2.new(1, 0, 0, 68)
			fCard.BackgroundColor3 = if fActive then Color3.fromRGB(24, 54, 42) else Color3.fromRGB(22, 26, 40)
			fCard.BorderSizePixel = 0
			fCard.ZIndex = 23
			fCard.Parent = bodyScroll
			stroke(fCard, if fActive then Color3.fromRGB(82, 238, 148) else Color3.fromRGB(64, 78, 108), 1.5)

			local fLbl = Instance.new("TextLabel")
			fLbl.Size = UDim2.new(1, -24, 1, 0)
			fLbl.Position = UDim2.fromOffset(12, 0)
			fLbl.BackgroundTransparency = 1
			fLbl.Font = Enum.Font.GothamBold
			fLbl.TextWrapped = true
			fLbl.TextXAlignment = Enum.TextXAlignment.Left
			fLbl.Text = if fActive
				then string.format("FRIEND CO-PLAY ACTIVE! (%d Friend(s) in server) — Earning +15%% BONUS CASH on every race!", fCount)
				else "FRIEND CO-PLAY BONUS (+15% CASH): Invite a Roblox friend to your server to automatically earn +15% extra race cash!"
			fLbl.TextColor3 = if fActive then Color3.fromRGB(122, 255, 178) else Color3.fromRGB(190, 206, 232)
			fLbl.TextSize = 12
			fLbl.ZIndex = 24
			fLbl.Parent = fCard
		end
	end

	local function renderSeasonModal()
		modalTitle.Text = RetentionData.SEASON.Name
		modalStroke.Color = Color3.fromRGB(248, 152, 42)
		clearGuiChildren(tabRow)

		local sXP = if retState then (retState.SeasonXP or 0) else (profile.Season and profile.Season.XP or 0)
		local xpPer = RetentionData.SEASON.XPPerTier
		local curTier = math.min(RetentionData.SEASON.MaxTier, math.floor(sXP / xpPer))
		local premUnlocked = profile.Season and profile.Season.PremiumUnlocked == true

		-- Season XP header bar inside tabRow
		local xpBarBg = Instance.new("Frame")
		xpBarBg.Size = UDim2.new(0.68, 0, 1, 0)
		xpBarBg.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
		xpBarBg.BorderSizePixel = 0
		xpBarBg.ZIndex = 23
		xpBarBg.Parent = tabRow
		stroke(xpBarBg, Color3.fromRGB(245, 165, 48), 1.5)

		local frac = if curTier >= RetentionData.SEASON.MaxTier then 1 else ((sXP % xpPer) / xpPer)
		local xpFill = Instance.new("Frame")
		xpFill.Size = UDim2.fromScale(frac, 1)
		xpFill.BackgroundColor3 = Color3.fromRGB(228, 132, 28)
		xpFill.BackgroundTransparency = 0.25
		xpFill.BorderSizePixel = 0
		xpFill.ZIndex = 23
		xpFill.Parent = xpBarBg

		local xpTxt = Instance.new("TextLabel")
		xpTxt.Size = UDim2.fromScale(1, 1)
		xpTxt.BackgroundTransparency = 1
		xpTxt.Font = Enum.Font.GothamBlack
		xpTxt.Text = string.format("TIER %d / %d  •  %d XP  (RACE & DO CONTRACTS TO LEVEL UP!)", curTier, RetentionData.SEASON.MaxTier, sXP)
		xpTxt.TextColor3 = Color3.fromRGB(255, 248, 225)
		xpTxt.TextSize = 11
		xpTxt.ZIndex = 24
		xpTxt.Parent = xpBarBg

		local premProd = MonetizationData.FindProductByKey("SeasonPass_Premium")
		local premPrice = if premProd then getRobuxPrice("PRODUCT", premProd.Key, premProd.Id, premProd.DefaultRobux) else 249
		local premBtn = Instance.new("TextButton")
		premBtn.AnchorPoint = Vector2.new(1, 0)
		premBtn.Size = UDim2.new(0.30, 0, 1, 0)
		premBtn.Position = UDim2.fromScale(1, 0)
		premBtn.BackgroundColor3 = if premUnlocked then Color3.fromRGB(42, 138, 82) else Color3.fromRGB(245, 168, 36)
		premBtn.BorderSizePixel = 0
		premBtn.Font = Enum.Font.GothamBlack
		premBtn.Text = if premUnlocked then "PREMIUM ACTIVE ✓" else string.format("UNLOCK PREMIUM (%d R$)", premPrice)
		premBtn.TextColor3 = if premUnlocked then Color3.fromRGB(235, 255, 242) else Color3.fromRGB(20, 16, 10)
		premBtn.TextSize = 11
		premBtn.ZIndex = 23
		premBtn.Parent = tabRow
		premBtn.Activated:Connect(function()
			if not premUnlocked then
				SoundController.PlayMenuClick(false)
				callbacks.OnPurchaseProduct("SeasonPass_Premium")
			end
		end)

		-- Grand Prize Showcase Banner (Tokyo Drift Han's RX-7 Fortune '06!)
		local hero = Instance.new("Frame")
		hero.Size = UDim2.new(1, 0, 0, 96)
		hero.BackgroundColor3 = Color3.fromRGB(28, 22, 34)
		hero.BorderSizePixel = 0
		hero.ZIndex = 23
		hero.Parent = bodyScroll
		stroke(hero, Color3.fromRGB(255, 148, 38), 2)

		addMiniCarPreview(hero, "rx7_veilside_06", UDim2.fromOffset(10, 10), UDim2.fromOffset(164, 76))

		local hTitle = Instance.new("TextLabel")
		hTitle.Size = UDim2.new(1, -190, 0, 24)
		hTitle.Position = UDim2.fromOffset(184, 12)
		hTitle.BackgroundTransparency = 1
		hTitle.Font = Enum.Font.GothamBlack
		hTitle.TextXAlignment = Enum.TextXAlignment.Left
		hTitle.Text = "TIER 20 GRAND PRIZE: [R1] RX-7 FORTUNE '06"
		hTitle.TextColor3 = Color3.fromRGB(255, 185, 58)
		hTitle.TextSize = 15
		hTitle.ZIndex = 24
		hTitle.Parent = hero

		local hDesc = Instance.new("TextLabel")
		hDesc.Size = UDim2.new(1, -190, 0, 48)
		hDesc.Position = UDim2.fromOffset(184, 38)
		hDesc.BackgroundTransparency = 1
		hDesc.Font = Enum.Font.Gotham
		hDesc.TextWrapped = true
		hDesc.TextXAlignment = Enum.TextXAlignment.Left
		hDesc.Text = "Iconic orange-and-black Tokyo widebody rotary legend (1,220 HP, 9,600 RPM). Earn Free Track Cash & Crate Keys on every tier!"
		hDesc.TextColor3 = Color3.fromRGB(220, 228, 244)
		hDesc.TextSize = 11
		hDesc.ZIndex = 24
		hDesc.Parent = hero

		-- 20-Tier List
		local claimedF = (profile.Season and profile.Season.ClaimedFree) or {}
		local claimedP = (profile.Season and profile.Season.ClaimedPremium) or {}
		for _, tDef in ipairs(RetentionData.SEASON.Tiers) do
			local unlocked = curTier >= tDef.Tier
			local key = tostring(tDef.Tier)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 48)
			row.BackgroundColor3 = if unlocked then Color3.fromRGB(22, 30, 46) else Color3.fromRGB(16, 20, 32)
			row.BorderSizePixel = 0
			row.ZIndex = 23
			row.Parent = bodyScroll
			stroke(row, if tDef.Tier == 20 then Color3.fromRGB(255, 175, 42) else Color3.fromRGB(48, 58, 82), 1.5)

			local tBadge = Instance.new("TextLabel")
			tBadge.Size = UDim2.fromOffset(66, 36)
			tBadge.Position = UDim2.fromOffset(6, 6)
			tBadge.BackgroundColor3 = if unlocked then Color3.fromRGB(52, 165, 102) else Color3.fromRGB(36, 42, 60)
			tBadge.BorderSizePixel = 0
			tBadge.Font = Enum.Font.GothamBlack
			tBadge.Text = "T" .. tostring(tDef.Tier)
			tBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
			tBadge.TextSize = 14
			tBadge.ZIndex = 24
			tBadge.Parent = row

			-- Free Claim Button
			local fClaimed = claimedF[key] == true
			local fBtn = Instance.new("TextButton")
			fBtn.Size = UDim2.new(0.42, 0, 0, 36)
			fBtn.Position = UDim2.fromOffset(80, 6)
			fBtn.BorderSizePixel = 0
			fBtn.Font = Enum.Font.GothamBold
			fBtn.TextSize = 11
			fBtn.ZIndex = 24
			fBtn.Parent = row
			if fClaimed then
				fBtn.BackgroundColor3 = Color3.fromRGB(32, 52, 42)
				fBtn.Text = "FREE: " .. tDef.Free.Label .. " ✓"
				fBtn.TextColor3 = Color3.fromRGB(130, 215, 165)
			elseif unlocked then
				fBtn.BackgroundColor3 = Color3.fromRGB(48, 198, 108)
				fBtn.Text = "CLAIM FREE: " .. tDef.Free.Label
				fBtn.TextColor3 = Color3.fromRGB(12, 24, 16)
				fBtn.Activated:Connect(function()
					SoundController.PlayCashRegister()
					callbacks.OnClaimSeasonTier(tDef.Tier, "FREE")
				end)
			else
				fBtn.BackgroundColor3 = Color3.fromRGB(28, 34, 50)
				fBtn.Text = "FREE: " .. tDef.Free.Label
				fBtn.TextColor3 = Color3.fromRGB(158, 174, 202)
			end

			-- Premium Claim Button
			local pClaimed = claimedP[key] == true
			local pBtn = Instance.new("TextButton")
			pBtn.AnchorPoint = Vector2.new(1, 0)
			pBtn.Size = UDim2.new(0.43, 0, 0, 36)
			pBtn.Position = UDim2.new(1, -8, 0, 6)
			pBtn.BorderSizePixel = 0
			pBtn.Font = Enum.Font.GothamBlack
			pBtn.TextSize = 11
			pBtn.ZIndex = 24
			pBtn.Parent = row
			if pClaimed then
				pBtn.BackgroundColor3 = Color3.fromRGB(54, 48, 26)
				pBtn.Text = "PREM: " .. tDef.Premium.Label .. " ✓"
				pBtn.TextColor3 = Color3.fromRGB(242, 208, 112)
			elseif unlocked and premUnlocked then
				pBtn.BackgroundColor3 = Color3.fromRGB(248, 182, 42)
				pBtn.Text = "CLAIM PREM: " .. tDef.Premium.Label
				pBtn.TextColor3 = Color3.fromRGB(22, 16, 8)
				pBtn.Activated:Connect(function()
					SoundController.PlayCashRegister()
					callbacks.OnClaimSeasonTier(tDef.Tier, "PREMIUM")
				end)
			else
				pBtn.BackgroundColor3 = Color3.fromRGB(36, 30, 48)
				pBtn.Text = (if premUnlocked then "PREM: " else "🔒 PREM: ") .. tDef.Premium.Label
				pBtn.TextColor3 = Color3.fromRGB(228, 188, 98)
			end
		end
	end

	local function renderStoreModal()
		local isStudioTest = monState and monState.StudioTestEnabled == true
		modalTitle.Text = if isStudioTest then "PIXEL ROBUX STORE (STUDIO TEST MODE)" else "PIXEL ROBUX STORE & CRATES"
		modalStroke.Color = Color3.fromRGB(255, 198, 48)
		makeSubTabs({
			{ Id = "FEATURED", Label = "STARTER & FEATURED" },
			{ Id = "CRATES", Label = "MYSTERY CRATES" },
			{ Id = "CASH", Label = "CASH & BOOSTS" },
			{ Id = "PASSES", Label = "GAMEPASSES" },
		}, storeSubTab, function(id)
			storeSubTab = id :: any
			renderModal()
		end)

		local ownedPasses = (profile.Monetization and profile.Monetization.OwnedPasses) or {}
		local keys = (profile.Monetization and profile.Monetization.CrateKeys) or 0
		local restricted = monState and monState.PaidRandomRestricted == true

		if storeSubTab == "FEATURED" then
			local starter = MonetizationData.FindProductByKey("StarterPack")
			local starterAvail = if monState then (monState.StarterPackAvailable == true) else not (profile.Monetization and profile.Monetization.StarterPackPurchased)
			local starterRem = if monState then math.max(0, (monState.StarterPackRemainingSec or 0) - (os.clock() - syncedAtClock)) else 86400
			if starter then
				local sCard = Instance.new("Frame")
				sCard.Size = UDim2.new(1, 0, 0, 128)
				sCard.BackgroundColor3 = Color3.fromRGB(20, 42, 34)
				sCard.BorderSizePixel = 0
				sCard.ZIndex = 23
				sCard.Parent = bodyScroll
				stroke(sCard, Color3.fromRGB(82, 245, 128), 2.5)

				addMiniCarPreview(sCard, "eclipse_gsx_99", UDim2.fromOffset(10, 14), UDim2.fromOffset(176, 100))

				local stTitle = Instance.new("TextLabel")
				stTitle.Size = UDim2.new(1, -204, 0, 24)
				stTitle.Position = UDim2.fromOffset(196, 10)
				stTitle.BackgroundTransparency = 1
				stTitle.Font = Enum.Font.GothamBlack
				stTitle.TextXAlignment = Enum.TextXAlignment.Left
				stTitle.Text = "LIMITED STARTER PACK — 75% OFF!"
				stTitle.TextColor3 = Color3.fromRGB(118, 255, 142)
				stTitle.TextSize = 15
				stTitle.ZIndex = 24
				stTitle.Parent = sCard

				local stDesc = Instance.new("TextLabel")
				stDesc.Size = UDim2.new(1, -204, 0, 42)
				stDesc.Position = UDim2.fromOffset(196, 36)
				stDesc.BackgroundTransparency = 1
				stDesc.Font = Enum.Font.Gotham
				stDesc.TextWrapped = true
				stDesc.TextXAlignment = Enum.TextXAlignment.Left
				stDesc.Text = starter.Description .. (if starterAvail then ("  •  Expires in " .. formatClock(starterRem)) else "")
				stDesc.TextColor3 = Color3.fromRGB(224, 242, 234)
				stDesc.TextSize = 11
				stDesc.ZIndex = 24
				stDesc.Parent = sCard

				local price = getRobuxPrice("PRODUCT", starter.Key, starter.Id, starter.DefaultRobux)
				local buyS = Instance.new("TextButton")
				buyS.Size = UDim2.fromOffset(180, 36)
				buyS.Position = UDim2.fromOffset(196, 82)
				buyS.BackgroundColor3 = if starterAvail then Color3.fromRGB(52, 215, 106) else Color3.fromRGB(48, 56, 68)
				buyS.BorderSizePixel = 0
				buyS.Font = Enum.Font.GothamBlack
				buyS.Text = if starterAvail then string.format("BUY PACK (%d R$)", price) else "CLAIMED / EXPIRED"
				buyS.TextColor3 = if starterAvail then Color3.fromRGB(10, 22, 14) else Color3.fromRGB(158, 168, 186)
				buyS.TextSize = 13
				buyS.ZIndex = 24
				buyS.Parent = sCard
				buyS.Activated:Connect(function()
					if starterAvail then
						SoundController.PlayMenuClick(false)
						callbacks.OnPurchaseProduct("StarterPack")
					end
				end)
			end

			-- Featured Top 2 Gamepasses right below Starter Pack
			for _, key in ipairs({ "DoubleCash", "VIPClub" }) do
				local gp = MonetizationData.FindGamepassByKey(key)
				if gp then
					local owned = ownedPasses[gp.Key] == true
					local ac = Color3.fromRGB(gp.AccentColor[1], gp.AccentColor[2], gp.AccentColor[3])
					local card = Instance.new("Frame")
					card.Size = UDim2.new(1, 0, 0, 72)
					card.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
					card.BorderSizePixel = 0
					card.ZIndex = 23
					card.Parent = bodyScroll
					stroke(card, ac, 2)

					local nLbl = Instance.new("TextLabel")
					nLbl.Size = UDim2.new(0.68, 0, 0, 22)
					nLbl.Position = UDim2.fromOffset(12, 8)
					nLbl.BackgroundTransparency = 1
					nLbl.Font = Enum.Font.GothamBlack
					nLbl.TextXAlignment = Enum.TextXAlignment.Left
					nLbl.Text = gp.Name
					nLbl.TextColor3 = ac
					nLbl.TextSize = 14
					nLbl.ZIndex = 24
					nLbl.Parent = card

					local dLbl = Instance.new("TextLabel")
					dLbl.Size = UDim2.new(0.68, 0, 0, 34)
					dLbl.Position = UDim2.fromOffset(12, 32)
					dLbl.BackgroundTransparency = 1
					dLbl.Font = Enum.Font.Gotham
					dLbl.TextWrapped = true
					dLbl.TextXAlignment = Enum.TextXAlignment.Left
					dLbl.Text = gp.Description
					dLbl.TextColor3 = Color3.fromRGB(198, 212, 236)
					dLbl.TextSize = 11
					dLbl.ZIndex = 24
					dLbl.Parent = card

					local pr = getRobuxPrice("GAMEPASS", gp.Key, gp.Id, gp.DefaultRobux)
					local pb = Instance.new("TextButton")
					pb.AnchorPoint = Vector2.new(1, 0.5)
					pb.Size = UDim2.new(0.26, 0, 0, 42)
					pb.Position = UDim2.new(1, -10, 0.5, 0)
					pb.BackgroundColor3 = if owned then Color3.fromRGB(36, 56, 46) else ac
					pb.BorderSizePixel = 0
					pb.Font = Enum.Font.GothamBlack
					pb.Text = if owned then "OWNED ✓" else string.format("%d R$", pr)
					pb.TextColor3 = if owned then Color3.fromRGB(130, 215, 165) else Color3.fromRGB(14, 18, 26)
					pb.TextSize = 14
					pb.ZIndex = 24
					pb.Parent = card
					pb.Activated:Connect(function()
						if not owned then
							SoundController.PlayMenuClick(false)
							callbacks.OnPurchaseGamepass(gp.Key)
						end
					end)
				end
			end

		elseif storeSubTab == "CRATES" then
			-- Showcase the 2 Famous Icon Crate Cars side-by-side!
			local showcase = Instance.new("Frame")
			showcase.Size = UDim2.new(1, 0, 0, 120)
			showcase.BackgroundColor3 = Color3.fromRGB(18, 22, 36)
			showcase.BorderSizePixel = 0
			showcase.ZIndex = 23
			showcase.Parent = bodyScroll
			stroke(showcase, Color3.fromRGB(255, 185, 38), 2)

			addMiniCarPreview(showcase, "skyline_r34_2f", UDim2.fromOffset(10, 10), UDim2.fromOffset(162, 74))
			local l1 = Instance.new("TextLabel")
			l1.Size = UDim2.fromOffset(162, 22)
			l1.Position = UDim2.fromOffset(10, 88)
			l1.BackgroundTransparency = 1
			l1.Font = Enum.Font.GothamBlack
			l1.Text = "LEGENDARY (4%): R34 '99"
			l1.TextColor3 = Color3.fromRGB(255, 198, 52)
			l1.TextSize = 11
			l1.ZIndex = 24
			l1.Parent = showcase

			addMiniCarPreview(showcase, "jesko_apex_24", UDim2.fromOffset(184, 10), UDim2.fromOffset(162, 74))
			local l2 = Instance.new("TextLabel")
			l2.Size = UDim2.fromOffset(162, 22)
			l2.Position = UDim2.fromOffset(184, 88)
			l2.BackgroundTransparency = 1
			l2.Font = Enum.Font.GothamBlack
			l2.Text = "MYTHIC (1%): JESKO '24"
			l2.TextColor3 = Color3.fromRGB(255, 78, 102)
			l2.TextSize = 11
			l2.ZIndex = 24
			l2.Parent = showcase

			local openBtn = Instance.new("TextButton")
			openBtn.AnchorPoint = Vector2.new(1, 0)
			openBtn.Size = UDim2.new(1, -366, 0, 52)
			openBtn.Position = UDim2.new(1, -10, 0, 12)
			openBtn.BackgroundColor3 = if keys >= 1 and not isSpinningCrate then Color3.fromRGB(52, 208, 112) else Color3.fromRGB(54, 62, 82)
			openBtn.BorderSizePixel = 0
			openBtn.Font = Enum.Font.GothamBlack
			openBtn.Text = if isSpinningCrate then "SPINNING..." else string.format("OPEN CRATE\n(YOU HAVE %d KEYS)", keys)
			openBtn.TextColor3 = if keys >= 1 then Color3.fromRGB(10, 24, 16) else Color3.fromRGB(178, 190, 212)
			openBtn.TextSize = 13
			openBtn.ZIndex = 24
			openBtn.Parent = showcase
			stroke(openBtn, Color3.fromRGB(145, 255, 185), 1.5)
			openBtn.Activated:Connect(function()
				if keys >= 1 and not isSpinningCrate then
					isSpinningCrate = true
					SoundController.PlayMenuClick(false)
					renderModal()
					callbacks.OnOpenCrate()
				end
			end)

			local earnHint = Instance.new("TextLabel")
			earnHint.AnchorPoint = Vector2.new(1, 0)
			earnHint.Size = UDim2.new(1, -366, 0, 42)
			earnHint.Position = UDim2.new(1, -10, 0, 70)
			earnHint.BackgroundTransparency = 1
			earnHint.Font = Enum.Font.Gotham
			earnHint.TextWrapped = true
			earnHint.Text = "Earn FREE Keys from Tournaments, Daily Streaks, Playtime Gifts & Contracts!"
			earnHint.TextColor3 = Color3.fromRGB(165, 210, 248)
			earnHint.TextSize = 11
			earnHint.ZIndex = 24
			earnHint.Parent = showcase

			-- 100% Transparent Drop Odds Bar (Roblox Policy Compliance!)
			local oddsCard = Instance.new("Frame")
			oddsCard.Size = UDim2.new(1, 0, 0, 58)
			oddsCard.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
			oddsCard.BorderSizePixel = 0
			oddsCard.ZIndex = 23
			oddsCard.Parent = bodyScroll
			stroke(oddsCard, Color3.fromRGB(62, 78, 112), 1.5)

			local oHdr = Instance.new("TextLabel")
			oHdr.Size = UDim2.new(1, -16, 0, 18)
			oHdr.Position = UDim2.fromOffset(8, 4)
			oHdr.BackgroundTransparency = 1
			oHdr.Font = Enum.Font.GothamBlack
			oHdr.TextXAlignment = Enum.TextXAlignment.Left
			oHdr.Text = "VERIFIED DROP ODDS (100% TRANSPARENT — DUPLICATE CARS PAY BONUS CASH):"
			oHdr.TextColor3 = Color3.fromRGB(205, 220, 245)
			oHdr.TextSize = 10
			oHdr.ZIndex = 24
			oHdr.Parent = oddsCard

			local oddsRow = Instance.new("Frame")
			oddsRow.Size = UDim2.new(1, -16, 0, 26)
			oddsRow.Position = UDim2.fromOffset(8, 25)
			oddsRow.BackgroundTransparency = 1
			oddsRow.ZIndex = 24
			oddsRow.Parent = oddsCard

			for i, o in ipairs(MonetizationData.CRATE_ODDS_SUMMARY) do
				local pill = Instance.new("TextLabel")
				pill.Size = UDim2.new(0.192, 0, 1, 0)
				pill.Position = UDim2.new((i - 1) * 0.202, 0, 0, 0)
				pill.BackgroundColor3 = Color3.fromRGB(24, 30, 46)
				pill.BorderSizePixel = 0
				pill.Font = Enum.Font.Code
				pill.Text = string.format("%s %d%%", o.Rarity, o.ChancePct)
				pill.TextColor3 = Color3.fromRGB(o.Color[1], o.Color[2], o.Color[3])
				pill.TextSize = 11
				pill.ZIndex = 25
				pill.Parent = oddsRow
				stroke(pill, Color3.fromRGB(o.Color[1], o.Color[2], o.Color[3]), 1)
			end

			-- Buy Keys with Robux (auto-hidden if PolicyService restricts paid random items in player's region!)
			if not restricted then
				local keyRow = Instance.new("Frame")
				keyRow.Size = UDim2.new(1, 0, 0, 66)
				keyRow.BackgroundTransparency = 1
				keyRow.ZIndex = 23
				keyRow.Parent = bodyScroll

				for i, pk in ipairs({ "CrateKey_1", "CrateKey_5" }) do
					local prod = MonetizationData.FindProductByKey(pk)
					if prod then
						local pr = getRobuxPrice("PRODUCT", prod.Key, prod.Id, prod.DefaultRobux)
						local kb = Instance.new("TextButton")
						kb.Size = UDim2.new(0.49, 0, 1, 0)
						kb.Position = UDim2.new((i - 1) * 0.51, 0, 0, 0)
						kb.BackgroundColor3 = if i == 2 then Color3.fromRGB(58, 42, 92) else Color3.fromRGB(28, 38, 62)
						kb.BorderSizePixel = 0
						kb.Font = Enum.Font.GothamBlack
						kb.Text = string.format("%s\n%d R$%s", prod.Name, pr, if prod.Badge then (" • " .. prod.Badge) else "")
						kb.TextColor3 = Color3.fromRGB(255, 232, 138)
						kb.TextSize = 13
						kb.ZIndex = 24
						kb.Parent = keyRow
						stroke(kb, if i == 2 then Color3.fromRGB(198, 118, 255) else Color3.fromRGB(88, 148, 232), 2)
						kb.Activated:Connect(function()
							SoundController.PlayMenuClick(false)
							callbacks.OnPurchaseProduct(prod.Key)
						end)
					end
				end
			else
				local polLbl = Instance.new("TextLabel")
				polLbl.Size = UDim2.new(1, 0, 0, 32)
				polLbl.BackgroundTransparency = 1
				polLbl.Font = Enum.Font.Gotham
				polLbl.Text = "Paid crate keys are disabled in your region. Earn free keys from Tournaments, Daily Streaks & Contracts!"
				polLbl.TextColor3 = Color3.fromRGB(178, 195, 224)
				polLbl.TextSize = 11
				polLbl.ZIndex = 24
				polLbl.Parent = bodyScroll
			end

			if lastCrateResult then
				local rCol = Color3.fromRGB(lastCrateResult.Color[1], lastCrateResult.Color[2], lastCrateResult.Color[3])
				local resCard = Instance.new("Frame")
				resCard.Size = UDim2.new(1, 0, 0, 56)
				resCard.BackgroundColor3 = Color3.fromRGB(24, 30, 46)
				resCard.BorderSizePixel = 0
				resCard.ZIndex = 23
				resCard.Parent = bodyScroll
				stroke(resCard, rCol, 2)

				local rTxt = Instance.new("TextLabel")
				rTxt.Size = UDim2.new(1, -20, 1, 0)
				rTxt.Position = UDim2.fromOffset(10, 0)
				rTxt.BackgroundTransparency = 1
				rTxt.Font = Enum.Font.GothamBlack
				rTxt.Text = string.format(
					"LAST DROP [%s]: %s%s",
					lastCrateResult.Rarity,
					lastCrateResult.Name,
					if lastCrateResult.DuplicateConverted then (" (Duplicate → +" .. formatMoney(lastCrateResult.CashAwarded) .. ")") else ""
				)
				rTxt.TextColor3 = rCol
				rTxt.TextSize = 13
				rTxt.ZIndex = 24
				rTxt.Parent = resCard
			end

		elseif storeSubTab == "CASH" then
			-- Active Boost Timers Banner
			local cashRem = if monState then math.max(0, (monState.CashBoostRemainingSec or 0) - (os.clock() - syncedAtClock)) else 0
			local repRem = if monState then math.max(0, (monState.RepBoostRemainingSec or 0) - (os.clock() - syncedAtClock)) else 0
			if cashRem > 0 or repRem > 0 then
				local bBar = Instance.new("TextLabel")
				bBar.Size = UDim2.new(1, 0, 0, 28)
				bBar.BackgroundColor3 = Color3.fromRGB(24, 52, 40)
				bBar.BorderSizePixel = 0
				bBar.Font = Enum.Font.Code
				bBar.Text = string.format(
					"ACTIVE BOOSTS:  2x CASH [%s]   |   2x XP/REP [%s]",
					if cashRem > 0 then formatClock(cashRem) else "OFF",
					if repRem > 0 then formatClock(repRem) else "OFF"
				)
				bBar.TextColor3 = Color3.fromRGB(122, 255, 178)
				bBar.TextSize = 12
				bBar.ZIndex = 23
				bBar.Parent = bodyScroll
			end

			for _, prod in ipairs(MonetizationData.DEV_PRODUCTS) do
				if prod.Category == "CASH" or prod.Category == "BOOST" then
					local pr = getRobuxPrice("PRODUCT", prod.Key, prod.Id, prod.DefaultRobux)
					local isBoost = (prod.Category == "BOOST")
					local card = Instance.new("Frame")
					card.Size = UDim2.new(1, 0, 0, 62)
					card.BackgroundColor3 = if isBoost then Color3.fromRGB(32, 26, 48) else Color3.fromRGB(22, 28, 44)
					card.BorderSizePixel = 0
					card.ZIndex = 23
					card.Parent = bodyScroll
					stroke(card, if isBoost then Color3.fromRGB(178, 110, 255) else Color3.fromRGB(68, 195, 118), 1.5)

					local nLbl = Instance.new("TextLabel")
					nLbl.Size = UDim2.new(0.68, 0, 0, 22)
					nLbl.Position = UDim2.fromOffset(12, 8)
					nLbl.BackgroundTransparency = 1
					nLbl.Font = Enum.Font.GothamBlack
					nLbl.TextXAlignment = Enum.TextXAlignment.Left
					nLbl.Text = prod.Name .. (if prod.Badge then ("  [" .. prod.Badge .. "]") else "")
					nLbl.TextColor3 = if isBoost then Color3.fromRGB(214, 168, 255) else Color3.fromRGB(128, 248, 172)
					nLbl.TextSize = 13
					nLbl.ZIndex = 24
					nLbl.Parent = card

					local dLbl = Instance.new("TextLabel")
					dLbl.Size = UDim2.new(0.68, 0, 0, 24)
					dLbl.Position = UDim2.fromOffset(12, 32)
					dLbl.BackgroundTransparency = 1
					dLbl.Font = Enum.Font.Gotham
					dLbl.TextXAlignment = Enum.TextXAlignment.Left
					dLbl.Text = prod.Description
					dLbl.TextColor3 = Color3.fromRGB(190, 206, 232)
					dLbl.TextSize = 11
					dLbl.ZIndex = 24
					dLbl.Parent = card

					local pb = Instance.new("TextButton")
					pb.AnchorPoint = Vector2.new(1, 0.5)
					pb.Size = UDim2.new(0.25, 0, 0, 38)
					pb.Position = UDim2.new(1, -10, 0.5, 0)
					pb.BackgroundColor3 = if isBoost then Color3.fromRGB(178, 92, 255) else Color3.fromRGB(52, 198, 108)
					pb.BorderSizePixel = 0
					pb.Font = Enum.Font.GothamBlack
					pb.Text = string.format("%d R$", pr)
					pb.TextColor3 = Color3.fromRGB(14, 18, 24)
					pb.TextSize = 14
					pb.ZIndex = 24
					pb.Parent = card
					pb.Activated:Connect(function()
						SoundController.PlayMenuClick(false)
						callbacks.OnPurchaseProduct(prod.Key)
					end)
				end
			end

		else
			-- All 3 Permanent Gamepasses
			for _, gp in ipairs(MonetizationData.GAMEPASSES) do
				local owned = ownedPasses[gp.Key] == true
				local ac = Color3.fromRGB(gp.AccentColor[1], gp.AccentColor[2], gp.AccentColor[3])
				local pr = getRobuxPrice("GAMEPASS", gp.Key, gp.Id, gp.DefaultRobux)
				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, 0, 0, 88)
				card.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
				card.BorderSizePixel = 0
				card.ZIndex = 23
				card.Parent = bodyScroll
				stroke(card, ac, 2)

				local nLbl = Instance.new("TextLabel")
				nLbl.Size = UDim2.new(0.68, 0, 0, 24)
				nLbl.Position = UDim2.fromOffset(12, 10)
				nLbl.BackgroundTransparency = 1
				nLbl.Font = Enum.Font.GothamBlack
				nLbl.TextXAlignment = Enum.TextXAlignment.Left
				nLbl.Text = gp.Name
				nLbl.TextColor3 = ac
				nLbl.TextSize = 15
				nLbl.ZIndex = 24
				nLbl.Parent = card

				local dLbl = Instance.new("TextLabel")
				dLbl.Size = UDim2.new(0.68, 0, 0, 44)
				dLbl.Position = UDim2.fromOffset(12, 36)
				dLbl.BackgroundTransparency = 1
				dLbl.Font = Enum.Font.Gotham
				dLbl.TextWrapped = true
				dLbl.TextXAlignment = Enum.TextXAlignment.Left
				dLbl.Text = gp.Description
				dLbl.TextColor3 = Color3.fromRGB(205, 218, 240)
				dLbl.TextSize = 11
				dLbl.ZIndex = 24
				dLbl.Parent = card

				local pb = Instance.new("TextButton")
				pb.AnchorPoint = Vector2.new(1, 0.5)
				pb.Size = UDim2.new(0.26, 0, 0, 46)
				pb.Position = UDim2.new(1, -10, 0.5, 0)
				pb.BackgroundColor3 = if owned then Color3.fromRGB(36, 56, 46) else ac
				pb.BorderSizePixel = 0
				pb.Font = Enum.Font.GothamBlack
				pb.Text = if owned then "OWNED ✓" else string.format("BUY %d R$", pr)
				pb.TextColor3 = if owned then Color3.fromRGB(130, 215, 165) else Color3.fromRGB(14, 18, 26)
				pb.TextSize = 14
				pb.ZIndex = 24
				pb.Parent = card
				pb.Activated:Connect(function()
					if not owned then
						SoundController.PlayMenuClick(false)
						callbacks.OnPurchaseGamepass(gp.Key)
					end
				end)
			end
		end
	end

	local function renderRanksModal()
		modalTitle.Text = "GLOBAL DRAG STRIP LEADERBOARDS"
		modalStroke.Color = Color3.fromRGB(82, 182, 255)
		makeSubTabs({
			{ Id = "QuarterET", Label = "1/4 MILE" },
			{ Id = "TrapMPH", Label = "TOP MPH" },
			{ Id = "Wins", Label = "WINS" },
			{ Id = "PvpELO", Label = "PVP ELO" },
		}, rankSubTab, function(id)
			rankSubTab = id :: any
			renderModal()
		end)

		local boards = leaderboardData and leaderboardData.Boards
		local rows = if boards then (boards[rankSubTab] or {}) else {}
		local localUid = Players.LocalPlayer.UserId

		if #rows == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, 0, 0, 80)
			empty.BackgroundTransparency = 1
			empty.Font = Enum.Font.GothamBold
			empty.Text = "No runs recorded yet — hit the strip to claim #1 on the Global Leaderboard!"
			empty.TextColor3 = Color3.fromRGB(178, 198, 228)
			empty.TextSize = 14
			empty.ZIndex = 24
			empty.Parent = bodyScroll
			return
		end

		for _, rowData in ipairs(rows) do
			local isMe = (rowData.UserId == localUid)
			local r = Instance.new("Frame")
			r.Size = UDim2.new(1, 0, 0, 38)
			r.BackgroundColor3 = if isMe then Color3.fromRGB(28, 56, 46) else Color3.fromRGB(20, 26, 40)
			r.BorderSizePixel = 0
			r.ZIndex = 23
			r.Parent = bodyScroll
			stroke(r, if rowData.Rank == 1 then Color3.fromRGB(255, 208, 52) elseif isMe then Color3.fromRGB(82, 238, 148) else Color3.fromRGB(48, 58, 82), 1.5)

			local rankLbl = Instance.new("TextLabel")
			rankLbl.Size = UDim2.fromOffset(52, 38)
			rankLbl.Position = UDim2.fromOffset(8, 0)
			rankLbl.BackgroundTransparency = 1
			rankLbl.Font = Enum.Font.GothamBlack
			rankLbl.TextXAlignment = Enum.TextXAlignment.Left
			rankLbl.Text = "#" .. tostring(rowData.Rank)
			rankLbl.TextColor3 = if rowData.Rank == 1
				then Color3.fromRGB(255, 215, 58)
				elseif rowData.Rank == 2 then Color3.fromRGB(210, 220, 235)
				elseif rowData.Rank == 3 then Color3.fromRGB(224, 152, 86)
				else Color3.fromRGB(152, 174, 206)
			rankLbl.TextSize = 14
			rankLbl.ZIndex = 24
			rankLbl.Parent = r

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0.56, 0, 1, 0)
			nameLbl.Position = UDim2.fromOffset(64, 0)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.Text = tostring(rowData.Name) .. (if isMe then " (YOU)" else "")
			nameLbl.TextColor3 = Color3.fromRGB(242, 246, 255)
			nameLbl.TextSize = 13
			nameLbl.ZIndex = 24
			nameLbl.Parent = r

			local valStr = ""
			if rankSubTab == "QuarterET" then
				valStr = string.format("%.3fs", (rowData.Value or 0) / 1000)
			elseif rankSubTab == "TrapMPH" then
				valStr = string.format("%.1f MPH", (rowData.Value or 0) / 10)
			elseif rankSubTab == "PvpELO" then
				valStr = tostring(rowData.Value or 1000) .. " ELO"
			else
				valStr = tostring(rowData.Value or 0) .. " WINS"
			end

			local valLbl = Instance.new("TextLabel")
			valLbl.AnchorPoint = Vector2.new(1, 0)
			valLbl.Size = UDim2.fromOffset(140, 38)
			valLbl.Position = UDim2.new(1, -12, 0, 0)
			valLbl.BackgroundTransparency = 1
			valLbl.Font = Enum.Font.Code
			valLbl.TextXAlignment = Enum.TextXAlignment.Right
			valLbl.Text = valStr
			valLbl.TextColor3 = Color3.fromRGB(115, 245, 165)
			valLbl.TextSize = 14
			valLbl.ZIndex = 24
			valLbl.Parent = r
		end
	end

	renderModal = function()
		if currentModal == "NONE" then
			backdrop.Visible = false
			return
		end
		backdrop.Visible = true
		local keys = (profile.Monetization and profile.Monetization.CrateKeys) or 0
		modalCurrency.Text = string.format("%s | KEYS: %d", formatMoney(profile.Cash or 0), keys)
		clearGuiChildren(bodyScroll)
		bodyScroll.CanvasPosition = Vector2.new(0, 0)

		if currentModal == "REWARDS" then
			renderRewardsModal()
		elseif currentModal == "SEASON" then
			renderSeasonModal()
		elseif currentModal == "STORE" then
			renderStoreModal()
		elseif currentModal == "RANKS" then
			renderRanksModal()
		end
	end

	-----------------------------------------------------------------
	-- LIVE PLAYTIME PILL TICKER (1 Hz)
	-----------------------------------------------------------------
	local function updateHudWidgets()
		if not hudAllowed or currentModal ~= "NONE" then
			giftPill.Visible = false
			onboardCard.Visible = false
			return
		end

		-- Onboarding Card
		local showOB = (not onboardingDismissed) and retState ~= nil and retState.OnboardingNeeded == true
		onboardCard.Visible = showOB

		-- Playtime Gift Pill
		if retState then
			local elapsed = (retState.SessionElapsedSec or 0) + (os.clock() - syncedAtClock)
			local claimed = retState.PlaytimeClaimed or {}
			local readyGift: any = nil
			local nextGift: any = nil
			for _, g in ipairs(RetentionData.PLAYTIME_GIFTS) do
				if not claimed[g.Id] then
					if elapsed >= g.Seconds then
						readyGift = g
						break
					elseif not nextGift then
						nextGift = g
					end
				end
			end
			if readyGift then
				nextClaimableGiftId = readyGift.Id
				giftPill.Visible = true
				giftPill.BackgroundColor3 = Color3.fromRGB(36, 178, 92)
				giftPillStroke.Color = Color3.fromRGB(145, 255, 185)
				giftPill.TextColor3 = Color3.fromRGB(12, 24, 16)
				giftPill.Text = "CLAIM " .. readyGift.Label .. "!"
			elseif nextGift then
				nextClaimableGiftId = nil
				giftPill.Visible = true
				giftPill.BackgroundColor3 = Color3.fromRGB(20, 28, 44)
				giftPillStroke.Color = Color3.fromRGB(72, 138, 225)
				giftPill.TextColor3 = Color3.fromRGB(145, 220, 255)
				giftPill.Text = "GIFT " .. formatClock(nextGift.Seconds - elapsed)
			else
				nextClaimableGiftId = nil
				giftPill.Visible = false
			end
		else
			giftPill.Visible = false
		end
	end

	giftPill.Activated:Connect(function()
		if nextClaimableGiftId then
			SoundController.PlayCashRegister()
			callbacks.OnClaimPlaytimeGift(nextClaimableGiftId)
		else
			SoundController.PlayMenuClick(false)
			currentModal = "REWARDS"
			rewardsSubTab = "STREAK"
			if callbacks.OnModalChanged then
				callbacks.OnModalChanged(true)
			end
			renderModal()
			updateHudWidgets()
		end
	end)

	task.spawn(function()
		while gui.Parent do
			updateHudWidgets()
			task.wait(1.0)
		end
	end)

	-----------------------------------------------------------------
	-- RESPONSIVE SCALING
	-----------------------------------------------------------------
	local function applyLayout(st: InputResponsive.LayoutState)
		local sw = st.SafeSize.X
		local sh = st.SafeSize.Y
		local s = math.min(1, (sw - 20) / 740, (sh - 20) / 468)
		modalScale.Scale = math.max(0.45, s)
		local ps = math.min(1, (sw - 20) / 420, (sh - 20) / 265)
		popupScale.Scale = math.max(0.55, ps)

		if st.IsPortrait or sw < 560 then
			onboardCard.Size = UDim2.fromOffset(math.min(350, sw - 16), 86)
			onboardCard.Position = UDim2.new(0.5, 0, 1, -58)
		else
			onboardCard.Size = UDim2.fromOffset(396, 82)
			onboardCard.Position = UDim2.new(0.5, 0, 1, -12)
		end
	end
	applyLayout(InputResponsive.GetState())
	InputResponsive.OnChanged(applyLayout)

	-----------------------------------------------------------------
	-- PUBLIC API
	-----------------------------------------------------------------
	local api = {}

	function api.UpdateState(newProfile: any, newRetState: any?, newMonState: any?)
		if newProfile then
			profile = newProfile
		end
		if newRetState then
			retState = newRetState
			syncedAtClock = os.clock()
		end
		if newMonState then
			monState = newMonState
			syncedAtClock = os.clock()
		end
		updateHudWidgets()
		if currentModal ~= "NONE" then
			renderModal()
		end
	end

	function api.SetLeaderboards(data: any)
		leaderboardData = data
		if currentModal == "RANKS" then
			renderModal()
		end
	end

	function api.OpenModal(modal: LiveOpsModal, subTab: string?)
		currentModal = modal
		if modal == "REWARDS" and subTab then
			rewardsSubTab = subTab :: any
		elseif modal == "STORE" and subTab then
			storeSubTab = subTab :: any
		elseif modal == "RANKS" then
			if subTab then
				rankSubTab = subTab :: any
			end
			callbacks.OnRequestLeaderboards()
		end
		if callbacks.OnModalChanged then
			callbacks.OnModalChanged(modal ~= "NONE")
		end
		renderModal()
		updateHudWidgets()
	end

	function api.CloseModal()
		closeModal()
		updateHudWidgets()
	end

	function api.IsOpen(): boolean
		return currentModal ~= "NONE" or popupBackdrop.Visible
	end

	function api.HandleBack(): boolean
		if popupBackdrop.Visible then
			popupBackdrop.Visible = false
			return true
		end
		if currentModal ~= "NONE" then
			closeModal()
			updateHudWidgets()
			return true
		end
		return false
	end

	function api.SetHudVisible(visible: boolean)
		hudAllowed = visible
		updateHudWidgets()
	end

	function api.ShowAnnouncement(data: any)
		if type(data) ~= "table" then
			return
		end
		showTicker(tostring(data.Title or "SERVER NEWS"), tostring(data.Detail or ""), data.Accent)
	end

	function api.ShowCrateResult(item: any)
		isSpinningCrate = false
		lastCrateResult = item
		if currentModal == "STORE" then
			renderModal()
		end

		clearGuiChildren(popupContent)
		local rCol = Color3.fromRGB(item.Color[1], item.Color[2], item.Color[3])
		popupStroke.Color = rCol

		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, -24, 0, 28)
		t.Position = UDim2.fromOffset(12, 14)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBlack
		t.Text = string.format("CRATE UNBOXED — %s!", item.Rarity)
		t.TextColor3 = rCol
		t.TextSize = 18
		t.ZIndex = 38
		t.Parent = popupContent

		if item.CarId then
			addMiniCarPreview(popupContent, item.CarId, UDim2.new(0.5, -92, 0, 50), UDim2.fromOffset(184, 96))
		end

		local nm = Instance.new("TextLabel")
		nm.Size = UDim2.new(1, -24, 0, 44)
		nm.Position = UDim2.fromOffset(12, if item.CarId then 154 else 82)
		nm.BackgroundTransparency = 1
		nm.Font = Enum.Font.GothamBlack
		nm.TextWrapped = true
		nm.Text = item.Name
			.. (if item.DuplicateConverted then ("\nDuplicate Converted: +" .. formatMoney(item.CashAwarded)) else "")
		nm.TextColor3 = Color3.fromRGB(245, 248, 255)
		nm.TextSize = 16
		nm.ZIndex = 38
		nm.Parent = popupContent

		local okBtn = Instance.new("TextButton")
		okBtn.AnchorPoint = Vector2.new(0.5, 1)
		okBtn.Size = UDim2.fromOffset(180, 40)
		okBtn.Position = UDim2.new(0.5, 0, 1, -16)
		okBtn.BackgroundColor3 = rCol
		okBtn.BorderSizePixel = 0
		okBtn.Font = Enum.Font.GothamBlack
		okBtn.Text = "AWESOME!"
		okBtn.TextColor3 = Color3.fromRGB(14, 16, 22)
		okBtn.TextSize = 14
		okBtn.ZIndex = 38
		okBtn.Parent = popupContent
		okBtn.Activated:Connect(function()
			popupBackdrop.Visible = false
		end)

		popupBackdrop.Visible = true
	end

	-- Contextual "Short on Cash?" prompt right inside Dealership / Parts Store!
	function api.ShowShortOnCash(itemName: string, price: number, currentCash: number)
		local shortfall = math.max(1000, price - currentCash)
		local pack = MonetizationData.RecommendCashPack(shortfall)
		if not pack then
			return
		end
		local robux = getRobuxPrice("PRODUCT", pack.Key, pack.Id, pack.DefaultRobux)

		clearGuiChildren(popupContent)
		popupStroke.Color = Color3.fromRGB(255, 198, 48)

		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, -24, 0, 28)
		t.Position = UDim2.fromOffset(12, 16)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBlack
		t.Text = "SHORT ON CASH?"
		t.TextColor3 = Color3.fromRGB(255, 218, 82)
		t.TextSize = 20
		t.ZIndex = 38
		t.Parent = popupContent

		local d = Instance.new("TextLabel")
		d.Size = UDim2.new(1, -32, 0, 74)
		d.Position = UDim2.fromOffset(16, 52)
		d.BackgroundTransparency = 1
		d.Font = Enum.Font.Gotham
		d.TextWrapped = true
		d.Text = string.format(
			"You need %s more for %s.\nGrab the %s (+%s) instantly — or keep racing to earn it free!",
			formatMoney(shortfall),
			itemName,
			pack.Name,
			formatMoney(pack.Reward.Cash)
		)
		d.TextColor3 = Color3.fromRGB(224, 234, 248)
		d.TextSize = 13
		d.ZIndex = 38
		d.Parent = popupContent

		local buyB = Instance.new("TextButton")
		buyB.Size = UDim2.fromOffset(196, 44)
		buyB.Position = UDim2.new(0.5, -198, 1, -64)
		buyB.BackgroundColor3 = Color3.fromRGB(52, 208, 112)
		buyB.BorderSizePixel = 0
		buyB.Font = Enum.Font.GothamBlack
		buyB.Text = string.format("GET %s (%d R$)", formatMoney(pack.Reward.Cash), robux)
		buyB.TextColor3 = Color3.fromRGB(10, 24, 14)
		buyB.TextSize = 12
		buyB.ZIndex = 38
		buyB.Parent = popupContent
		buyB.Activated:Connect(function()
			popupBackdrop.Visible = false
			SoundController.PlayMenuClick(false)
			callbacks.OnPurchaseProduct(pack.Key)
		end)

		local laterB = Instance.new("TextButton")
		laterB.Size = UDim2.fromOffset(164, 44)
		laterB.Position = UDim2.new(0.5, 16, 1, -64)
		laterB.BackgroundColor3 = Color3.fromRGB(48, 56, 78)
		laterB.BorderSizePixel = 0
		laterB.Font = Enum.Font.GothamBlack
		laterB.Text = "KEEP RACING"
		laterB.TextColor3 = Color3.fromRGB(235, 242, 255)
		laterB.TextSize = 12
		laterB.ZIndex = 38
		laterB.Parent = popupContent
		laterB.Activated:Connect(function()
			popupBackdrop.Visible = false
		end)

		popupBackdrop.Visible = true
	end

	-- Post-Test-Drive Contextual Offer Popup!
	function api.ShowTestDriveOffer(carId: string)
		local car = GameConfig.FindCarById(carId)
		if not car then
			return
		end
		clearGuiChildren(popupContent)
		popupStroke.Color = Color3.fromRGB(78, 212, 255)

		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, -24, 0, 26)
		t.Position = UDim2.fromOffset(12, 12)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBlack
		t.Text = "LOVED THE " .. string.upper(car.Name) .. "?"
		t.TextColor3 = Color3.fromRGB(128, 224, 255)
		t.TextSize = 16
		t.ZIndex = 38
		t.Parent = popupContent

		addMiniCarPreview(popupContent, carId, UDim2.new(0.5, -94, 0, 44), UDim2.fromOffset(188, 92))

		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.new(1, -24, 0, 32)
		sub.Position = UDim2.fromOffset(12, 144)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.Code
		sub.Text = string.format("[%s] %d HP • %d LBS • %s", car.Class, car.BaseHP, car.BaseWeight, car.Drivetrain or "RWD")
		sub.TextColor3 = Color3.fromRGB(235, 244, 255)
		sub.TextSize = 12
		sub.ZIndex = 38
		sub.Parent = popupContent

		local actBtn = Instance.new("TextButton")
		actBtn.Size = UDim2.fromOffset(196, 42)
		actBtn.Position = UDim2.new(0.5, -198, 1, -58)
		actBtn.BackgroundColor3 = Color3.fromRGB(245, 178, 42)
		actBtn.BorderSizePixel = 0
		actBtn.Font = Enum.Font.GothamBlack
		actBtn.TextColor3 = Color3.fromRGB(18, 16, 10)
		actBtn.TextSize = 12
		actBtn.ZIndex = 38
		actBtn.Parent = popupContent

		if car.SpecialSource == "STARTER_PACK" then
			actBtn.Text = "OPEN STARTER PACK"
			actBtn.Activated:Connect(function()
				popupBackdrop.Visible = false
				api.OpenModal("STORE", "FEATURED")
			end)
		elseif car.SpecialSource == "CRATE_LEGENDARY" or car.SpecialSource == "CRATE_MYTHIC" then
			actBtn.Text = "OPEN MYSTERY CRATES"
			actBtn.Activated:Connect(function()
				popupBackdrop.Visible = false
				api.OpenModal("STORE", "CRATES")
			end)
		elseif car.SpecialSource == "SEASON_PASS" then
			actBtn.Text = "VIEW SEASON PASS"
			actBtn.Activated:Connect(function()
				popupBackdrop.Visible = false
				api.OpenModal("SEASON")
			end)
		elseif car.BossExclusive then
			actBtn.Text = "WIN IN STORY MODE!"
			actBtn.Activated:Connect(function()
				popupBackdrop.Visible = false
			end)
		else
			actBtn.Text = "BUY FOR " .. formatMoney(car.Price or 0)
			actBtn.Activated:Connect(function()
				popupBackdrop.Visible = false
				callbacks.OnBuyCarFromOffer(carId)
			end)
		end

		local closeOffer = Instance.new("TextButton")
		closeOffer.Size = UDim2.fromOffset(164, 42)
		closeOffer.Position = UDim2.new(0.5, 16, 1, -58)
		closeOffer.BackgroundColor3 = Color3.fromRGB(48, 56, 78)
		closeOffer.BorderSizePixel = 0
		closeOffer.Font = Enum.Font.GothamBlack
		closeOffer.Text = "NOT NOW"
		closeOffer.TextColor3 = Color3.fromRGB(235, 242, 255)
		closeOffer.TextSize = 12
		closeOffer.ZIndex = 38
		closeOffer.Parent = popupContent
		closeOffer.Activated:Connect(function()
			popupBackdrop.Visible = false
		end)

		popupBackdrop.Visible = true
	end

	return api
end

return LiveOpsUI
