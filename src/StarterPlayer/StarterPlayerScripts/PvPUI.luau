--!strict
-- PvPUI.luau
-- Pure 2D Pixel-Art Online PvP Hub (DisplayOrder = 22):
--   • QUICK PLAY tab: Wager/Track/Distance/Trans selectors, live matchmaking queue, Solo/Studio Practice Rival fallback
--   • FRIENDS tab: In-Server Friends (instant Challenge), Other-Server Friends (Join Server), Online Roblox Friends (Invite), Offline Friends
--   • SERVER LOBBY tab: All players in current server with car class/HP/ELO & Challenge button
--   • Global Incoming Challenge Banner overlay (visible across Menu/Garage/Shop when not actively racing)

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local InputResponsive = require(script.Parent:WaitForChild("InputResponsive"))
local SoundController = require(script.Parent:WaitForChild("SoundController"))

local PvPData = GameConfig.PVP

local PvPUI = {}

export type PvPTab = "QUICK_PLAY" | "FRIENDS" | "LOBBY" | "SPECTATE" | "TOURNEY"

export type PvPCallbacks = {
	OnBack: () -> (),
	OnRefreshLobby: () -> (),
	OnJoinQueue: (opts: { TrackId: string, DistanceName: string, Wager: number, IsAuto: boolean }) -> (),
	OnLeaveQueue: () -> (),
	OnStartPracticeMatch: (opts: { TrackId: string, DistanceName: string, IsAuto: boolean }) -> (),
	OnSendChallenge: (targetUserId: number, opts: { TrackId: string, DistanceName: string, Wager: number, IsAuto: boolean }) -> (),
	OnRespondChallenge: (challengeId: string, accept: boolean, isAuto: boolean) -> (),
	OnCancelChallenge: (challengeId: string) -> (),
	OnJoinFriendServer: (placeId: number, gameId: string) -> (),
	OnOpenLeaderboard: (() -> ())?,
	OnRefreshSpectate: (() -> ())?,
	OnJoinSpectate: ((matchId: string) -> ())?,
	OnTourneyAction: ((action: string, opts: any?) -> ())?,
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

local function rgb(arr: { number }?, fallback: Color3): Color3
	if arr and #arr >= 3 then
		return Color3.fromRGB(arr[1], arr[2], arr[3])
	end
	return fallback
end

local function clearChildren(parent: Instance)
	for _, ch in ipairs(parent:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

function PvPUI.Create(playerGui: PlayerGui, callbacks: PvPCallbacks)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PixelPvPUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 22
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = true -- Keep enabled so Global Incoming Challenge Banner can show anytime!
	gui.Parent = playerGui

	local safeRoot = InputResponsive.CreateSafeRoot(gui)

	local hubVisible = false
	local bannerAllowed = true
	local activeTab: PvPTab = "QUICK_PLAY"
	local lobbyState: any = nil
	local selectedTrackId = "ANY"
	local selectedDistance = "1/4 Mile"
	local selectedWager = 0
	local isAutoTrans = false
	local queueState: any = { InQueue = false, ElapsedSec = 0, QueueCount = 0, OnlineCount = 1, RatingWindow = 120, CanPracticeFallback = false }
	local activeBannerChallenge: any = nil
	local bannerExpiresAt = 0

	-----------------------------------------------------------------
	-- 1. GLOBAL INCOMING CHALLENGE BANNER (TOP-CENTER OVERLAY)
	-----------------------------------------------------------------
	local chalBanner = Instance.new("Frame")
	chalBanner.Name = "IncomingChallengeBanner"
	chalBanner.AnchorPoint = Vector2.new(0.5, 0)
	chalBanner.Position = UDim2.new(0.5, 0, 0, 56)
	chalBanner.Size = UDim2.fromOffset(470, 86)
	chalBanner.BackgroundColor3 = Color3.fromRGB(16, 22, 38)
	chalBanner.BorderSizePixel = 0
	chalBanner.Visible = false
	chalBanner.ZIndex = 40
	chalBanner.Parent = safeRoot
	stroke(chalBanner, Color3.fromRGB(82, 186, 255), 2.5)

	local chalAccent = Instance.new("Frame")
	chalAccent.Size = UDim2.new(1, 0, 0, 4)
	chalAccent.BackgroundColor3 = Color3.fromRGB(82, 186, 255)
	chalAccent.BorderSizePixel = 0
	chalAccent.ZIndex = 41
	chalAccent.Parent = chalBanner

	local chalTitle = Instance.new("TextLabel")
	chalTitle.Size = UDim2.new(1, -172, 0, 24)
	chalTitle.Position = UDim2.fromOffset(12, 10)
	chalTitle.BackgroundTransparency = 1
	chalTitle.Font = Enum.Font.GothamBlack
	chalTitle.TextXAlignment = Enum.TextXAlignment.Left
	chalTitle.TextTruncate = Enum.TextTruncate.AtEnd
	chalTitle.Text = "PVP CHALLENGE!"
	chalTitle.TextColor3 = Color3.fromRGB(115, 220, 255)
	chalTitle.TextSize = 14
	chalTitle.ZIndex = 41
	chalTitle.Parent = chalBanner

	local chalDetail = Instance.new("TextLabel")
	chalDetail.Size = UDim2.new(1, -172, 0, 38)
	chalDetail.Position = UDim2.fromOffset(12, 34)
	chalDetail.BackgroundTransparency = 1
	chalDetail.Font = Enum.Font.Code
	chalDetail.TextXAlignment = Enum.TextXAlignment.Left
	chalDetail.TextYAlignment = Enum.TextYAlignment.Top
	chalDetail.TextWrapped = true
	chalDetail.Text = ""
	chalDetail.TextColor3 = Color3.fromRGB(230, 238, 252)
	chalDetail.TextSize = 12
	chalDetail.ZIndex = 41
	chalDetail.Parent = chalBanner

	local chalAcceptBtn = Instance.new("TextButton")
	chalAcceptBtn.Name = "AcceptChallengeBtn"
	chalAcceptBtn.AnchorPoint = Vector2.new(1, 0)
	chalAcceptBtn.Position = UDim2.new(1, -88, 0, 14)
	chalAcceptBtn.Size = UDim2.fromOffset(76, 56)
	chalAcceptBtn.BackgroundColor3 = Color3.fromRGB(36, 178, 92)
	chalAcceptBtn.BorderSizePixel = 0
	chalAcceptBtn.Font = Enum.Font.GothamBlack
	chalAcceptBtn.Text = "RACE!"
	chalAcceptBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	chalAcceptBtn.TextSize = 14
	chalAcceptBtn.ZIndex = 42
	chalAcceptBtn.Parent = chalBanner
	stroke(chalAcceptBtn, Color3.fromRGB(110, 245, 160), 1.5)

	local chalDeclineBtn = Instance.new("TextButton")
	chalDeclineBtn.Name = "DeclineChallengeBtn"
	chalDeclineBtn.AnchorPoint = Vector2.new(1, 0)
	chalDeclineBtn.Position = UDim2.new(1, -8, 0, 14)
	chalDeclineBtn.Size = UDim2.fromOffset(72, 56)
	chalDeclineBtn.BackgroundColor3 = Color3.fromRGB(168, 46, 58)
	chalDeclineBtn.BorderSizePixel = 0
	chalDeclineBtn.Font = Enum.Font.GothamBlack
	chalDeclineBtn.Text = "NO"
	chalDeclineBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	chalDeclineBtn.TextSize = 14
	chalDeclineBtn.ZIndex = 42
	chalDeclineBtn.Parent = chalBanner
	stroke(chalDeclineBtn, Color3.fromRGB(245, 112, 120), 1.5)

	chalAcceptBtn.Activated:Connect(function()
		if activeBannerChallenge then
			local cid = activeBannerChallenge.Id
			activeBannerChallenge = nil
			chalBanner.Visible = false
			SoundController.PlayMenuClick(false)
			callbacks.OnRespondChallenge(cid, true, isAutoTrans)
		end
	end)

	chalDeclineBtn.Activated:Connect(function()
		if activeBannerChallenge then
			local cid = activeBannerChallenge.Id
			activeBannerChallenge = nil
			chalBanner.Visible = false
			SoundController.PlayMenuClick(true)
			callbacks.OnRespondChallenge(cid, false, isAutoTrans)
		end
	end)

	-----------------------------------------------------------------
	-- 2. MAIN PVP HUB PANEL
	-----------------------------------------------------------------
	local backdrop = Instance.new("Frame")
	backdrop.Name = "PvPHubBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(8, 11, 20)
	backdrop.BackgroundTransparency = 0.24
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 10
	backdrop.Parent = gui

	local hub = Instance.new("Frame")
	hub.Name = "PvPHubPanel"
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.52)
	hub.Size = UDim2.fromOffset(760, 520)
	hub.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
	hub.BorderSizePixel = 0
	hub.Visible = false
	hub.ZIndex = 12
	hub.Parent = safeRoot
	stroke(hub, Color3.fromRGB(72, 148, 242), 3)

	-- Header Strip
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = Color3.fromRGB(20, 26, 44)
	header.BorderSizePixel = 0
	header.ZIndex = 13
	header.Parent = hub

	local headerBar = Instance.new("Frame")
	headerBar.Size = UDim2.new(1, 0, 0, 4)
	headerBar.BackgroundColor3 = Color3.fromRGB(64, 152, 255)
	headerBar.BorderSizePixel = 0
	headerBar.ZIndex = 14
	headerBar.Parent = header

	local backBtn = Instance.new("TextButton")
	backBtn.Name = "PvPBackBtn"
	backBtn.Position = UDim2.fromOffset(10, 12)
	backBtn.Size = UDim2.fromOffset(82, 34)
	backBtn.BackgroundColor3 = Color3.fromRGB(36, 44, 66)
	backBtn.BorderSizePixel = 0
	backBtn.Font = Enum.Font.GothamBlack
	backBtn.Text = "◀ BACK"
	backBtn.TextColor3 = Color3.fromRGB(235, 242, 255)
	backBtn.TextSize = 12
	backBtn.Selectable = true
	backBtn.ZIndex = 15
	backBtn.Parent = header
	stroke(backBtn, Color3.fromRGB(92, 114, 156), 1.5)
	backBtn.Activated:Connect(function()
		SoundController.PlayMenuClick(true)
		callbacks.OnBack()
	end)

	local hubTitle = Instance.new("TextLabel")
	hubTitle.Size = UDim2.new(0.42, 0, 0, 26)
	hubTitle.Position = UDim2.fromOffset(104, 8)
	hubTitle.BackgroundTransparency = 1
	hubTitle.Font = Enum.Font.Arcade
	hubTitle.TextXAlignment = Enum.TextXAlignment.Left
	hubTitle.Text = "ONLINE PVP"
	hubTitle.TextColor3 = Color3.fromRGB(96, 206, 255)
	hubTitle.TextSize = 20
	hubTitle.ZIndex = 14
	hubTitle.Parent = header

	local hubSub = Instance.new("TextLabel")
	hubSub.Size = UDim2.new(0.55, 0, 0, 16)
	hubSub.Position = UDim2.fromOffset(104, 34)
	hubSub.BackgroundTransparency = 1
	hubSub.Font = Enum.Font.Code
	hubSub.TextXAlignment = Enum.TextXAlignment.Left
	hubSub.TextTruncate = Enum.TextTruncate.AtEnd
	hubSub.Text = "1000 ELO • ASPHALT CONTENDER • W:0 L:0"
	hubSub.TextColor3 = Color3.fromRGB(190, 212, 244)
	hubSub.TextSize = 11
	hubSub.ZIndex = 14
	hubSub.Parent = header

	local ranksBtn = Instance.new("TextButton")
	ranksBtn.Name = "PvPRanksBtn"
	ranksBtn.AnchorPoint = Vector2.new(1, 0)
	ranksBtn.Position = UDim2.new(1, -10, 0, 12)
	ranksBtn.Size = UDim2.fromOffset(96, 34)
	ranksBtn.BackgroundColor3 = Color3.fromRGB(48, 108, 205)
	ranksBtn.BorderSizePixel = 0
	ranksBtn.Font = Enum.Font.GothamBlack
	ranksBtn.Text = "ELO RANKS"
	ranksBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	ranksBtn.TextSize = 11
	ranksBtn.Selectable = true
	ranksBtn.ZIndex = 15
	ranksBtn.Parent = header
	stroke(ranksBtn, Color3.fromRGB(110, 185, 255), 1.5)
	ranksBtn.Activated:Connect(function()
		SoundController.PlayMenuClick(false)
		if callbacks.OnOpenLeaderboard then
			callbacks.OnOpenLeaderboard()
		end
	end)

	-- Tab Bar (QUICK PLAY | FRIENDS | SERVER LOBBY)
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Position = UDim2.fromOffset(10, 62)
	tabBar.Size = UDim2.new(1, -20, 0, 36)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 13
	tabBar.Parent = hub

	local tabButtons: { [PvPTab]: TextButton } = {}
	local tabDefs: { { Id: PvPTab, Label: string } } = {
		{ Id = "QUICK_PLAY", Label = "QUICK PLAY" },
		{ Id = "FRIENDS", Label = "FRIENDS" },
		{ Id = "LOBBY", Label = "LOBBY" },
		{ Id = "SPECTATE", Label = "SPECTATE" },
		{ Id = "TOURNEY", Label = "TOURNEY" },
	}
	local activeMatchesList: { any } = {}
	local activeTourneyState: any = nil
	local selectedTourneySize = 4
	local selectedTourneyBuyIn = 0
	local renderBody: () -> ()

	for i, td in ipairs(tabDefs) do
		local tb = Instance.new("TextButton")
		tb.Name = "Tab_" .. td.Id
		tb.Size = UDim2.new(0.192, 0, 1, 0)
		tb.Position = UDim2.new((i - 1) * 0.202, 0, 0, 0)
		tb.BackgroundColor3 = Color3.fromRGB(24, 32, 50)
		tb.BorderSizePixel = 0
		tb.Font = Enum.Font.GothamBlack
		tb.Text = td.Label
		tb.TextColor3 = Color3.fromRGB(190, 205, 232)
		tb.TextSize = 11
		tb.Selectable = true
		tb.ZIndex = 14
		tb.Parent = tabBar
		stroke(tb, Color3.fromRGB(64, 84, 122), 1.5)
		tabButtons[td.Id] = tb

		tb.Activated:Connect(function()
			SoundController.PlayMenuClick(false)
			activeTab = td.Id
			if td.Id == "SPECTATE" and callbacks.OnRefreshSpectate then
				callbacks.OnRefreshSpectate()
			elseif td.Id == "TOURNEY" and callbacks.OnTourneyAction then
				callbacks.OnTourneyAction("GET_STATE", nil)
			else
				callbacks.OnRefreshLobby()
			end
			renderBody()
		end)
	end

	-- Scrollable Body Area
	local bodyScroll = Instance.new("ScrollingFrame")
	bodyScroll.Name = "BodyScroll"
	bodyScroll.Position = UDim2.fromOffset(10, 106)
	bodyScroll.Size = UDim2.new(1, -20, 1, -148)
	bodyScroll.BackgroundColor3 = Color3.fromRGB(10, 13, 22)
	bodyScroll.BorderSizePixel = 0
	bodyScroll.ScrollBarThickness = 6
	bodyScroll.ScrollBarImageColor3 = Color3.fromRGB(92, 160, 245)
	bodyScroll.CanvasSize = UDim2.fromOffset(0, 0)
	bodyScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	bodyScroll.ZIndex = 13
	bodyScroll.Parent = hub
	stroke(bodyScroll, Color3.fromRGB(42, 54, 80), 1.5)

	local bodyPad = Instance.new("UIPadding")
	bodyPad.PaddingTop = UDim.new(0, 10)
	bodyPad.PaddingBottom = UDim.new(0, 12)
	bodyPad.PaddingLeft = UDim.new(0, 10)
	bodyPad.PaddingRight = UDim.new(0, 10)
	bodyPad.Parent = bodyScroll

	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.Padding = UDim.new(0, 8)
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Parent = bodyScroll

	-- Footer Status & Toast Bar
	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 10, 1, -8)
	footer.Size = UDim2.new(1, -20, 0, 28)
	footer.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
	footer.BorderSizePixel = 0
	footer.ZIndex = 13
	footer.Parent = hub
	stroke(footer, Color3.fromRGB(48, 62, 92), 1)

	local footerLbl = Instance.new("TextLabel")
	footerLbl.Size = UDim2.new(1, -16, 1, 0)
	footerLbl.Position = UDim2.fromOffset(8, 0)
	footerLbl.BackgroundTransparency = 1
	footerLbl.Font = Enum.Font.Code
	footerLbl.TextXAlignment = Enum.TextXAlignment.Left
	footerLbl.TextTruncate = Enum.TextTruncate.AtEnd
	footerLbl.Text = "ONLINE PVP READY • CHOOSE QUICK PLAY OR CHALLENGE A FRIEND"
	footerLbl.TextColor3 = Color3.fromRGB(165, 205, 245)
	footerLbl.TextSize = 11
	footerLbl.ZIndex = 14
	footerLbl.Parent = footer

	local toastToken = 0
	local function showToast(msg: string, isError: boolean?)
		toastToken += 1
		local tok = toastToken
		footerLbl.Text = msg
		footerLbl.TextColor3 = if isError then Color3.fromRGB(255, 110, 120) else Color3.fromRGB(108, 245, 162)
		task.delay(3.5, function()
			if toastToken == tok then
				footerLbl.TextColor3 = Color3.fromRGB(165, 205, 245)
			end
		end)
	end

	-----------------------------------------------------------------
	-- UI BUILDER HELPERS
	-----------------------------------------------------------------
	local function makeSectionHeader(text: string, order: number, color: Color3?)
		local lbl = Instance.new("TextLabel")
		lbl.LayoutOrder = order
		lbl.Size = UDim2.new(1, 0, 0, 22)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = text
		lbl.TextColor3 = color or Color3.fromRGB(125, 198, 255)
		lbl.TextSize = 12
		lbl.ZIndex = 14
		lbl.Parent = bodyScroll
	end

	local function buildMatchSettingsCard(order: number, showAnyTrack: boolean)
		local card = Instance.new("Frame")
		card.Name = "MatchSettingsCard"
		card.LayoutOrder = order
		card.Size = UDim2.new(1, 0, 0, 148)
		card.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
		card.BorderSizePixel = 0
		card.ZIndex = 14
		card.Parent = bodyScroll
		stroke(card, Color3.fromRGB(54, 72, 108), 1.5)

		-- Row 1: Track + Distance + Trans
		local r1 = Instance.new("Frame")
		r1.Position = UDim2.fromOffset(8, 8)
		r1.Size = UDim2.new(1, -16, 0, 32)
		r1.BackgroundTransparency = 1
		r1.ZIndex = 15
		r1.Parent = card

		local trackOptions: { { Id: string, Label: string } } = {}
		if showAnyTrack then
			table.insert(trackOptions, { Id = "ANY", Label = "ANY TRACK" })
		end
		for _, trk in ipairs(GameConfig.TRACKS) do
			table.insert(trackOptions, { Id = trk.Id, Label = trk.ShortName or trk.Name })
		end
		if not showAnyTrack and selectedTrackId == "ANY" then
			selectedTrackId = "pro_dragway"
		end

		local curTrackLabel = "ANY TRACK"
		local curTrackIdx = 1
		for idx, opt in ipairs(trackOptions) do
			if opt.Id == selectedTrackId then
				curTrackLabel = opt.Label
				curTrackIdx = idx
				break
			end
		end

		local trackBtn = Instance.new("TextButton")
		trackBtn.Size = UDim2.new(0.42, 0, 1, 0)
		trackBtn.Position = UDim2.fromScale(0, 0)
		trackBtn.BackgroundColor3 = Color3.fromRGB(28, 38, 60)
		trackBtn.BorderSizePixel = 0
		trackBtn.Font = Enum.Font.GothamBold
		trackBtn.Text = "TRACK: " .. curTrackLabel
		trackBtn.TextColor3 = Color3.fromRGB(235, 242, 255)
		trackBtn.TextSize = 11
		trackBtn.TextTruncate = Enum.TextTruncate.AtEnd
		trackBtn.ZIndex = 16
		trackBtn.Parent = r1
		stroke(trackBtn, Color3.fromRGB(76, 108, 162), 1.5)
		trackBtn.Activated:Connect(function()
			SoundController.PlayMenuClick(false)
			local nextIdx = (curTrackIdx % #trackOptions) + 1
			selectedTrackId = trackOptions[nextIdx].Id
			if selectedTrackId ~= "ANY" and selectedDistance ~= "ANY" and not GameConfig.TrackSupportsDistance(selectedTrackId, selectedDistance) then
				selectedDistance = GameConfig.GetTrackDefaultDistance(selectedTrackId)
			end
			renderBody()
		end)

		local distOptions: { string } = {}
		if selectedTrackId == "ANY" then
			for _, d in ipairs(PvPData.DISTANCES) do
				table.insert(distOptions, d)
			end
		else
			local trkObj = GameConfig.GetTrackById(selectedTrackId)
			for _, d in ipairs(trkObj.Distances) do
				table.insert(distOptions, d)
			end
		end
		if not showAnyTrack and selectedDistance == "ANY" then
			selectedDistance = distOptions[1] or "1/4 Mile"
		end
		local curDistIdx = 1
		local foundDist = false
		for idx, d in ipairs(distOptions) do
			if d == selectedDistance then
				curDistIdx = idx
				foundDist = true
				break
			end
		end
		if not foundDist and #distOptions > 0 then
			selectedDistance = distOptions[1]
			curDistIdx = 1
		end

		local distBtn = Instance.new("TextButton")
		distBtn.Size = UDim2.new(0.30, 0, 1, 0)
		distBtn.Position = UDim2.new(0.435, 0, 0, 0)
		distBtn.BackgroundColor3 = Color3.fromRGB(28, 38, 60)
		distBtn.BorderSizePixel = 0
		distBtn.Font = Enum.Font.GothamBold
		distBtn.Text = "DIST: " .. string.upper(selectedDistance)
		distBtn.TextColor3 = Color3.fromRGB(255, 224, 102)
		distBtn.TextSize = 11
		distBtn.ZIndex = 16
		distBtn.Parent = r1
		stroke(distBtn, Color3.fromRGB(98, 114, 152), 1.5)
		distBtn.Activated:Connect(function()
			SoundController.PlayMenuClick(false)
			local nextIdx = (curDistIdx % #distOptions) + 1
			selectedDistance = distOptions[nextIdx]
			renderBody()
		end)

		local transBtn = Instance.new("TextButton")
		transBtn.Size = UDim2.new(0.25, 0, 1, 0)
		transBtn.Position = UDim2.new(0.75, 0, 0, 0)
		transBtn.BackgroundColor3 = if isAutoTrans then Color3.fromRGB(48, 110, 196) else Color3.fromRGB(186, 98, 28)
		transBtn.BorderSizePixel = 0
		transBtn.Font = Enum.Font.GothamBlack
		transBtn.Text = if isAutoTrans then "AUTO" else "MANUAL"
		transBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		transBtn.TextSize = 11
		transBtn.ZIndex = 16
		transBtn.Parent = r1
		stroke(transBtn, Color3.fromRGB(16, 20, 32), 1.5)
		transBtn.Activated:Connect(function()
			SoundController.PlayMenuClick(false)
			isAutoTrans = not isAutoTrans
			renderBody()
		end)

		-- Row 2: Wager Tier Header
		local wLbl = Instance.new("TextLabel")
		wLbl.Position = UDim2.fromOffset(10, 48)
		wLbl.Size = UDim2.new(1, -20, 0, 18)
		wLbl.BackgroundTransparency = 1
		wLbl.Font = Enum.Font.Code
		wLbl.TextXAlignment = Enum.TextXAlignment.Left
		wLbl.Text = if selectedWager > 0
			then string.format("ESCROWED CASH WAGER: %s EACH (WINNER TAKES %s POT!)", formatMoney(selectedWager), formatMoney(selectedWager * 2))
			else "CASH WAGER: FREE FRIENDLY RACE (BASE PURSE + ELO STILL AWARDED)"
		wLbl.TextColor3 = if selectedWager > 0 then Color3.fromRGB(108, 245, 152) else Color3.fromRGB(178, 200, 232)
		wLbl.TextSize = 11
		wLbl.ZIndex = 15
		wLbl.Parent = card

		-- Row 3: Wager Preset Buttons
		local wagerRow = Instance.new("Frame")
		wagerRow.Position = UDim2.fromOffset(8, 70)
		wagerRow.Size = UDim2.new(1, -16, 0, 32)
		wagerRow.BackgroundTransparency = 1
		wagerRow.ZIndex = 15
		wagerRow.Parent = card

		local myCash = (lobbyState and lobbyState.MyPvP and lobbyState.MyPvP.Cash) or 0
		local wCount = #PvPData.WAGER_PRESETS
		local wSlot = 1 / wCount
		for idx, amt in ipairs(PvPData.WAGER_PRESETS) do
			local active = (selectedWager == amt)
			local canAfford = (amt == 0 or myCash >= amt)
			local wb = Instance.new("TextButton")
			wb.Size = UDim2.new(wSlot - 0.012, 0, 1, 0)
			wb.Position = UDim2.new((idx - 1) * wSlot + 0.006, 0, 0, 0)
			wb.BackgroundColor3 = if active
				then Color3.fromRGB(40, 168, 88)
				elseif canAfford then Color3.fromRGB(28, 34, 52)
				else Color3.fromRGB(22, 22, 30)
			wb.BorderSizePixel = 0
			wb.Font = Enum.Font.GothamBlack
			wb.Text = if amt == 0 then "FREE" else formatMoney(amt)
			wb.TextColor3 = if active
				then Color3.fromRGB(255, 255, 255)
				elseif canAfford then Color3.fromRGB(205, 220, 242)
				else Color3.fromRGB(108, 114, 130)
			wb.TextSize = 11
			wb.ZIndex = 16
			wb.Parent = wagerRow
			stroke(wb, if active then Color3.fromRGB(122, 250, 168) else Color3.fromRGB(54, 66, 94), 1.5)
			wb.Activated:Connect(function()
				if not canAfford then
					SoundController.PlayMenuClick(true)
					showToast("Not enough cash for " .. formatMoney(amt) .. " wager!", true)
					return
				end
				SoundController.PlayMenuClick(false)
				selectedWager = amt
				renderBody()
			end)
		end

		-- Row 4: Active Car Summary
		local carLine = Instance.new("TextLabel")
		carLine.Position = UDim2.fromOffset(10, 112)
		carLine.Size = UDim2.new(1, -20, 0, 24)
		carLine.BackgroundColor3 = Color3.fromRGB(12, 16, 28)
		carLine.BorderSizePixel = 0
		carLine.Font = Enum.Font.Code
		carLine.TextXAlignment = Enum.TextXAlignment.Left
		carLine.TextTruncate = Enum.TextTruncate.AtEnd
		if lobbyState and lobbyState.MyPvP then
			local m = lobbyState.MyPvP
			carLine.Text = string.format(
				" YOUR RIDE: [%s] %s  •  %d HP  •  RATING %d  •  CASH %s",
				tostring(m.ClassLetter),
				string.upper(tostring(m.CarName)),
				math.floor(m.TotalHP or 0),
				math.floor(m.Rating or 0),
				formatMoney(m.Cash or 0)
			)
		else
			carLine.Text = " LOADING GARAGE & PVP PROFILE..."
		end
		carLine.TextColor3 = Color3.fromRGB(220, 232, 250)
		carLine.TextSize = 11
		carLine.ZIndex = 15
		carLine.Parent = card
	end

	local function buildPlayerRow(rowData: any, order: number)
		local row = Instance.new("Frame")
		row.LayoutOrder = order
		row.Size = UDim2.new(1, 0, 0, 58)
		row.BackgroundColor3 = if rowData.IsFriend then Color3.fromRGB(20, 34, 48) else Color3.fromRGB(18, 24, 38)
		row.BorderSizePixel = 0
		row.ZIndex = 14
		row.Parent = bodyScroll
		stroke(row, if rowData.IsFriend then Color3.fromRGB(72, 205, 145) else Color3.fromRGB(52, 66, 98), 1.5)

		-- Avatar Headshot Thumbnail
		local avatar = Instance.new("ImageLabel")
		avatar.Position = UDim2.fromOffset(8, 7)
		avatar.Size = UDim2.fromOffset(44, 44)
		avatar.BackgroundColor3 = Color3.fromRGB(28, 34, 52)
		avatar.BorderSizePixel = 0
		avatar.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=100&h=100", tonumber(rowData.UserId) or 1)
		avatar.ZIndex = 15
		avatar.Parent = row
		stroke(avatar, Color3.fromRGB(76, 96, 134), 1)

		-- Online Status Dot
		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(10, 10)
		dot.Position = UDim2.fromOffset(44, 43)
		dot.BorderSizePixel = 0
		dot.ZIndex = 16
		dot.Parent = row
		if rowData.Category == "IN_SERVER" then
			dot.BackgroundColor3 = if rowData.Status == "RACING"
				then Color3.fromRGB(255, 185, 48)
				elseif rowData.Status == "IN_QUEUE" then Color3.fromRGB(92, 198, 255)
				else Color3.fromRGB(68, 242, 136)
		elseif rowData.Category == "OTHER_SERVER" then
			dot.BackgroundColor3 = Color3.fromRGB(72, 224, 255)
		elseif rowData.Category == "ONLINE_ROBLOX" then
			dot.BackgroundColor3 = Color3.fromRGB(82, 148, 255)
		else
			dot.BackgroundColor3 = Color3.fromRGB(110, 118, 136)
		end

		local nameTag = tostring(rowData.DisplayName or "Racer")
		if rowData.IsFriend then
			nameTag = nameTag .. "  [FRIEND]"
		end

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(62, 6)
		nameLbl.Size = UDim2.new(1, -188, 0, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBlack
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.Text = nameTag
		nameLbl.TextColor3 = if rowData.Category == "OFFLINE" then Color3.fromRGB(150, 160, 180) else Color3.fromRGB(242, 248, 255)
		nameLbl.TextSize = 13
		nameLbl.ZIndex = 15
		nameLbl.Parent = row

		local detailLbl = Instance.new("TextLabel")
		detailLbl.Position = UDim2.fromOffset(62, 29)
		detailLbl.Size = UDim2.new(1, -188, 0, 22)
		detailLbl.BackgroundTransparency = 1
		detailLbl.Font = Enum.Font.Code
		detailLbl.TextXAlignment = Enum.TextXAlignment.Left
		detailLbl.TextTruncate = Enum.TextTruncate.AtEnd
		detailLbl.TextSize = 11
		detailLbl.ZIndex = 15
		detailLbl.Parent = row

		local actionBtn = Instance.new("TextButton")
		actionBtn.AnchorPoint = Vector2.new(1, 0.5)
		actionBtn.Position = UDim2.new(1, -8, 0.5, 0)
		actionBtn.Size = UDim2.fromOffset(112, 36)
		actionBtn.BorderSizePixel = 0
		actionBtn.Font = Enum.Font.GothamBlack
		actionBtn.TextSize = 11
		actionBtn.ZIndex = 16
		actionBtn.Parent = row

		if rowData.Category == "IN_SERVER" then
			local statusTxt = if rowData.Status == "RACING"
				then "RACING"
				elseif rowData.Status == "IN_QUEUE" then "IN QUEUE"
				else "READY"
			detailLbl.Text = string.format(
				"[%s] %s • %d HP • %d ELO • %s",
				tostring(rowData.ClassLetter or "D"),
				tostring(rowData.CarName or "Car"),
				math.floor(rowData.TotalHP or 0),
				math.floor(rowData.ELO or 1000),
				statusTxt
			)
			detailLbl.TextColor3 = Color3.fromRGB(175, 212, 248)

			local canChallenge = (rowData.Status ~= "RACING")
			actionBtn.BackgroundColor3 = if canChallenge then Color3.fromRGB(36, 168, 90) else Color3.fromRGB(48, 54, 70)
			actionBtn.Text = if canChallenge
				then (if selectedWager > 0 then ("RACE " .. formatMoney(selectedWager)) else "CHALLENGE")
				else "IN RACE"
			actionBtn.TextColor3 = if canChallenge then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(150, 160, 178)
			stroke(actionBtn, if canChallenge then Color3.fromRGB(108, 242, 160) else Color3.fromRGB(70, 78, 98), 1.5)
			actionBtn.Activated:Connect(function()
				if not canChallenge then
					SoundController.PlayMenuClick(true)
					return
				end
				SoundController.PlayMenuClick(false)
				callbacks.OnSendChallenge(rowData.UserId, {
					TrackId = selectedTrackId,
					DistanceName = selectedDistance,
					Wager = selectedWager,
					IsAuto = isAutoTrans,
				})
			end)
		elseif rowData.Category == "OTHER_SERVER" then
			detailLbl.Text = "IN PIXEL DRAG RACER (ANOTHER SERVER)"
			detailLbl.TextColor3 = Color3.fromRGB(96, 224, 255)
			actionBtn.BackgroundColor3 = Color3.fromRGB(40, 128, 228)
			actionBtn.Text = "JOIN SERVER"
			actionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			stroke(actionBtn, Color3.fromRGB(118, 194, 255), 1.5)
			actionBtn.Activated:Connect(function()
				SoundController.PlayMenuClick(false)
				callbacks.OnJoinFriendServer(rowData.PlaceId, rowData.GameId)
			end)
		elseif rowData.Category == "ONLINE_ROBLOX" then
			detailLbl.Text = tostring(rowData.LastLocation or "ONLINE ON ROBLOX")
			detailLbl.TextColor3 = Color3.fromRGB(132, 184, 252)
			actionBtn.BackgroundColor3 = Color3.fromRGB(58, 92, 168)
			actionBtn.Text = "INVITE"
			actionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			stroke(actionBtn, Color3.fromRGB(115, 152, 228), 1.5)
			actionBtn.Activated:Connect(function()
				SoundController.PlayMenuClick(false)
				pcall(function()
					SocialService:PromptGameInvite(Players.LocalPlayer)
				end)
			end)
		else
			detailLbl.Text = "OFFLINE"
			detailLbl.TextColor3 = Color3.fromRGB(122, 132, 150)
			actionBtn.BackgroundColor3 = Color3.fromRGB(30, 34, 46)
			actionBtn.Text = "OFFLINE"
			actionBtn.TextColor3 = Color3.fromRGB(125, 134, 152)
			stroke(actionBtn, Color3.fromRGB(52, 58, 76), 1)
		end
	end

	-----------------------------------------------------------------
	-- TAB RENDERERS
	-----------------------------------------------------------------
	local function renderQuickPlayTab()
		buildMatchSettingsCard(1, true)

		-- Matchmaking Status & Big Find Match CTA Card
		local qCard = Instance.new("Frame")
		qCard.Name = "QuickPlayQueueCard"
		qCard.LayoutOrder = 2
		qCard.Size = UDim2.new(1, 0, 0, 174)
		qCard.BackgroundColor3 = Color3.fromRGB(18, 26, 44)
		qCard.BorderSizePixel = 0
		qCard.ZIndex = 14
		qCard.Parent = bodyScroll
		stroke(qCard, if queueState.InQueue then Color3.fromRGB(255, 206, 62) else Color3.fromRGB(68, 154, 248), 2)

		local onlineCnt = (lobbyState and lobbyState.OnlineCount) or queueState.OnlineCount or #Players:GetPlayers()
		local qCnt = queueState.QueueCount or (lobbyState and lobbyState.QueueCount) or 0

		local statusTitle = Instance.new("TextLabel")
		statusTitle.Position = UDim2.fromOffset(14, 10)
		statusTitle.Size = UDim2.new(1, -28, 0, 26)
		statusTitle.BackgroundTransparency = 1
		statusTitle.Font = Enum.Font.GothamBlack
		statusTitle.TextXAlignment = Enum.TextXAlignment.Left
		statusTitle.Text = if queueState.InQueue
			then string.format("SEARCHING FOR ONLINE OPPONENT... (%ds)", math.floor(queueState.ElapsedSec or 0))
			else "QUICK PLAY — INSTANT ONLINE MATCHMAKING"
		statusTitle.TextColor3 = if queueState.InQueue then Color3.fromRGB(255, 218, 78) else Color3.fromRGB(115, 222, 255)
		statusTitle.TextSize = 15
		statusTitle.ZIndex = 15
		statusTitle.Parent = qCard

		local statusSub = Instance.new("TextLabel")
		statusSub.Position = UDim2.fromOffset(14, 38)
		statusSub.Size = UDim2.new(1, -28, 0, 34)
		statusSub.BackgroundTransparency = 1
		statusSub.Font = Enum.Font.Code
		statusSub.TextXAlignment = Enum.TextXAlignment.Left
		statusSub.TextWrapped = true
		local myPvP = lobbyState.MyPvP or {}
		local estWait = tonumber(queueState.EstimatedWaitSec)
		local estStr = if onlineCnt <= 1
			then "SOLO"
			elseif estWait and estWait > 0 then string.format("~%ds", math.floor(estWait))
			else "~10s"
		local provTag = if myPvP.IsProvisional
			then string.format("  •  PROVISIONAL %d/%d", math.floor(myPvP.ProvisionalMatches or 0), math.floor(myPvP.ProvisionalTotal or 10))
			else ""
		if queueState.InQueue then
			local rw = tonumber(queueState.RatingWindow) or 120
			local winStr = if rw >= 5000 then "ANY CLASS" else ("±" .. tostring(rw) .. " RATING")
			local clsStr = tostring(queueState.ClassLetter or myPvP.ClassLetter or "?")
			statusSub.Text = string.format(
				"CLASS [%s]  •  %d IN QUEUE  •  EST WAIT: %s  •  WINDOW: %s  •  WAGER: %s%s",
				clsStr,
				qCnt,
				estStr,
				winStr,
				if selectedWager > 0 then formatMoney(selectedWager) else "FREE",
				provTag
			)
		else
			local clsStr = tostring(myPvP.ClassLetter or "D")
			statusSub.Text = string.format(
				"SERVER: %d ONLINE  •  %d IN QUEUE  •  EST WAIT: %s  •  MATCHING CLASS [%s]%s\nAuto-matches players by Car Rating, ELO & Wager with a server-synced Christmas Tree!",
				onlineCnt,
				qCnt,
				estStr,
				clsStr,
				provTag
			)
		end
		statusSub.TextColor3 = Color3.fromRGB(205, 222, 248)
		statusSub.TextSize = 11
		statusSub.ZIndex = 15
		statusSub.Parent = qCard

		local mainBtn = Instance.new("TextButton")
		mainBtn.Name = "QuickPlayActionBtn"
		mainBtn.Position = UDim2.fromOffset(14, 82)
		mainBtn.Size = UDim2.new(1, -28, 0, 44)
		mainBtn.BackgroundColor3 = if queueState.InQueue then Color3.fromRGB(196, 52, 62) else Color3.fromRGB(36, 176, 92)
		mainBtn.BorderSizePixel = 0
		mainBtn.Font = Enum.Font.GothamBlack
		mainBtn.Text = if queueState.InQueue then "CANCEL SEARCH" else "FIND ONLINE MATCH"
		mainBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		mainBtn.TextSize = 16
		mainBtn.Selectable = true
		mainBtn.ZIndex = 16
		mainBtn.Parent = qCard
		stroke(mainBtn, if queueState.InQueue then Color3.fromRGB(255, 118, 126) else Color3.fromRGB(115, 250, 168), 2)
		mainBtn.Activated:Connect(function()
			SoundController.PlayMenuClick(queueState.InQueue == true)
			if queueState.InQueue then
				callbacks.OnLeaveQueue()
			else
				callbacks.OnJoinQueue({
					TrackId = selectedTrackId,
					DistanceName = selectedDistance,
					Wager = selectedWager,
					IsAuto = isAutoTrans,
				})
			end
		end)

		-- Practice Rival Fallback (shown when solo in server OR after waiting in queue)
		local showFallback = (onlineCnt <= 1) or (queueState.InQueue and queueState.CanPracticeFallback == true)
		local pracBtn = Instance.new("TextButton")
		pracBtn.Name = "PracticeRivalBtn"
		pracBtn.Position = UDim2.fromOffset(14, 132)
		pracBtn.Size = UDim2.new(1, -28, 0, 32)
		pracBtn.BackgroundColor3 = if showFallback then Color3.fromRGB(58, 92, 168) else Color3.fromRGB(26, 32, 48)
		pracBtn.BorderSizePixel = 0
		pracBtn.Font = Enum.Font.GothamBold
		pracBtn.Text = if onlineCnt <= 1
			then "SOLO SERVER DETECTED — RACE SYNCED PRACTICE RIVAL (NO ELO)"
			else "WAITING? RACE PRACTICE RIVAL NOW (NO ELO / NO WAGER)"
		pracBtn.TextColor3 = if showFallback then Color3.fromRGB(235, 245, 255) else Color3.fromRGB(130, 145, 172)
		pracBtn.TextSize = 11
		pracBtn.ZIndex = 16
		pracBtn.Parent = qCard
		stroke(pracBtn, if showFallback then Color3.fromRGB(115, 178, 255) else Color3.fromRGB(48, 58, 82), 1.5)
		pracBtn.Activated:Connect(function()
			SoundController.PlayMenuClick(false)
			callbacks.OnStartPracticeMatch({
				TrackId = selectedTrackId,
				DistanceName = selectedDistance,
				IsAuto = isAutoTrans,
			})
		end)
	end

	local function renderFriendsTab()
		-- Top Action Row: Invite Friends + Refresh
		local topRow = Instance.new("Frame")
		topRow.LayoutOrder = 1
		topRow.Size = UDim2.new(1, 0, 0, 36)
		topRow.BackgroundTransparency = 1
		topRow.ZIndex = 14
		topRow.Parent = bodyScroll

		local inviteBtn = Instance.new("TextButton")
		inviteBtn.Size = UDim2.new(0.66, 0, 1, 0)
		inviteBtn.Position = UDim2.fromScale(0, 0)
		inviteBtn.BackgroundColor3 = Color3.fromRGB(40, 134, 232)
		inviteBtn.BorderSizePixel = 0
		inviteBtn.Font = Enum.Font.GothamBlack
		inviteBtn.Text = "+ INVITE ROBLOX FRIENDS (+15% CO-PLAY CASH!)"
		inviteBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		inviteBtn.TextSize = 11
		inviteBtn.ZIndex = 15
		inviteBtn.Parent = topRow
		stroke(inviteBtn, Color3.fromRGB(118, 198, 255), 1.5)
		inviteBtn.Activated:Connect(function()
			SoundController.PlayMenuClick(false)
			local ok = pcall(function()
				SocialService:PromptGameInvite(Players.LocalPlayer)
			end)
			if not ok then
				showToast("Game Invite prompt is only available in live Roblox sessions.", false)
			end
		end)

		local refBtn = Instance.new("TextButton")
		refBtn.Size = UDim2.new(0.32, 0, 1, 0)
		refBtn.Position = UDim2.new(0.68, 0, 0, 0)
		refBtn.BackgroundColor3 = Color3.fromRGB(34, 44, 68)
		refBtn.BorderSizePixel = 0
		refBtn.Font = Enum.Font.GothamBlack
		refBtn.Text = "REFRESH LIST"
		refBtn.TextColor3 = Color3.fromRGB(215, 230, 252)
		refBtn.TextSize = 11
		refBtn.ZIndex = 15
		refBtn.Parent = topRow
		stroke(refBtn, Color3.fromRGB(82, 108, 152), 1.5)
		refBtn.Activated:Connect(function()
			SoundController.PlayMenuClick(false)
			callbacks.OnRefreshLobby()
			showToast("Refreshing friend list...", false)
		end)

		buildMatchSettingsCard(2, false)

		local order = 3

		-- Incoming & Outgoing Challenges
		local inc = (lobbyState and lobbyState.IncomingChallenges) or {}
		local out = (lobbyState and lobbyState.OutgoingChallenges) or {}
		if #inc > 0 or #out > 0 then
			makeSectionHeader("PENDING CHALLENGES", order, Color3.fromRGB(255, 214, 72))
			order += 1

			for _, ch in ipairs(inc) do
				local card = Instance.new("Frame")
				card.LayoutOrder = order
				order += 1
				card.Size = UDim2.new(1, 0, 0, 56)
				card.BackgroundColor3 = Color3.fromRGB(26, 36, 56)
				card.BorderSizePixel = 0
				card.ZIndex = 14
				card.Parent = bodyScroll
				stroke(card, Color3.fromRGB(255, 208, 62), 2)

				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.fromOffset(10, 6)
				lbl.Size = UDim2.new(1, -184, 0, 44)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.Code
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextWrapped = true
				lbl.Text = string.format(
					"FROM %s\n%s (%s) • WAGER: %s",
					string.upper(tostring(ch.FromName)),
					tostring(ch.TrackName),
					tostring(ch.DistanceName),
					if (ch.Wager or 0) > 0 then formatMoney(ch.Wager) else "FREE"
				)
				lbl.TextColor3 = Color3.fromRGB(242, 246, 255)
				lbl.TextSize = 11
				lbl.ZIndex = 15
				lbl.Parent = card

				local acc = Instance.new("TextButton")
				acc.AnchorPoint = Vector2.new(1, 0.5)
				acc.Position = UDim2.new(1, -92, 0.5, 0)
				acc.Size = UDim2.fromOffset(78, 36)
				acc.BackgroundColor3 = Color3.fromRGB(36, 176, 92)
				acc.BorderSizePixel = 0
				acc.Font = Enum.Font.GothamBlack
				acc.Text = "ACCEPT"
				acc.TextColor3 = Color3.fromRGB(255, 255, 255)
				acc.TextSize = 11
				acc.ZIndex = 16
				acc.Parent = card
				acc.Activated:Connect(function()
					SoundController.PlayMenuClick(false)
					callbacks.OnRespondChallenge(ch.Id, true, isAutoTrans)
				end)

				local dec = Instance.new("TextButton")
				dec.AnchorPoint = Vector2.new(1, 0.5)
				dec.Position = UDim2.new(1, -8, 0.5, 0)
				dec.Size = UDim2.fromOffset(76, 36)
				dec.BackgroundColor3 = Color3.fromRGB(168, 48, 58)
				dec.BorderSizePixel = 0
				dec.Font = Enum.Font.GothamBlack
				dec.Text = "DECLINE"
				dec.TextColor3 = Color3.fromRGB(255, 255, 255)
				dec.TextSize = 11
				dec.ZIndex = 16
				dec.Parent = card
				dec.Activated:Connect(function()
					SoundController.PlayMenuClick(true)
					callbacks.OnRespondChallenge(ch.Id, false, isAutoTrans)
				end)
			end

			for _, ch in ipairs(out) do
				local card = Instance.new("Frame")
				card.LayoutOrder = order
				order += 1
				card.Size = UDim2.new(1, 0, 0, 48)
				card.BackgroundColor3 = Color3.fromRGB(20, 26, 42)
				card.BorderSizePixel = 0
				card.ZIndex = 14
				card.Parent = bodyScroll
				stroke(card, Color3.fromRGB(82, 142, 224), 1.5)

				local lbl = Instance.new("TextLabel")
				lbl.Position = UDim2.fromOffset(10, 4)
				lbl.Size = UDim2.new(1, -108, 0, 40)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.Code
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextWrapped = true
				lbl.Text = string.format(
					"WAITING FOR %s • %s (%s) • %s",
					string.upper(tostring(ch.ToName)),
					tostring(ch.TrackName),
					tostring(ch.DistanceName),
					if (ch.Wager or 0) > 0 then formatMoney(ch.Wager) else "FREE"
				)
				lbl.TextColor3 = Color3.fromRGB(190, 215, 248)
				lbl.TextSize = 11
				lbl.ZIndex = 15
				lbl.Parent = card

				local can = Instance.new("TextButton")
				can.AnchorPoint = Vector2.new(1, 0.5)
				can.Position = UDim2.new(1, -8, 0.5, 0)
				can.Size = UDim2.fromOffset(88, 32)
				can.BackgroundColor3 = Color3.fromRGB(132, 46, 56)
				can.BorderSizePixel = 0
				can.Font = Enum.Font.GothamBlack
				can.Text = "CANCEL"
				can.TextColor3 = Color3.fromRGB(255, 255, 255)
				can.TextSize = 11
				can.ZIndex = 16
				can.Parent = card
				can.Activated:Connect(function()
					SoundController.PlayMenuClick(true)
					callbacks.OnCancelChallenge(ch.Id)
				end)
			end
		end

		local inSrv = (lobbyState and lobbyState.FriendsInServer) or {}
		local otherSrv = (lobbyState and lobbyState.FriendsOtherServer) or {}
		local onlineRbx = (lobbyState and lobbyState.FriendsOnlineRoblox) or {}
		local offline = (lobbyState and lobbyState.FriendsOffline) or {}

		makeSectionHeader(string.format("FRIENDS IN THIS SERVER (%d)", #inSrv), order, Color3.fromRGB(92, 245, 152))
		order += 1
		if #inSrv == 0 then
			local empty = Instance.new("TextLabel")
			empty.LayoutOrder = order
			order += 1
			empty.Size = UDim2.new(1, 0, 0, 30)
			empty.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
			empty.BorderSizePixel = 0
			empty.Font = Enum.Font.Code
			empty.Text = "No friends in this server yet — Invite them above or check Server Lobby!"
			empty.TextColor3 = Color3.fromRGB(152, 168, 198)
			empty.TextSize = 11
			empty.ZIndex = 14
			empty.Parent = bodyScroll
		else
			for _, f in ipairs(inSrv) do
				buildPlayerRow(f, order)
				order += 1
			end
		end

		if #otherSrv > 0 then
			makeSectionHeader(string.format("PLAYING PIXEL DRAG RACER (%d)", #otherSrv), order, Color3.fromRGB(82, 224, 255))
			order += 1
			for _, f in ipairs(otherSrv) do
				buildPlayerRow(f, order)
				order += 1
			end
		end

		if #onlineRbx > 0 then
			makeSectionHeader(string.format("ONLINE ON ROBLOX (%d)", #onlineRbx), order, Color3.fromRGB(118, 174, 255))
			order += 1
			for _, f in ipairs(onlineRbx) do
				buildPlayerRow(f, order)
				order += 1
			end
		end

		if #offline > 0 then
			makeSectionHeader(string.format("OFFLINE FRIENDS (%d)", #offline), order, Color3.fromRGB(132, 142, 164))
			order += 1
			for _, f in ipairs(offline) do
				buildPlayerRow(f, order)
				order += 1
			end
		end
	end

	local function renderLobbyTab()
		buildMatchSettingsCard(1, false)
		local playersList = (lobbyState and lobbyState.ServerPlayers) or {}
		makeSectionHeader(string.format("RACERS IN THIS SERVER (%d)", #playersList), 2, Color3.fromRGB(115, 212, 255))

		if #playersList == 0 then
			local empty = Instance.new("TextLabel")
			empty.LayoutOrder = 3
			empty.Size = UDim2.new(1, 0, 0, 54)
			empty.BackgroundColor3 = Color3.fromRGB(16, 22, 36)
			empty.BorderSizePixel = 0
			empty.Font = Enum.Font.Code
			empty.TextWrapped = true
			empty.Text = "You are the only racer in this server right now.\nInvite a friend from the FRIENDS tab or run a Practice Rival in QUICK PLAY!"
			empty.TextColor3 = Color3.fromRGB(172, 192, 224)
			empty.TextSize = 12
			empty.ZIndex = 14
			empty.Parent = bodyScroll
		else
			local order = 3
			for _, pRow in ipairs(playersList) do
				buildPlayerRow(pRow, order)
				order += 1
			end
		end
	end

	renderBody = function()
		if not hubVisible then
			return
		end

		-- Update Header Summary
		if lobbyState and lobbyState.MyPvP then
			local m = lobbyState.MyPvP
			hubSub.Text = string.format(
				"%d ELO • %s • W:%d L:%d • STREAK:%d",
				math.floor(m.ELO or 1000),
				tostring(m.RankName or "ASPHALT CONTENDER"),
				math.floor(m.Wins or 0),
				math.floor(m.Losses or 0),
				math.floor(m.WinStreak or 0)
			)
			hubSub.TextColor3 = rgb(m.RankColor, Color3.fromRGB(190, 212, 244))
		end

		-- Update Tab Visuals & Notification Counts
		local incCount = if lobbyState and lobbyState.IncomingChallenges then #lobbyState.IncomingChallenges else 0
		local friendSrvCount = if lobbyState and lobbyState.FriendsInServer then #lobbyState.FriendsInServer else 0
		local srvCount = if lobbyState and lobbyState.ServerPlayers then #lobbyState.ServerPlayers else 0

		for _, td in ipairs(tabDefs) do
			local tb = tabButtons[td.Id]
			local isActive = (td.Id == activeTab)
			tb.BackgroundColor3 = if isActive then Color3.fromRGB(46, 122, 228) else Color3.fromRGB(22, 28, 46)
			tb.TextColor3 = if isActive then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(175, 194, 224)
			if td.Id == "FRIENDS" then
				local badge = if incCount > 0 then string.format(" (%d!)", incCount) elseif friendSrvCount > 0 then string.format(" (%d)", friendSrvCount) else ""
				tb.Text = "FRIENDS" .. badge
			elseif td.Id == "LOBBY" then
				tb.Text = string.format("LOBBY (%d)", srvCount)
			elseif td.Id == "SPECTATE" then
				tb.Text = string.format("SPECTATE (%d)", #activeMatchesList)
			elseif td.Id == "TOURNEY" then
				tb.Text = if activeTourneyState then "TOURNEY *" else "TOURNEY"
			else
				tb.Text = if queueState.InQueue then "QUICK (LIVE)" else "QUICK PLAY"
			end
		end

		clearChildren(bodyScroll)
		if activeTab == "QUICK_PLAY" then
			renderQuickPlayTab()
		elseif activeTab == "FRIENDS" then
			renderFriendsTab()
		elseif activeTab == "SPECTATE" then
			local order = 1
			local refBtn = Instance.new("TextButton")
			refBtn.LayoutOrder = order
			order += 1
			refBtn.Size = UDim2.new(1, 0, 0, 44)
			refBtn.BackgroundColor3 = Color3.fromRGB(36, 52, 82)
			refBtn.Font = Enum.Font.GothamBlack
			refBtn.Text = "REFRESH LIVE MATCHES (" .. tostring(#activeMatchesList) .. " ACTIVE)"
			refBtn.TextColor3 = Color3.fromRGB(145, 220, 255)
			refBtn.TextSize = 12
			refBtn.ZIndex = 15
			refBtn.Parent = bodyScroll
			refBtn.Activated:Connect(function()
				if callbacks.OnRefreshSpectate then
					callbacks.OnRefreshSpectate()
				end
			end)

			if #activeMatchesList == 0 then
				local empty = Instance.new("TextLabel")
				empty.LayoutOrder = order
				empty.Size = UDim2.new(1, 0, 0, 56)
				empty.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
				empty.Font = Enum.Font.Code
				empty.TextWrapped = true
				empty.Text = "No live PvP matches running on this server right now.\nStart a Quick Play race or PvP Tournament to go live!"
				empty.TextColor3 = Color3.fromRGB(155, 172, 204)
				empty.TextSize = 11
				empty.ZIndex = 15
				empty.Parent = bodyScroll
			else
				for _, m in ipairs(activeMatchesList) do
					local card = Instance.new("Frame")
					card.LayoutOrder = order
					order += 1
					card.Size = UDim2.new(1, 0, 0, 74)
					card.BackgroundColor3 = Color3.fromRGB(20, 28, 46)
					card.ZIndex = 15
					card.Parent = bodyScroll
					stroke(card, Color3.fromRGB(92, 185, 255), 1.5)

					local title = Instance.new("TextLabel")
					title.Size = UDim2.new(0.70, 0, 0, 24)
					title.Position = UDim2.fromOffset(10, 6)
					title.BackgroundTransparency = 1
					title.Font = Enum.Font.GothamBlack
					title.TextXAlignment = Enum.TextXAlignment.Left
					title.TextTruncate = Enum.TextTruncate.AtEnd
					title.Text = string.format("%s vs %s", tostring(m.SlotA.DisplayName), tostring(m.SlotB.DisplayName))
					title.TextColor3 = Color3.fromRGB(255, 228, 105)
					title.TextSize = 13
					title.ZIndex = 16
					title.Parent = card

					local sub = Instance.new("TextLabel")
					sub.Size = UDim2.new(0.70, 0, 0, 36)
					sub.Position = UDim2.fromOffset(10, 30)
					sub.BackgroundTransparency = 1
					sub.Font = Enum.Font.Code
					sub.TextXAlignment = Enum.TextXAlignment.Left
					sub.TextWrapped = true
					local trk = GameConfig.GetTrackById(m.TrackId)
					sub.Text = string.format(
						"%s • %s • %s\nWAGER: %s • VIEWERS: %d",
						string.upper(trk.ShortName or trk.Name),
						tostring(m.DistanceName),
						tostring(m.Phase),
						if (m.Wager or 0) > 0 then formatMoney(m.Wager) else "FREE",
						tonumber(m.SpectatorCount) or 0
					)
					sub.TextColor3 = Color3.fromRGB(185, 210, 242)
					sub.TextSize = 10
					sub.ZIndex = 16
					sub.Parent = card

					local watchBtn = Instance.new("TextButton")
					watchBtn.AnchorPoint = Vector2.new(1, 0.5)
					watchBtn.Size = UDim2.new(0.26, 0, 0, 46)
					watchBtn.Position = UDim2.new(1, -8, 0.5, 0)
					watchBtn.BackgroundColor3 = Color3.fromRGB(48, 178, 105)
					watchBtn.Font = Enum.Font.GothamBlack
					watchBtn.Text = "WATCH\nLIVE"
					watchBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
					watchBtn.TextSize = 11
					watchBtn.ZIndex = 16
					watchBtn.Parent = card
					watchBtn.Activated:Connect(function()
						if callbacks.OnJoinSpectate then
							callbacks.OnJoinSpectate(tostring(m.MatchId))
						end
					end)
				end
			end
		elseif activeTab == "TOURNEY" then
			local order = 1
			local t = activeTourneyState
			if not t then
				-- Create Server PvP Tournament Lobby UI
				local info = Instance.new("TextLabel")
				info.LayoutOrder = order
				order += 1
				info.Size = UDim2.new(1, 0, 0, 44)
				info.BackgroundColor3 = Color3.fromRGB(20, 28, 46)
				info.Font = Enum.Font.Code
				info.TextWrapped = true
				info.Text = "HOST A MULTIPLAYER PVP KNOCKOUT TOURNAMENT!\n4 or 8 players • Escrowed buy-in pool • AI backfills open seats after 45s."
				info.TextColor3 = Color3.fromRGB(190, 220, 255)
				info.TextSize = 11
				info.ZIndex = 15
				info.Parent = bodyScroll

				-- Bracket Size Row (4P / 8P)
				local sizeRow = Instance.new("Frame")
				sizeRow.LayoutOrder = order
				order += 1
				sizeRow.Size = UDim2.new(1, 0, 0, 44)
				sizeRow.BackgroundTransparency = 1
				sizeRow.ZIndex = 15
				sizeRow.Parent = bodyScroll
				for idx, sz in ipairs({ 4, 8 }) do
					local sb = Instance.new("TextButton")
					sb.Size = UDim2.new(0.49, 0, 1, 0)
					sb.Position = UDim2.new((idx - 1) * 0.51, 0, 0, 0)
					sb.BackgroundColor3 = if selectedTourneySize == sz then Color3.fromRGB(245, 185, 45) else Color3.fromRGB(28, 36, 56)
					sb.Font = Enum.Font.GothamBlack
					sb.Text = string.format("%d-PLAYER BRACKET", sz)
					sb.TextColor3 = if selectedTourneySize == sz then Color3.fromRGB(16, 18, 26) else Color3.fromRGB(200, 215, 240)
					sb.TextSize = 12
					sb.ZIndex = 16
					sb.Parent = sizeRow
					sb.Activated:Connect(function()
						selectedTourneySize = sz
						renderBody()
					end)
				end

				-- Buy-In Row ($0 / $500 / $1,000 / $2,500 / $5,000)
				local buyRow = Instance.new("Frame")
				buyRow.LayoutOrder = order
				order += 1
				buyRow.Size = UDim2.new(1, 0, 0, 44)
				buyRow.BackgroundTransparency = 1
				buyRow.ZIndex = 15
				buyRow.Parent = bodyScroll
				local buyIns = { 0, 500, 1000, 2500, 5000 }
				for idx, bi in ipairs(buyIns) do
					local bb = Instance.new("TextButton")
					bb.Size = UDim2.new(0.19, 0, 1, 0)
					bb.Position = UDim2.new((idx - 1) * 0.202, 0, 0, 0)
					bb.BackgroundColor3 = if selectedTourneyBuyIn == bi then Color3.fromRGB(68, 195, 115) else Color3.fromRGB(28, 36, 56)
					bb.Font = Enum.Font.GothamBlack
					bb.Text = if bi == 0 then "FREE" else formatMoney(bi)
					bb.TextColor3 = if selectedTourneyBuyIn == bi then Color3.fromRGB(16, 18, 26) else Color3.fromRGB(200, 215, 240)
					bb.TextSize = 10
					bb.ZIndex = 16
					bb.Parent = buyRow
					bb.Activated:Connect(function()
						selectedTourneyBuyIn = bi
						renderBody()
					end)
				end

				local createBtn = Instance.new("TextButton")
				createBtn.LayoutOrder = order
				order += 1
				createBtn.Size = UDim2.new(1, 0, 0, 48)
				createBtn.BackgroundColor3 = Color3.fromRGB(48, 178, 95)
				createBtn.Font = Enum.Font.GothamBlack
				createBtn.Text = string.format("CREATE %dP PVP TOURNAMENT (%s BUY-IN)", selectedTourneySize, if selectedTourneyBuyIn == 0 then "FREE" else formatMoney(selectedTourneyBuyIn))
				createBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
				createBtn.TextSize = 13
				createBtn.ZIndex = 16
				createBtn.Parent = bodyScroll
				createBtn.Activated:Connect(function()
					if callbacks.OnTourneyAction then
						callbacks.OnTourneyAction("CREATE", {
							Size = selectedTourneySize,
							BuyIn = selectedTourneyBuyIn,
							TrackId = selectedTrackId,
							DistanceName = selectedDistance,
						})
					end
				end)
			else
				-- Active Server PvP Tournament Lobby / Live Bracket
				local trk = GameConfig.GetTrackById(t.TrackId or "pro_dragway")
				local hdr = Instance.new("TextLabel")
				hdr.LayoutOrder = order
				order += 1
				hdr.Size = UDim2.new(1, 0, 0, 58)
				hdr.BackgroundColor3 = Color3.fromRGB(24, 34, 54)
				hdr.Font = Enum.Font.Code
				hdr.TextWrapped = true
				hdr.Text = string.format(
					"PVP TOURNAMENT (%s) • %dP • %s (%s)\nENTRANTS: %d/%d  |  BUY-IN: %s  |  POOL: %s%s",
					tostring(t.Status),
					tonumber(t.Size) or 4,
					string.upper(trk.ShortName or trk.Name),
					tostring(t.DistanceName or "1/4 Mile"),
					#(t.Entrants or {}),
					tonumber(t.Size) or 4,
					if (t.BuyIn or 0) > 0 then formatMoney(t.BuyIn) else "FREE",
					formatMoney(math.max(1500, t.PrizePool or 0)),
					if t.Status == "LOBBY" then string.format("  |  AUTO-START: %ds", tonumber(t.TimeRemainingSec) or 0) else ""
				)
				hdr.TextColor3 = Color3.fromRGB(255, 228, 110)
				hdr.TextSize = 11
				hdr.ZIndex = 15
				hdr.Parent = bodyScroll
				stroke(hdr, Color3.fromRGB(245, 195, 55), 1.5)

				if t.Status == "LOBBY" then
					local actRow = Instance.new("Frame")
					actRow.LayoutOrder = order
					order += 1
					actRow.Size = UDim2.new(1, 0, 0, 46)
					actRow.BackgroundTransparency = 1
					actRow.ZIndex = 15
					actRow.Parent = bodyScroll

					local joinBtn = Instance.new("TextButton")
					joinBtn.Size = UDim2.new(0.32, 0, 1, 0)
					joinBtn.Position = UDim2.new(0, 0, 0, 0)
					joinBtn.BackgroundColor3 = Color3.fromRGB(48, 178, 95)
					joinBtn.Font = Enum.Font.GothamBlack
					joinBtn.Text = "JOIN LOBBY"
					joinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
					joinBtn.TextSize = 11
					joinBtn.ZIndex = 16
					joinBtn.Parent = actRow
					joinBtn.Activated:Connect(function()
						if callbacks.OnTourneyAction then
							callbacks.OnTourneyAction("JOIN", nil)
						end
					end)

					local startBtn = Instance.new("TextButton")
					startBtn.Size = UDim2.new(0.34, 0, 1, 0)
					startBtn.Position = UDim2.new(0.33, 0, 0, 0)
					startBtn.BackgroundColor3 = Color3.fromRGB(235, 155, 40)
					startBtn.Font = Enum.Font.GothamBlack
					startBtn.Text = "START + AI FILL"
					startBtn.TextColor3 = Color3.fromRGB(16, 18, 26)
					startBtn.TextSize = 11
					startBtn.ZIndex = 16
					startBtn.Parent = actRow
					startBtn.Activated:Connect(function()
						if callbacks.OnTourneyAction then
							callbacks.OnTourneyAction("START_NOW", nil)
						end
					end)

					local leaveBtn = Instance.new("TextButton")
					leaveBtn.Size = UDim2.new(0.31, 0, 1, 0)
					leaveBtn.Position = UDim2.new(0.69, 0, 0, 0)
					leaveBtn.BackgroundColor3 = Color3.fromRGB(145, 52, 62)
					leaveBtn.Font = Enum.Font.GothamBlack
					leaveBtn.Text = "LEAVE"
					leaveBtn.TextColor3 = Color3.fromRGB(255, 235, 235)
					leaveBtn.TextSize = 11
					leaveBtn.ZIndex = 16
					leaveBtn.Parent = actRow
					leaveBtn.Activated:Connect(function()
						if callbacks.OnTourneyAction then
							callbacks.OnTourneyAction("LEAVE", nil)
						end
					end)
				end

				if t.Champion then
					local champLbl = Instance.new("TextLabel")
					champLbl.LayoutOrder = order
					order += 1
					champLbl.Size = UDim2.new(1, 0, 0, 42)
					champLbl.BackgroundColor3 = Color3.fromRGB(36, 72, 46)
					champLbl.Font = Enum.Font.GothamBlack
					champLbl.Text = "CHAMPION: " .. string.upper(tostring(t.Champion.DisplayName or "WINNER"))
					champLbl.TextColor3 = Color3.fromRGB(255, 232, 95)
					champLbl.TextSize = 15
					champLbl.ZIndex = 15
					champLbl.Parent = bodyScroll
				end

				-- List entrants or live rounds
				if t.Status == "LOBBY" then
					for ei, ent in ipairs(t.Entrants or {}) do
						local row = Instance.new("TextLabel")
						row.LayoutOrder = order
						order += 1
						row.Size = UDim2.new(1, 0, 0, 28)
						row.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
						row.Font = Enum.Font.Code
						row.TextXAlignment = Enum.TextXAlignment.Left
						row.Text = string.format("  #%d %s  (Rating %d)", ei, tostring(ent.DisplayName), tonumber(ent.Rating) or 0)
						row.TextColor3 = Color3.fromRGB(215, 228, 250)
						row.TextSize = 11
						row.ZIndex = 15
						row.Parent = bodyScroll
					end
				else
					for rIdx, rHeats in ipairs(t.Rounds or {}) do
						for hi, h in ipairs(rHeats) do
							local hRow = Instance.new("TextLabel")
							hRow.LayoutOrder = order
							order += 1
							hRow.Size = UDim2.new(1, 0, 0, 32)
							hRow.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
							hRow.Font = Enum.Font.Code
							hRow.TextXAlignment = Enum.TextXAlignment.Left
							local aName = if h.A then tostring(h.A.DisplayName) else "TBD"
							local bName = if h.B then tostring(h.B.DisplayName) else "TBD"
							local winTag = if h.Winner then ("  -> WIN: " .. tostring(h.Winner.DisplayName)) else "  (LIVE)"
							hRow.Text = string.format("  R%d H%d: %s vs %s%s", rIdx, hi, aName, bName, winTag)
							hRow.TextColor3 = if h.Winner then Color3.fromRGB(115, 248, 165) else Color3.fromRGB(235, 220, 125)
							hRow.TextSize = 11
							hRow.ZIndex = 15
							hRow.Parent = bodyScroll
						end
					end
				end
			end
		else
			renderLobbyTab()
		end
	end

	-----------------------------------------------------------------
	-- RESPONSIVE LAYOUT
	-----------------------------------------------------------------
	local function applyLayout(st: InputResponsive.LayoutState)
		local sw = st.SafeSize.X
		local sh = st.SafeSize.Y
		local w = math.clamp(sw - 20, 300, 780)
		local h = math.clamp(sh - 62, 310, 560)
		hub.Size = UDim2.fromOffset(w, h)
		hub.Position = UDim2.new(0.5, 0, 0.5, if st.IsCompact then 14 else 18)

		local bw = math.clamp(sw - 20, 290, 480)
		chalBanner.Size = UDim2.fromOffset(bw, 86)
		chalBanner.Position = UDim2.new(0.5, 0, 0, if st.IsCompact then 48 else 58)
	end

	applyLayout(InputResponsive.GetState())
	InputResponsive.OnChanged(applyLayout)

	-- Auto-hide expired incoming challenge banner
	task.spawn(function()
		while true do
			task.wait(0.5)
			if activeBannerChallenge and os.clock() >= bannerExpiresAt then
				activeBannerChallenge = nil
				chalBanner.Visible = false
			end
		end
	end)

	-----------------------------------------------------------------
	-- PUBLIC API
	-----------------------------------------------------------------
	local api = {}

	function api.SetVisible(visible: boolean, initialTab: PvPTab?)
		hubVisible = visible
		if initialTab then
			activeTab = initialTab
		end
		backdrop.Visible = visible
		hub.Visible = visible
		if visible then
			applyLayout(InputResponsive.GetState())
			renderBody()
			callbacks.OnRefreshLobby()
			if InputResponsive.GetState().InputMode == "Gamepad" then
				GuiService.SelectedObject = backBtn
			end
		else
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(hub) then
				GuiService.SelectedObject = nil
			end
		end
	end

	function api.IsVisible(): boolean
		return hubVisible
	end

	function api.SetBannerAllowed(allowed: boolean)
		bannerAllowed = allowed
		if not allowed then
			chalBanner.Visible = false
		elseif activeBannerChallenge and os.clock() < bannerExpiresAt then
			chalBanner.Visible = true
		end
	end

	function api.SetLobbyState(state: any)
		lobbyState = state
		if state and state.QueueState then
			queueState = state.QueueState
		end
		if hubVisible then
			renderBody()
		end
	end

	function api.SetActiveMatches(matches: { any }?)
		activeMatchesList = if type(matches) == "table" then matches else {}
		if hubVisible and activeTab == "SPECTATE" then
			renderBody()
		end
	end

	function api.SetTourneyState(tourney: any?)
		activeTourneyState = tourney
		if hubVisible and activeTab == "TOURNEY" then
			renderBody()
		end
	end

	function api.SetQueueUpdate(qData: any)
		if type(qData) == "table" then
			queueState = qData
			if qData.Message and qData.Message ~= "" then
				showToast(qData.Message, qData.InQueue == false)
			end
			if hubVisible then
				renderBody()
			end
		end
	end

	function api.ShowIncomingChallenge(chal: any)
		if type(chal) ~= "table" then
			return
		end
		activeBannerChallenge = chal
		bannerExpiresAt = os.clock() + math.max(5, tonumber(chal.ExpiresIn) or 30)
		local prefix = if chal.IsFriend then "[FRIEND] " else ""
		chalTitle.Text = prefix .. string.upper(tostring(chal.FromName or "RACER")) .. " CHALLENGES YOU!"
		chalDetail.Text = string.format(
			"%s • %s\nWAGER: %s",
			tostring(chal.TrackName or "Apex Pro Dragway"),
			tostring(chal.DistanceName or "1/4 Mile"),
			if (chal.Wager or 0) > 0 then formatMoney(chal.Wager) else "FREE FRIENDLY"
		)
		if bannerAllowed then
			chalBanner.Visible = true
		end
		SoundController.PlayMenuClick(false)
		if hubVisible then
			callbacks.OnRefreshLobby()
		end
	end

	function api.ClearChallengeBanner(challengeId: string?)
		if not challengeId or (activeBannerChallenge and activeBannerChallenge.Id == challengeId) then
			activeBannerChallenge = nil
			chalBanner.Visible = false
		end
	end

	function api.GetTransmissionAuto(): boolean
		return isAutoTrans
	end

	function api.GetSelectedOptions(): { TrackId: string, DistanceName: string, Wager: number, IsAuto: boolean }
		return {
			TrackId = selectedTrackId,
			DistanceName = selectedDistance,
			Wager = selectedWager,
			IsAuto = isAutoTrans,
		}
	end

	function api.ShowToast(msg: string, isError: boolean?)
		showToast(msg, isError)
	end

	function api.HandleBack(): boolean
		if hubVisible then
			callbacks.OnBack()
			return true
		end
		return false
	end

	return api
end

return PvPUI
