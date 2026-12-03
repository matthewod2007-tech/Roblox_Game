--!strict
-- GarageUI.luau
-- Pixel Car Racer inspired Garage HUD: Race Selector, Parts Shop, Paint & Stance, Dealership, Gear Tuner, and Live Dyno.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local PixelCar2D = require(Modules:WaitForChild("PixelCar2D"))
local InputResponsive = require(script.Parent:WaitForChild("InputResponsive"))

local GarageUI = {}

export type PanelScene = "GARAGE" | "SHOP" | "STORY" | "RACEHUB"

export type GarageCallbacks = {
	OnStartRace: (opponentId: string, trackId: string, distanceName: string, isAuto: boolean, weatherOverride: string?) -> (),
	OnStartQuickRace: ((trackId: string, distanceName: string, isAuto: boolean, weatherOverride: string?) -> ())?,
	OnStartStoryEvent: ((eventId: string, isAuto: boolean) -> ())?,
	OnStartTournament: ((tournamentId: string) -> ())?,
	OnRaceTournamentHeat: ((isAuto: boolean) -> ())?,
	OnAbandonTournament: (() -> ())?,
	OnWatchTournamentReplay: ((replay: any) -> ())?,
	OnRequestTournamentReplays: (() -> ())?,
	OnRequestGhosts: ((trackId: string, distanceName: string) -> ())?,
	OnRaceGhost: ((ghostId: string, isAuto: boolean) -> ())?,
	OnSelectTrack: ((trackId: string) -> ())?,
	OnBuyUpgrade: (category: string, upgradeId: string, carId: string?) -> (),
	OnEquipUpgrade: (category: string, upgradeId: string, carId: string?) -> (),
	OnBuyOrSelectCar: (carId: string) -> (),
	OnPreviewCar: ((carId: string?) -> ())?,
	OnTestDriveCar: ((carId: string) -> ())?,
	OnShortOnCash: ((itemName: string, price: number) -> ())?,
	OnOpenLiveOps: ((modal: string, subTab: string?) -> ())?,
	OnSellCar: ((carId: string) -> ())?,
	OnUpdateCosmetics: (cosmetics: any) -> (),
	OnUpdateTuning: (tuning: any) -> (),
	OnStartDyno: () -> (),
	OnBackToMenu: (() -> ())?,
	OnNavigateScene: ((scene: PanelScene, tab: string?) -> ())?,
	OnToggleMute: (() -> boolean)?,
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

function GarageUI.Create(playerGui: PlayerGui, callbacks: GarageCallbacks)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PixelGarageUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = playerGui

	local safeRoot = InputResponsive.CreateSafeRoot(gui)

	local currentProfile: any = GameConfig.CreateDefaultProfile()
	local currentScene: PanelScene = "GARAGE"
	local activeTab: string? = nil
	local selectedPartCategory = "Engine"
	local shopPartCarId: string? = nil
	local selectedTrackId = "alpine_highway"
	local selectedDistance = "1/4 Mile"
	local selectedWeatherOverride = "Default"
	local isAutoTrans = false
	local selectedRaceSubTab: "LEAGUES" | "QUICK" | "TOURNAMENTS" | "GHOSTS" = "LEAGUES"
	local communityGhosts: { any } = {}
	local lastGhostQueryKey = ""
	local selectedLeagueId = "street_amateur"
	local selectedStoryChapterIdx = 1
	local storyViewMode: "MAP" | "COLLECTION" = "MAP"
	local activeStorySeries: any = nil
	local activeTournament: any = nil
	local bracketViewSide: "WINNERS" | "LOSERS" | "GRAND_FINALS" = "WINNERS"
	local savedReplays: { any } = {}
	local replaysRequested = false
	local selectedClassFilter = "ALL"
	local previewedCarId: string? = nil
	local carouselIndex = 1
	local confirmSellCarId: string? = nil
	local panel: Frame
	local bracketPrimaryBtn: TextButton? = nil
	local updateDockHighlights: (() -> ())? = nil

	-- Toast notification banner (TopBarUI now hosts the slim auto-hiding top status bar!)
	local toastLbl = Instance.new("TextLabel")
	toastLbl.AnchorPoint = Vector2.new(0.5, 0)
	toastLbl.Size = UDim2.new(0, 420, 0, 32)
	toastLbl.Position = UDim2.new(0.5, 0, 0, 10)
	toastLbl.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
	toastLbl.Font = Enum.Font.GothamBold
	toastLbl.Text = ""
	toastLbl.TextTruncate = Enum.TextTruncate.AtEnd
	toastLbl.TextColor3 = Color3.fromRGB(115, 245, 165)
	toastLbl.TextSize = 14
	toastLbl.Visible = false
	toastLbl.ZIndex = 15
	toastLbl.Parent = safeRoot
	corner(toastLbl, 8)
	stroke(toastLbl, Color3.fromRGB(85, 200, 135), 1.5)

	-- Dyno Live Readout Overlay (center-top during dyno pull)
	local dynoCard = Instance.new("Frame")
	dynoCard.AnchorPoint = Vector2.new(0.5, 0)
	dynoCard.Size = UDim2.new(0, 360, 0, 116)
	dynoCard.Position = UDim2.new(0.5, 0, 0, 14)
	dynoCard.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	dynoCard.BackgroundTransparency = 0.08
	dynoCard.Visible = false
	dynoCard.ZIndex = 12
	dynoCard.Parent = safeRoot
	corner(dynoCard, 12)
	stroke(dynoCard, Color3.fromRGB(255, 150, 45), 2)

	local dynoTitle = Instance.new("TextLabel")
	dynoTitle.Size = UDim2.new(1, -16, 0, 26)
	dynoTitle.Position = UDim2.new(0, 8, 0, 8)
	dynoTitle.BackgroundTransparency = 1
	dynoTitle.Font = Enum.Font.GothamBlack
	dynoTitle.Text = "DYNO PULL IN PROGRESS..."
	dynoTitle.TextColor3 = Color3.fromRGB(255, 195, 65)
	dynoTitle.TextSize = 15
	dynoTitle.ZIndex = 13
	dynoTitle.Parent = dynoCard

	local dynoBody = Instance.new("TextLabel")
	dynoBody.Size = UDim2.new(1, -24, 0, 74)
	dynoBody.Position = UDim2.new(0, 12, 0, 34)
	dynoBody.BackgroundTransparency = 1
	dynoBody.Font = Enum.Font.Code
	dynoBody.Text = "RPM: 1000   WHP: 0"
	dynoBody.TextColor3 = Color3.fromRGB(235, 242, 255)
	dynoBody.TextSize = 16
	dynoBody.ZIndex = 13
	dynoBody.Parent = dynoCard

	-----------------------------------------------------------------
	-- 8-CAR BRACKET TOURNAMENT MODAL (CENTER OVERLAY, SCALABLE FOR PHONES)
	-----------------------------------------------------------------
	local bracketBackdrop = Instance.new("Frame")
	bracketBackdrop.Name = "BracketModal"
	bracketBackdrop.Size = UDim2.fromScale(1, 1)
	bracketBackdrop.BackgroundColor3 = Color3.fromRGB(6, 9, 16)
	bracketBackdrop.BackgroundTransparency = 0.35
	bracketBackdrop.Visible = false
	bracketBackdrop.ZIndex = 24
	bracketBackdrop.Parent = gui

	local bracketBox = Instance.new("Frame")
	bracketBox.AnchorPoint = Vector2.new(0.5, 0.5)
	bracketBox.Size = UDim2.new(0, 760, 0, 470)
	bracketBox.Position = UDim2.fromScale(0.5, 0.5)
	bracketBox.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
	bracketBox.ZIndex = 25
	bracketBox.Parent = bracketBackdrop
	corner(bracketBox, 14)
	stroke(bracketBox, Color3.fromRGB(245, 190, 55), 2.5)

	local bracketScale = Instance.new("UIScale")
	bracketScale.Parent = bracketBox

	local bracketTitle = Instance.new("TextLabel")
	bracketTitle.Size = UDim2.new(1, -72, 0, 32)
	bracketTitle.Position = UDim2.new(0, 16, 0, 10)
	bracketTitle.BackgroundTransparency = 1
	bracketTitle.Font = Enum.Font.GothamBlack
	bracketTitle.TextXAlignment = Enum.TextXAlignment.Left
	bracketTitle.TextTruncate = Enum.TextTruncate.AtEnd
	bracketTitle.Text = "8-CAR BRACKET TOURNAMENT"
	bracketTitle.TextColor3 = Color3.fromRGB(255, 220, 75)
	bracketTitle.TextSize = 19
	bracketTitle.ZIndex = 26
	bracketTitle.Parent = bracketBox

	local bracketSub = Instance.new("TextLabel")
	bracketSub.Size = UDim2.new(1, -72, 0, 20)
	bracketSub.Position = UDim2.new(0, 16, 0, 40)
	bracketSub.BackgroundTransparency = 1
	bracketSub.Font = Enum.Font.Code
	bracketSub.TextXAlignment = Enum.TextXAlignment.Left
	bracketSub.TextTruncate = Enum.TextTruncate.AtEnd
	bracketSub.Text = ""
	bracketSub.TextColor3 = Color3.fromRGB(145, 210, 255)
	bracketSub.TextSize = 12
	bracketSub.ZIndex = 26
	bracketSub.Parent = bracketBox

	local closeBracketBtn = Instance.new("TextButton")
	closeBracketBtn.Size = UDim2.new(0, 36, 0, 36)
	closeBracketBtn.Position = UDim2.new(1, -48, 0, 10)
	closeBracketBtn.BackgroundColor3 = Color3.fromRGB(52, 58, 78)
	closeBracketBtn.Font = Enum.Font.GothamBlack
	closeBracketBtn.Text = "X"
	closeBracketBtn.TextColor3 = Color3.fromRGB(240, 244, 255)
	closeBracketBtn.TextSize = 16
	closeBracketBtn.ZIndex = 26
	closeBracketBtn.Parent = bracketBox
	corner(closeBracketBtn, 8)
	closeBracketBtn.Activated:Connect(function()
		bracketBackdrop.Visible = false
	end)

	local bracketTabRow = Instance.new("Frame")
	bracketTabRow.Size = UDim2.new(1, -32, 0, 28)
	bracketTabRow.Position = UDim2.new(0, 16, 0, 62)
	bracketTabRow.BackgroundTransparency = 1
	bracketTabRow.ZIndex = 26
	bracketTabRow.Parent = bracketBox

	local bracketContent = Instance.new("ScrollingFrame")
	bracketContent.Size = UDim2.new(1, -32, 0, 302)
	bracketContent.Position = UDim2.new(0, 16, 0, 94)
	bracketContent.BackgroundColor3 = Color3.fromRGB(11, 14, 22)
	bracketContent.BorderSizePixel = 0
	bracketContent.ScrollingDirection = Enum.ScrollingDirection.X
	bracketContent.ScrollBarThickness = 6
	bracketContent.CanvasSize = UDim2.fromOffset(728, 0)
	bracketContent.ZIndex = 26
	bracketContent.Parent = bracketBox
	corner(bracketContent, 10)
	stroke(bracketContent, Color3.fromRGB(48, 58, 82), 1.5)

	local bracketFooter = Instance.new("Frame")
	bracketFooter.Size = UDim2.new(1, -32, 0, 52)
	bracketFooter.Position = UDim2.new(0, 16, 1, -64)
	bracketFooter.BackgroundTransparency = 1
	bracketFooter.ZIndex = 26
	bracketFooter.Parent = bracketBox

	local function renderBracketModal()
		for _, ch in ipairs(bracketTabRow:GetChildren()) do
			ch:Destroy()
		end
		for _, ch in ipairs(bracketContent:GetChildren()) do
			if not ch:IsA("UICorner") and not ch:IsA("UIStroke") then
				ch:Destroy()
			end
		end
		for _, ch in ipairs(bracketFooter:GetChildren()) do
			ch:Destroy()
		end

		local b = activeTournament
		if not b then
			bracketBackdrop.Visible = false
			return
		end

		local trk = GameConfig.GetTrackById(b.TrackId)
		local losses = b.PlayerLosses or 0
		local seedStr = if b.PlayerSeed then string.format(" [SEED #%d]", b.PlayerSeed) else ""
		local livesTag = if b.Status == "WON"
			then "CHAMPION"
			elseif b.Status == "ELIMINATED" then "ELIMINATED"
			elseif b.BracketReset then "BRACKET RESET!"
			elseif losses == 1 then "1 LOSS (LOSERS)"
			else "0 LOSSES (UNDEFEATED)"
		bracketTitle.Text = string.upper(b.Name) .. seedStr
		bracketSub.Text = string.format(
			"%s • %s • DOUBLE-ELIM  |  %s  |  PRIZE: %s",
			string.upper(trk.ShortName or trk.Name),
			string.upper(b.DistanceName),
			livesTag,
			formatMoney(b.PrizePool or 0)
		)

		-- Side selector tabs: WINNERS | LOSERS | GRAND FINALS
		local sideTabs: { { Id: "WINNERS" | "LOSERS" | "GRAND_FINALS", Label: string, Color: Color3 } } = {
			{ Id = "WINNERS", Label = "WINNERS BRACKET", Color = Color3.fromRGB(70, 195, 125) },
			{ Id = "LOSERS", Label = "LOSERS BRACKET", Color = Color3.fromRGB(235, 130, 65) },
			{ Id = "GRAND_FINALS", Label = "GRAND FINALS", Color = Color3.fromRGB(245, 195, 55) },
		}
		for ti, st in ipairs(sideTabs) do
			local isSel = (bracketViewSide == st.Id)
			local isLiveSide = (b.Status == "ACTIVE" and b.ActiveBracketSide == st.Id)
			local tb = Instance.new("TextButton")
			tb.Size = UDim2.new(0.325, 0, 1, 0)
			tb.Position = UDim2.new((ti - 1) * 0.3375, 0, 0, 0)
			tb.BackgroundColor3 = if isSel then st.Color else Color3.fromRGB(26, 32, 48)
			tb.Font = Enum.Font.GothamBlack
			tb.Text = st.Label .. (if isLiveSide then " *" else "")
			tb.TextColor3 = if isSel then Color3.fromRGB(16, 18, 26) else Color3.fromRGB(190, 205, 232)
			tb.TextSize = 11
			tb.ZIndex = 27
			tb.Parent = bracketTabRow
			stroke(tb, if isLiveSide then st.Color else Color3.fromRGB(52, 62, 86), if isLiveSide then 2 else 1)
			tb.Activated:Connect(function()
				bracketViewSide = st.Id
				renderBracketModal()
			end)
		end

		local activeHeatId = b.ActivePlayerHeat and b.ActivePlayerHeat.HeatId or nil

		local function drawHeatBox(heat: any?, x: number, y: number, w: number?, h: number?)
			if not heat then
				return
			end
			local isActiveHeat = (b.Status == "ACTIVE" and activeHeatId ~= nil and heat.Id == activeHeatId)
			local bw = w or 224
			local bh = h or 58
			local box = Instance.new("Frame")
			box.Size = UDim2.new(0, bw, 0, bh)
			box.Position = UDim2.new(0, x, 0, y)
			box.BackgroundColor3 = if isActiveHeat then Color3.fromRGB(28, 46, 66) else Color3.fromRGB(22, 27, 40)
			box.ZIndex = 27
			box.Parent = bracketContent
			corner(box, 8)
			stroke(box, if isActiveHeat then Color3.fromRGB(85, 240, 145) else Color3.fromRGB(54, 64, 88), if isActiveHeat then 2 else 1)

			local function drawSlot(entrant: any?, et: number?, isWinner: boolean, slotY: number)
				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -12, 0, 22)
				lbl.Position = UDim2.new(0, 6, 0, slotY)
				lbl.BackgroundTransparency = 1
				lbl.Font = if entrant and entrant.IsPlayer then Enum.Font.GothamBlack else Enum.Font.Code
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.TextSize = 11
				lbl.ZIndex = 28
				if not entrant then
					lbl.Text = "TBD"
					lbl.TextColor3 = Color3.fromRGB(100, 110, 130)
				else
					local etStr = if et then (if et > 90 then " (FOUL)" else string.format(" (%.2fs)", et)) else ""
					local seedTag = string.format("#%d ", entrant.Seed or 0)
					local prefix = if entrant.IsPlayer then (seedTag .. "[YOU] ") else seedTag
					lbl.Text = prefix .. entrant.Name .. etStr
					if isWinner then
						lbl.TextColor3 = Color3.fromRGB(85, 248, 145)
					elseif entrant.IsPlayer then
						lbl.TextColor3 = Color3.fromRGB(255, 228, 95)
					else
						lbl.TextColor3 = Color3.fromRGB(210, 222, 242)
					end
				end
				lbl.Parent = box
			end

			local winA = heat.Winner ~= nil and heat.A ~= nil and heat.Winner.Name == heat.A.Name and heat.Winner.Seed == heat.A.Seed
			local winB = heat.Winner ~= nil and heat.B ~= nil and heat.Winner.Name == heat.B.Name and heat.Winner.Seed == heat.B.Seed
			drawSlot(heat.A, heat.A_ET, winA, 4)
			drawSlot(heat.B, heat.B_ET, winB, bh - 26)
		end

		if bracketViewSide == "WINNERS" then
			bracketContent.CanvasSize = UDim2.fromOffset(728, 0)
			local colHeaders = { "WINNERS QF (1v8 • 4v5 • 2v7 • 3v6)", "WINNERS SEMIS", "WINNERS FINALS" }
			for ci, hText in ipairs(colHeaders) do
				local hdr = Instance.new("TextLabel")
				hdr.Size = UDim2.new(0, 224, 0, 20)
				hdr.Position = UDim2.new(0, 14 + (ci - 1) * 238, 0, 6)
				hdr.BackgroundTransparency = 1
				hdr.Font = Enum.Font.GothamBlack
				hdr.Text = hText
				hdr.TextColor3 = Color3.fromRGB(145, 230, 175)
				hdr.TextSize = 10
				hdr.ZIndex = 27
				hdr.Parent = bracketContent
			end
			local winners = b.Winners or b.Rounds or {}
			for hi, heat in ipairs(winners[1] or {}) do
				drawHeatBox(heat, 14, 30 + (hi - 1) * 66, 224, 58)
			end
			for hi, heat in ipairs(winners[2] or {}) do
				drawHeatBox(heat, 252, 64 + (hi - 1) * 132, 224, 58)
			end
			if winners[3] and winners[3][1] then
				drawHeatBox(winners[3][1], 490, 128, 224, 58)
			end
		elseif bracketViewSide == "LOSERS" then
			bracketContent.CanvasSize = UDim2.fromOffset(920, 0)
			local lHeaders = { "LOSERS R1", "LOSERS R2", "LOSERS SEMIFINAL", "LOSERS FINALS" }
			for ci, hText in ipairs(lHeaders) do
				local hdr = Instance.new("TextLabel")
				hdr.Size = UDim2.new(0, 212, 0, 20)
				hdr.Position = UDim2.new(0, 14 + (ci - 1) * 224, 0, 6)
				hdr.BackgroundTransparency = 1
				hdr.Font = Enum.Font.GothamBlack
				hdr.Text = hText
				hdr.TextColor3 = Color3.fromRGB(255, 165, 95)
				hdr.TextSize = 11
				hdr.ZIndex = 27
				hdr.Parent = bracketContent
			end
			local losers = b.Losers or {}
			for hi, heat in ipairs(losers[1] or {}) do
				drawHeatBox(heat, 14, 54 + (hi - 1) * 124, 212, 58)
			end
			for hi, heat in ipairs(losers[2] or {}) do
				drawHeatBox(heat, 238, 54 + (hi - 1) * 124, 212, 58)
			end
			if losers[3] and losers[3][1] then
				drawHeatBox(losers[3][1], 462, 116, 212, 58)
			end
			if losers[4] and losers[4][1] then
				drawHeatBox(losers[4][1], 686, 116, 212, 58)
			end
		else
			-- GRAND FINALS VIEW
			bracketContent.CanvasSize = UDim2.fromOffset(728, 0)
			local gfHeaders = { "GRAND FINALS (W vs L)", "BRACKET RESET (IF L WINS)", "TOURNAMENT CHAMPION" }
			for ci, hText in ipairs(gfHeaders) do
				local hdr = Instance.new("TextLabel")
				hdr.Size = UDim2.new(0, 224, 0, 20)
				hdr.Position = UDim2.new(0, 14 + (ci - 1) * 238, 0, 10)
				hdr.BackgroundTransparency = 1
				hdr.Font = Enum.Font.GothamBlack
				hdr.Text = hText
				hdr.TextColor3 = Color3.fromRGB(255, 220, 85)
				hdr.TextSize = 10
				hdr.ZIndex = 27
				hdr.Parent = bracketContent
			end

			local gf = b.GrandFinals or {}
			if gf[1] then
				drawHeatBox(gf[1], 14, 56, 224, 64)
			end
			if gf[2] then
				if b.BracketReset then
					drawHeatBox(gf[2], 252, 56, 224, 64)
				else
					local resetHint = Instance.new("TextLabel")
					resetHint.Size = UDim2.new(0, 224, 0, 64)
					resetHint.Position = UDim2.new(0, 252, 0, 56)
					resetHint.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
					resetHint.Font = Enum.Font.Code
					resetHint.TextWrapped = true
					resetHint.Text = "ONLY PLAYED IF LOSERS\nCHAMPION WINS GF1"
					resetHint.TextColor3 = Color3.fromRGB(130, 145, 175)
					resetHint.TextSize = 11
					resetHint.ZIndex = 27
					resetHint.Parent = bracketContent
					stroke(resetHint, Color3.fromRGB(48, 56, 78), 1)
				end
			end

			local champCard = Instance.new("Frame")
			champCard.Size = UDim2.new(0, 224, 0, 168)
			champCard.Position = UDim2.new(0, 490, 0, 56)
			champCard.BackgroundColor3 = if b.Status == "WON"
				then Color3.fromRGB(34, 62, 42)
				elseif b.Status == "ELIMINATED" then Color3.fromRGB(58, 28, 34)
				else Color3.fromRGB(24, 28, 42)
			champCard.ZIndex = 27
			champCard.Parent = bracketContent
			stroke(champCard, if b.Status == "WON" then Color3.fromRGB(255, 215, 65) else Color3.fromRGB(70, 82, 112), 1.5)

			local champLbl = Instance.new("TextLabel")
			champLbl.Size = UDim2.new(1, -16, 1, -16)
			champLbl.Position = UDim2.new(0, 8, 0, 8)
			champLbl.BackgroundTransparency = 1
			champLbl.Font = Enum.Font.GothamBold
			champLbl.TextWrapped = true
			champLbl.TextSize = 12
			champLbl.ZIndex = 28
			if b.Status == "WON" then
				local crateTxt = if b.CrateReward then ("\n" .. b.CrateReward.Label) else ""
				champLbl.Text = string.format("CHAMPION!\n#%d %s\nPRIZE: %s%s", b.Champion and b.Champion.Seed or 1, b.Champion and b.Champion.Name or "YOU", formatMoney(b.PrizePool), crateTxt)
				champLbl.TextColor3 = Color3.fromRGB(255, 232, 105)
			elseif b.Status == "ELIMINATED" then
				champLbl.Text = string.format("ELIMINATED (2 LOSSES)\nCHAMPION: %s\nUpgrade & try again!", b.Champion and b.Champion.Name or "Rival")
				champLbl.TextColor3 = Color3.fromRGB(255, 145, 150)
			else
				champLbl.Text = string.format(
					"DOUBLE-ELIMINATION\nNEXT: %s\nWin the cup for %s\n+ %s!",
					b.ActiveStageLabel or "HEAT",
					formatMoney(b.PrizePool),
					b.CrateName or "Bonus Crate"
				)
				champLbl.TextColor3 = Color3.fromRGB(185, 215, 248)
			end
			champLbl.Parent = champCard

			-- Replay button if this tournament has a saved Finals replay
			if b.LastFinalsReplayId and callbacks.OnWatchTournamentReplay then
				local matchingReplay: any = nil
				for _, rp in ipairs(savedReplays) do
					if rp.Id == b.LastFinalsReplayId then
						matchingReplay = rp
						break
					end
				end
				if matchingReplay then
					local watchBtn = Instance.new("TextButton")
					watchBtn.Size = UDim2.new(0, 224, 0, 44)
					watchBtn.Position = UDim2.new(0, 14, 0, 144)
					watchBtn.BackgroundColor3 = Color3.fromRGB(68, 125, 235)
					watchBtn.Font = Enum.Font.GothamBlack
					watchBtn.Text = "WATCH FINALS REPLAY"
					watchBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
					watchBtn.TextSize = 13
					watchBtn.ZIndex = 27
					watchBtn.Parent = bracketContent
					stroke(watchBtn, Color3.fromRGB(145, 200, 255), 1.5)
					watchBtn.Activated:Connect(function()
						bracketBackdrop.Visible = false
						panel.Visible = false
						activeTab = nil
						if updateDockHighlights then
							updateDockHighlights()
						end
						callbacks.OnWatchTournamentReplay(matchingReplay)
					end)
				end
			end
		end

		-- Footer action buttons (percentage widths so they fit portrait & landscape cleanly)
		bracketPrimaryBtn = nil
		if b.Status == "ACTIVE" then
			local stageBtnLabel = if b.ActiveStageLabel then ("RACE " .. b.ActiveStageLabel .. "!") else "RACE NEXT HEAT!"
			local raceBtn = Instance.new("TextButton")
			raceBtn.Size = UDim2.new(0.45, -4, 0, 44)
			raceBtn.Position = UDim2.new(0, 0, 0, 4)
			raceBtn.BackgroundColor3 = Color3.fromRGB(45, 185, 95)
			raceBtn.Font = Enum.Font.GothamBlack
			raceBtn.Text = stageBtnLabel
			raceBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			raceBtn.TextScaled = true
			raceBtn.ZIndex = 27
			raceBtn.Parent = bracketFooter
			corner(raceBtn, 9)
			local rTc = Instance.new("UITextSizeConstraint")
			rTc.MinTextSize = 10
			rTc.MaxTextSize = 15
			rTc.Parent = raceBtn
			bracketPrimaryBtn = raceBtn
			raceBtn.Activated:Connect(function()
				bracketBackdrop.Visible = false
				panel.Visible = false
				activeTab = nil
				if updateDockHighlights then
					updateDockHighlights()
				end
				if callbacks.OnRaceTournamentHeat then
					callbacks.OnRaceTournamentHeat(isAutoTrans)
				end
			end)

			local transBtn = Instance.new("TextButton")
			transBtn.Size = UDim2.new(0.27, -4, 0, 44)
			transBtn.Position = UDim2.new(0.46, 0, 0, 4)
			transBtn.BackgroundColor3 = Color3.fromRGB(45, 52, 74)
			transBtn.Font = Enum.Font.GothamBold
			transBtn.Text = if isAutoTrans then "TRANS: AUTO" else "TRANS: MANUAL"
			transBtn.TextColor3 = Color3.fromRGB(255, 220, 105)
			transBtn.TextScaled = true
			transBtn.ZIndex = 27
			transBtn.Parent = bracketFooter
			corner(transBtn, 9)
			local tTc = Instance.new("UITextSizeConstraint")
			tTc.MinTextSize = 9
			tTc.MaxTextSize = 13
			tTc.Parent = transBtn
			transBtn.Activated:Connect(function()
				isAutoTrans = not isAutoTrans
				renderBracketModal()
				if InputResponsive.GetState().InputMode == "Gamepad" and bracketPrimaryBtn then
					GuiService.SelectedObject = bracketPrimaryBtn
				end
			end)

			local abBtn = Instance.new("TextButton")
			abBtn.Size = UDim2.new(0.26, 0, 0, 44)
			abBtn.Position = UDim2.new(0.74, 0, 0, 4)
			abBtn.BackgroundColor3 = Color3.fromRGB(140, 48, 58)
			abBtn.Font = Enum.Font.GothamBlack
			abBtn.Text = "ABANDON"
			abBtn.TextColor3 = Color3.fromRGB(255, 235, 235)
			abBtn.TextScaled = true
			abBtn.ZIndex = 27
			abBtn.Parent = bracketFooter
			corner(abBtn, 9)
			local aTc = Instance.new("UITextSizeConstraint")
			aTc.MinTextSize = 9
			aTc.MaxTextSize = 12
			aTc.Parent = abBtn
			abBtn.Activated:Connect(function()
				bracketBackdrop.Visible = false
				if callbacks.OnAbandonTournament then
					callbacks.OnAbandonTournament()
				end
			end)
		else
			local doneBtn = Instance.new("TextButton")
			doneBtn.Size = UDim2.new(0.5, 0, 0, 44)
			doneBtn.Position = UDim2.new(0.25, 0, 0, 4)
			doneBtn.BackgroundColor3 = Color3.fromRGB(58, 118, 220)
			doneBtn.Font = Enum.Font.GothamBlack
			doneBtn.Text = "CLOSE BRACKET"
			doneBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			doneBtn.TextSize = 15
			doneBtn.ZIndex = 27
			doneBtn.Parent = bracketFooter
			corner(doneBtn, 9)
			bracketPrimaryBtn = doneBtn
			doneBtn.Activated:Connect(function()
				bracketBackdrop.Visible = false
			end)
		end
	end

	-----------------------------------------------------------------
	-- ADAPTIVE SLIDE-OVER PANEL / PORTRAIT BOTTOM SHEET
	-----------------------------------------------------------------
	panel = Instance.new("Frame")
	panel.Name = "SidePanel"
	panel.Size = UDim2.new(0, 420, 1, -150)
	panel.Position = UDim2.new(1, -420, 0, 70)
	panel.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	panel.BackgroundTransparency = 0.06
	panel.Visible = false
	panel.Parent = safeRoot
	corner(panel, 12)
	stroke(panel, Color3.fromRGB(68, 82, 114), 2)

	local panelTitle = Instance.new("TextLabel")
	panelTitle.Size = UDim2.new(1, -56, 0, 36)
	panelTitle.Position = UDim2.new(0, 14, 0, 6)
	panelTitle.BackgroundTransparency = 1
	panelTitle.Font = Enum.Font.GothamBlack
	panelTitle.TextXAlignment = Enum.TextXAlignment.Left
	panelTitle.TextTruncate = Enum.TextTruncate.AtEnd
	panelTitle.Text = "MENU"
	panelTitle.TextColor3 = Color3.fromRGB(255, 215, 75)
	panelTitle.TextSize = 18
	panelTitle.Parent = panel

	local closePanelBtn = Instance.new("TextButton")
	closePanelBtn.Size = UDim2.new(0, 36, 0, 34)
	closePanelBtn.Position = UDim2.new(1, -44, 0, 7)
	closePanelBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 72)
	closePanelBtn.Font = Enum.Font.GothamBlack
	closePanelBtn.Text = "X"
	closePanelBtn.TextColor3 = Color3.fromRGB(240, 240, 245)
	closePanelBtn.TextSize = 16
	closePanelBtn.Parent = panel
	corner(closePanelBtn, 8)

	local panelBody = Instance.new("ScrollingFrame")
	panelBody.Size = UDim2.new(1, -20, 1, -54)
	panelBody.Position = UDim2.new(0, 10, 0, 46)
	panelBody.BackgroundTransparency = 1
	panelBody.BorderSizePixel = 0
	panelBody.ScrollBarThickness = 6
	panelBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panelBody.CanvasSize = UDim2.new(0, 0, 0, 0)
	panelBody.Parent = panel

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 10)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = panelBody

	local bodyPad = Instance.new("UIPadding")
	bodyPad.PaddingBottom = UDim.new(0, 14)
	bodyPad.PaddingRight = UDim.new(0, 4)
	bodyPad.Parent = panelBody

	local function clearBody()
		for _, child in ipairs(panelBody:GetChildren()) do
			if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
				child:Destroy()
			end
		end
	end

	-----------------------------------------------------------------
	-- PANEL CONTENT BUILDERS
	-----------------------------------------------------------------
	local renderActivePanel: () -> ()

	local function buildStoryPanel()
		panelTitle.Text = "STORY: STREET TO APEX"

		local story = currentProfile.Story or {}
		local unlockedChapter = tonumber(story.CurrentChapter) or 1
		local completedMap = story.CompletedEvents or {}
		local rep = tonumber(story.Reputation) or 0

		local clearedCount = 0
		for _, ch in ipairs(GameConfig.STORY_CHAPTERS) do
			for _, ev in ipairs(ch.Events or {}) do
				if completedMap[ev.Id] then
					clearedCount += 1
				end
			end
		end
		local totalEvents = GameConfig.GetStoryTotalEvents()

		-- Campaign Progress Summary Card
		local progCard = Instance.new("Frame")
		progCard.Size = UDim2.new(1, -4, 0, 56)
		progCard.BackgroundColor3 = Color3.fromRGB(22, 30, 48)
		progCard.Parent = panelBody
		corner(progCard, 9)
		stroke(progCard, Color3.fromRGB(245, 190, 55), 1.5)

		local pTitle = Instance.new("TextLabel")
		pTitle.Size = UDim2.new(1, -20, 0, 24)
		pTitle.Position = UDim2.new(0, 10, 0, 6)
		pTitle.BackgroundTransparency = 1
		pTitle.Font = Enum.Font.GothamBlack
		pTitle.TextXAlignment = Enum.TextXAlignment.Left
		pTitle.Text = string.format("CAMPAIGN: CH %d / 5  •  %d / %d EVENTS", math.min(5, unlockedChapter), clearedCount, totalEvents)
		pTitle.TextColor3 = Color3.fromRGB(255, 225, 90)
		pTitle.TextSize = 13
		pTitle.Parent = progCard

		local pRep = Instance.new("TextLabel")
		pRep.Size = UDim2.new(1, -20, 0, 20)
		pRep.Position = UDim2.new(0, 10, 0, 30)
		pRep.BackgroundTransparency = 1
		pRep.Font = Enum.Font.Code
		pRep.TextXAlignment = Enum.TextXAlignment.Left
		pRep.Text = string.format("STREET REPUTATION: %d REP  |  TRANS: %s", rep, if isAutoTrans then "AUTO" else "MANUAL")
		pRep.TextColor3 = Color3.fromRGB(150, 220, 255)
		pRep.TextSize = 11
		pRep.Parent = progCard

		local transToggle = Instance.new("TextButton")
		transToggle.Size = UDim2.new(0, 88, 0, 22)
		transToggle.Position = UDim2.new(1, -96, 1, -26)
		transToggle.BackgroundColor3 = Color3.fromRGB(48, 56, 78)
		transToggle.Font = Enum.Font.GothamBold
		transToggle.Text = if isAutoTrans then "AUTO" else "MANUAL"
		transToggle.TextColor3 = Color3.fromRGB(255, 225, 105)
		transToggle.TextSize = 10
		transToggle.Parent = progCard
		corner(transToggle, 5)
		transToggle.Activated:Connect(function()
			isAutoTrans = not isAutoTrans
			renderActivePanel()
		end)

		-- Story Sub-View Toggle: CHAPTER MAP vs COLLECTION LOG (12 Hidden Collectibles)
		local colMap = story.Collectibles or {}
		local foundCols = 0
		for _, c in ipairs(GameConfig.STORY_COLLECTIBLES or {}) do
			if colMap[c.Id] then
				foundCols += 1
			end
		end
		local totalCols = #(GameConfig.STORY_COLLECTIBLES or {})

		local modeRow = Instance.new("Frame")
		modeRow.Size = UDim2.new(1, -4, 0, 36)
		modeRow.BackgroundTransparency = 1
		modeRow.Parent = panelBody

		local mapBtn = Instance.new("TextButton")
		mapBtn.Size = UDim2.new(0.49, 0, 1, 0)
		mapBtn.Position = UDim2.new(0, 0, 0, 0)
		mapBtn.BackgroundColor3 = if storyViewMode == "MAP" then Color3.fromRGB(58, 138, 235) else Color3.fromRGB(30, 36, 52)
		mapBtn.Font = Enum.Font.GothamBlack
		mapBtn.Text = "CHAPTER MAP"
		mapBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		mapBtn.TextSize = 11
		mapBtn.Parent = modeRow
		mapBtn.Activated:Connect(function()
			storyViewMode = "MAP"
			renderActivePanel()
		end)

		local colBtn = Instance.new("TextButton")
		colBtn.Size = UDim2.new(0.49, 0, 1, 0)
		colBtn.Position = UDim2.new(0.51, 0, 0, 0)
		colBtn.BackgroundColor3 = if storyViewMode == "COLLECTION" then Color3.fromRGB(225, 165, 45) else Color3.fromRGB(30, 36, 52)
		colBtn.Font = Enum.Font.GothamBlack
		colBtn.Text = string.format("COLLECTION LOG (%d/%d)", foundCols, totalCols)
		colBtn.TextColor3 = if storyViewMode == "COLLECTION" then Color3.fromRGB(16, 18, 26) else Color3.fromRGB(255, 225, 120)
		colBtn.TextSize = 11
		colBtn.Parent = modeRow
		colBtn.Activated:Connect(function()
			storyViewMode = "COLLECTION"
			renderActivePanel()
		end)

		if storyViewMode == "COLLECTION" then
			for _, col in ipairs(GameConfig.STORY_COLLECTIBLES or {}) do
				local unlocked = colMap[col.Id] == true
				local cCard = Instance.new("Frame")
				cCard.Size = UDim2.new(1, -4, 0, 58)
				cCard.BackgroundColor3 = if unlocked then Color3.fromRGB(24, 34, 48) else Color3.fromRGB(16, 19, 28)
				cCard.Parent = panelBody
				local bCol = if unlocked
					then Color3.fromRGB(col.BadgeColor[1], col.BadgeColor[2], col.BadgeColor[3])
					else Color3.fromRGB(48, 54, 72)
				stroke(cCard, bCol, if unlocked then 2 else 1)

				local badge = Instance.new("TextLabel")
				badge.Size = UDim2.fromOffset(42, 42)
				badge.Position = UDim2.fromOffset(8, 8)
				badge.BackgroundColor3 = if unlocked then bCol else Color3.fromRGB(30, 34, 46)
				badge.Font = Enum.Font.GothamBlack
				badge.Text = if unlocked then "★" else "?"
				badge.TextColor3 = if unlocked then Color3.fromRGB(16, 18, 26) else Color3.fromRGB(115, 125, 148)
				badge.TextSize = 18
				badge.Parent = cCard

				local cTitle = Instance.new("TextLabel")
				cTitle.Size = UDim2.new(1, -64, 0, 22)
				cTitle.Position = UDim2.fromOffset(58, 6)
				cTitle.BackgroundTransparency = 1
				cTitle.Font = Enum.Font.GothamBlack
				cTitle.TextXAlignment = Enum.TextXAlignment.Left
				cTitle.TextTruncate = Enum.TextTruncate.AtEnd
				cTitle.Text = if unlocked
					then string.format("[%s] %s", tostring(col.Category or "BADGE"), col.Name)
					else string.format("[%s] ??? (LOCKED)", tostring(col.Category or "SECRET"))
				cTitle.TextColor3 = if unlocked then Color3.fromRGB(255, 232, 115) else Color3.fromRGB(150, 160, 185)
				cTitle.TextSize = 12
				cTitle.Parent = cCard

				local cHint = Instance.new("TextLabel")
				cHint.Size = UDim2.new(1, -64, 0, 26)
				cHint.Position = UDim2.fromOffset(58, 28)
				cHint.BackgroundTransparency = 1
				cHint.Font = Enum.Font.Code
				cHint.TextXAlignment = Enum.TextXAlignment.Left
				cHint.TextWrapped = true
				cHint.Text = tostring(col.Hint or "Secret Story milestone.")
				cHint.TextColor3 = if unlocked then Color3.fromRGB(145, 235, 180) else Color3.fromRGB(125, 138, 165)
				cHint.TextSize = 10
				cHint.Parent = cCard
			end
			return
		end

		-- 5 Chapter Map Selector Pills
		local chRow = Instance.new("Frame")
		chRow.Size = UDim2.new(1, -4, 0, 36)
		chRow.BackgroundTransparency = 1
		chRow.Parent = panelBody

		for idx, ch in ipairs(GameConfig.STORY_CHAPTERS) do
			local isUnlocked = ch.Index <= unlockedChapter
			local isSel = (selectedStoryChapterIdx == idx)
			local cb = Instance.new("TextButton")
			cb.Size = UDim2.new(0.188, 0, 1, 0)
			cb.Position = UDim2.new((idx - 1) * 0.203, 0, 0, 0)
			cb.BackgroundColor3 = if not isUnlocked
				then Color3.fromRGB(32, 34, 44)
				elseif isSel then Color3.fromRGB(ch.BadgeColor[1], ch.BadgeColor[2], ch.BadgeColor[3])
				else Color3.fromRGB(36, 44, 64)
			cb.Font = Enum.Font.GothamBlack
			cb.Text = if isUnlocked then ("CH " .. ch.Index) else ("LOCK " .. ch.Index)
			cb.TextColor3 = if not isUnlocked
				then Color3.fromRGB(125, 130, 145)
				elseif isSel then Color3.fromRGB(16, 18, 26)
				else Color3.fromRGB(215, 226, 248)
			cb.TextSize = 11
			cb.Parent = chRow
			corner(cb, 7)
			cb.Activated:Connect(function()
				selectedStoryChapterIdx = idx
				renderActivePanel()
			end)
		end

		local chapter = GameConfig.STORY_CHAPTERS[selectedStoryChapterIdx] or GameConfig.STORY_CHAPTERS[1]
		if not chapter then
			return
		end
		local chapterUnlocked = chapter.Index <= unlockedChapter

		-- Selected Chapter Header Card
		local chBanner = Instance.new("Frame")
		chBanner.Size = UDim2.new(1, -4, 0, 58)
		chBanner.BackgroundColor3 = Color3.fromRGB(24, 30, 46)
		chBanner.Parent = panelBody
		corner(chBanner, 9)
		stroke(chBanner, Color3.fromRGB(chapter.BadgeColor[1], chapter.BadgeColor[2], chapter.BadgeColor[3]), 1.5)

		local cTitle = Instance.new("TextLabel")
		cTitle.Size = UDim2.new(1, -20, 0, 24)
		cTitle.Position = UDim2.new(0, 10, 0, 6)
		cTitle.BackgroundTransparency = 1
		cTitle.Font = Enum.Font.GothamBlack
		cTitle.TextXAlignment = Enum.TextXAlignment.Left
		cTitle.Text = string.upper(chapter.Title) .. " — " .. chapter.Subtitle
		cTitle.TextColor3 = Color3.fromRGB(248, 250, 255)
		cTitle.TextSize = 14
		cTitle.Parent = chBanner

		local cMeta = Instance.new("TextLabel")
		cMeta.Size = UDim2.new(1, -20, 0, 20)
		cMeta.Position = UDim2.new(0, 10, 0, 32)
		cMeta.BackgroundTransparency = 1
		cMeta.Font = Enum.Font.Code
		cMeta.TextXAlignment = Enum.TextXAlignment.Left
		cMeta.Text = string.format("RIVAL CREW: %s  |  %s", string.upper(chapter.BossCrew), if chapterUnlocked then "UNLOCKED" else "BEAT PREV BOSS TO UNLOCK")
		cMeta.TextColor3 = if chapterUnlocked then Color3.fromRGB(130, 235, 165) else Color3.fromRGB(255, 130, 135)
		cMeta.TextSize = 11
		cMeta.Parent = chBanner

		-- Chapter Events List
		for evIdx, ev in ipairs(chapter.Events or {}) do
			local cleared = completedMap[ev.Id] == true
			local prereqMet = (ev.PrereqEventId == nil) or (completedMap[ev.PrereqEventId] == true)
			local evUnlocked = chapterUnlocked and prereqMet
			local opp = GameConfig.GetOpponentById(ev.OpponentId)
			local isBo3Active = (activeStorySeries ~= nil and activeStorySeries.EventId == ev.Id)

			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -4, 0, 102)
			card.BackgroundColor3 = if cleared
				then Color3.fromRGB(22, 42, 38)
				elseif evUnlocked then Color3.fromRGB(24, 30, 46)
				else Color3.fromRGB(20, 22, 30)
			card.Parent = panelBody
			corner(card, 9)
			stroke(
				card,
				if cleared then Color3.fromRGB(70, 210, 130)
				elseif ev.Type == "BOSS_BO3" or ev.Type == "PINK_SLIP" then Color3.fromRGB(248, 195, 55)
				elseif evUnlocked then Color3.fromRGB(75, 96, 138)
				else Color3.fromRGB(44, 48, 60),
				1.5
			)

			local eName = Instance.new("TextLabel")
			eName.Size = UDim2.new(0.66, 0, 0, 22)
			eName.Position = UDim2.new(0, 10, 0, 6)
			eName.BackgroundTransparency = 1
			eName.Font = Enum.Font.GothamBlack
			eName.TextXAlignment = Enum.TextXAlignment.Left
			eName.Text = string.format("%d. %s", evIdx, ev.Name)
			eName.TextColor3 = if evUnlocked then Color3.fromRGB(245, 248, 255) else Color3.fromRGB(130, 138, 155)
			eName.TextSize = 14
			eName.Parent = card

			local ruleText = if ev.Challenge and ev.Challenge.Label then ev.Challenge.Label else (ev.DistanceName .. " SHOWDOWN")
			if isBo3Active then
				ruleText = string.format("BO3 ACTIVE: YOU %d - %d BOSS", activeStorySeries.PlayerWins or 0, activeStorySeries.BossWins or 0)
			end
			local ruleBadge = Instance.new("TextLabel")
			ruleBadge.Size = UDim2.new(0.64, 0, 0, 18)
			ruleBadge.Position = UDim2.new(0, 10, 0, 30)
			ruleBadge.BackgroundColor3 = if ev.Type == "PINK_SLIP"
				then Color3.fromRGB(215, 70, 195)
				elseif ev.Type == "BOSS_BO3" then Color3.fromRGB(245, 165, 40)
				elseif ev.Type == "SHOWDOWN" then Color3.fromRGB(52, 92, 145)
				else Color3.fromRGB(65, 155, 175)
			ruleBadge.Font = Enum.Font.GothamBlack
			ruleBadge.Text = ruleText
			ruleBadge.TextColor3 = Color3.fromRGB(16, 18, 26)
			ruleBadge.TextSize = 10
			ruleBadge.Parent = card
			corner(ruleBadge, 5)

			local rivalLbl = Instance.new("TextLabel")
			rivalLbl.Size = UDim2.new(0.66, 0, 0, 18)
			rivalLbl.Position = UDim2.new(0, 10, 0, 52)
			rivalLbl.BackgroundTransparency = 1
			rivalLbl.Font = Enum.Font.Code
			rivalLbl.TextXAlignment = Enum.TextXAlignment.Left
			rivalLbl.Text = string.format("VS %s (%s)", opp.Name, ev.DistanceName)
			rivalLbl.TextColor3 = Color3.fromRGB(170, 195, 232)
			rivalLbl.TextSize = 11
			rivalLbl.Parent = card

			local extra = ""
			if ev.RewardCarId then
				local bCar = GameConfig.GetCarById(ev.RewardCarId)
				local claimed = story.ClaimedBossCars and story.ClaimedBossCars[ev.RewardCarId]
				extra = if claimed then " | CAR WON" else (" | WIN " .. bCar.Name)
			elseif ev.UnlockTrackId then
				local uTrk = GameConfig.GetTrackById(ev.UnlockTrackId)
				extra = " | UNLOCKS " .. (uTrk.ShortName or uTrk.Name)
			end

			local rewLbl = Instance.new("TextLabel")
			rewLbl.Size = UDim2.new(0.68, 0, 0, 20)
			rewLbl.Position = UDim2.new(0, 10, 0, 74)
			rewLbl.BackgroundTransparency = 1
			rewLbl.Font = Enum.Font.Code
			rewLbl.TextXAlignment = Enum.TextXAlignment.Left
			rewLbl.TextTruncate = Enum.TextTruncate.AtEnd
			rewLbl.Text = string.format("%s + %d REP%s", formatMoney(ev.CashReward or 0), ev.RepReward or 0, extra)
			rewLbl.TextColor3 = Color3.fromRGB(130, 240, 165)
			rewLbl.TextSize = 11
			rewLbl.Parent = card

			local btn = Instance.new("TextButton")
			btn.AnchorPoint = Vector2.new(1, 0.5)
			btn.Size = UDim2.new(0.28, 0, 0, 48)
			btn.Position = UDim2.new(1, -8, 0.5, 0)
			btn.Font = Enum.Font.GothamBlack
			btn.TextSize = 12
			btn.Parent = card
			corner(btn, 8)

			if not evUnlocked then
				btn.BackgroundColor3 = Color3.fromRGB(48, 52, 64)
				btn.Text = "LOCKED"
				btn.TextColor3 = Color3.fromRGB(135, 142, 160)
			elseif isBo3Active then
				btn.BackgroundColor3 = Color3.fromRGB(245, 165, 35)
				btn.Text = "NEXT\nHEAT!"
				btn.TextColor3 = Color3.fromRGB(18, 20, 26)
			elseif cleared then
				btn.BackgroundColor3 = Color3.fromRGB(52, 118, 205)
				btn.Text = "CLEARED\nREPLAY"
				btn.TextColor3 = Color3.fromRGB(255, 255, 255)
			else
				btn.BackgroundColor3 = Color3.fromRGB(45, 185, 95)
				btn.Text = "RACE!"
				btn.TextColor3 = Color3.fromRGB(255, 255, 255)
			end

			btn.Activated:Connect(function()
				if evUnlocked and callbacks.OnStartStoryEvent then
					panel.Visible = false
					activeTab = nil
					callbacks.OnStartStoryEvent(ev.Id, isAutoTrans)
				end
			end)
		end
	end

	local function buildRacePanel()
		panelTitle.Text = "RACE HUB: LEAGUES & BRACKETS"

		local activeTrack = GameConfig.GetTrackById(selectedTrackId)
		if not GameConfig.TrackSupportsDistance(activeTrack.Id, selectedDistance) then
			selectedDistance = GameConfig.GetTrackDefaultDistance(activeTrack.Id)
		end

		-- Sub-mode tabs: LEAGUES (30) | QUICK | TOURNEY | GHOSTS
		local subTabRow = Instance.new("Frame")
		subTabRow.Size = UDim2.new(1, -4, 0, 36)
		subTabRow.BackgroundTransparency = 1
		subTabRow.Parent = panelBody

		local subTabs = {
			{ Id = "LEAGUES", Label = "LEAGUES" },
			{ Id = "QUICK", Label = "QUICK" },
			{ Id = "TOURNAMENTS", Label = "TOURNEY" },
			{ Id = "GHOSTS", Label = "GHOSTS" },
		}
		for idx, st in ipairs(subTabs) do
			local isAct = (selectedRaceSubTab == st.Id)
			local sb = Instance.new("TextButton")
			sb.Size = UDim2.new(0.24, 0, 1, 0)
			sb.Position = UDim2.new((idx - 1) * 0.253, 0, 0, 0)
			sb.BackgroundColor3 = if isAct then Color3.fromRGB(245, 175, 45) else Color3.fromRGB(30, 36, 52)
			sb.Font = Enum.Font.GothamBlack
			sb.Text = st.Label
			sb.TextColor3 = if isAct then Color3.fromRGB(18, 20, 28) else Color3.fromRGB(210, 222, 245)
			sb.TextSize = 11
			sb.Parent = subTabRow
			corner(sb, 8)
			sb.Activated:Connect(function()
				selectedRaceSubTab = st.Id :: any
				if st.Id == "GHOSTS" then
					lastGhostQueryKey = ""
				end
				renderActivePanel()
			end)
		end

		-- Shared Track/Distance/Transmission picker for LEAGUES & QUICK RACE
		if selectedRaceSubTab ~= "TOURNAMENTS" then
			local trkGrid = Instance.new("Frame")
			trkGrid.Size = UDim2.new(1, -4, 0, 112)
			trkGrid.BackgroundTransparency = 1
			trkGrid.Parent = panelBody

			for idx, trk in ipairs(GameConfig.TRACKS) do
				local col = (idx - 1) % 2
				local row = math.floor((idx - 1) / 2)
				local isSel = (trk.Id == activeTrack.Id)
				local tb = Instance.new("TextButton")
				tb.Size = UDim2.new(0.49, 0, 0, 33)
				tb.Position = UDim2.new(col * 0.51, 0, 0, row * 37)
				tb.BackgroundColor3 = if isSel then Color3.fromRGB(45, 92, 145) else Color3.fromRGB(28, 34, 50)
				tb.Font = Enum.Font.GothamBold
				tb.Text = string.format("%s (%.2fx)", trk.ShortName or trk.Name, trk.GripMult or 1.0)
				tb.TextColor3 = if isSel then Color3.fromRGB(255, 240, 145) else Color3.fromRGB(205, 218, 240)
				tb.TextSize = 11
				tb.Parent = trkGrid
				corner(tb, 7)
				if isSel then
					stroke(tb, Color3.fromRGB(115, 205, 255), 1.5)
				end
				tb.Activated:Connect(function()
					selectedTrackId = trk.Id
					if not GameConfig.TrackSupportsDistance(trk.Id, selectedDistance) then
						selectedDistance = GameConfig.GetTrackDefaultDistance(trk.Id)
					end
					if callbacks.OnSelectTrack then
						callbacks.OnSelectTrack(trk.Id)
					end
					renderActivePanel()
				end)
			end

			local trkInfo = Instance.new("TextLabel")
			trkInfo.Size = UDim2.new(1, -4, 0, 24)
			trkInfo.BackgroundColor3 = Color3.fromRGB(20, 25, 38)
			trkInfo.Font = Enum.Font.Code
			trkInfo.Text = string.format(
				"GRIP %.2fx | AIR %.2fx | AERO %.2fx | %s",
				activeTrack.GripMult or 1.0,
				activeTrack.AirDensity or 1.0,
				activeTrack.AeroMult or 1.0,
				string.upper(activeTrack.Weather or "Clear")
			)
			trkInfo.TextColor3 = Color3.fromRGB(155, 220, 255)
			trkInfo.TextSize = 11
			trkInfo.Parent = panelBody
			corner(trkInfo, 6)

			local distRow = Instance.new("Frame")
			distRow.Size = UDim2.new(1, -4, 0, 34)
			distRow.BackgroundTransparency = 1
			distRow.Parent = panelBody

			local distCount = math.max(1, #activeTrack.Distances)
			local btnW = (1 / distCount) - 0.02
			for idx, dName in ipairs(activeTrack.Distances) do
				local isActive = (dName == selectedDistance)
				local db = Instance.new("TextButton")
				db.Size = UDim2.new(btnW, 0, 1, 0)
				db.Position = UDim2.new((idx - 1) * (1 / distCount), 0, 0, 0)
				db.BackgroundColor3 = if isActive then Color3.fromRGB(240, 168, 40) else Color3.fromRGB(32, 38, 56)
				db.Font = Enum.Font.GothamBlack
				db.Text = string.upper(dName)
				db.TextColor3 = if isActive then Color3.fromRGB(18, 20, 28) else Color3.fromRGB(205, 218, 240)
				db.TextSize = 12
				db.Parent = distRow
				corner(db, 7)
				db.Activated:Connect(function()
					selectedDistance = dName
					renderActivePanel()
				end)
			end

			local transBtn = Instance.new("TextButton")
			transBtn.Size = UDim2.new(1, -4, 0, 34)
			transBtn.BackgroundColor3 = Color3.fromRGB(42, 48, 68)
			transBtn.Font = Enum.Font.GothamBold
			transBtn.Text = if isAutoTrans then "TRANSMISSION: EASY AUTO" else "TRANSMISSION: MANUAL SHIFT (PCR)"
			transBtn.TextColor3 = Color3.fromRGB(255, 220, 105)
			transBtn.TextSize = 12
			transBtn.Parent = panelBody
			corner(transBtn, 8)
			transBtn.Activated:Connect(function()
				isAutoTrans = not isAutoTrans
				renderActivePanel()
			end)

			-- Optional Dynamic Weather Override Selector (DEFAULT / CLEAR / RAIN -15% GRIP / NIGHT)
			local weatherRow = Instance.new("Frame")
			weatherRow.Size = UDim2.new(1, -4, 0, 34)
			weatherRow.BackgroundTransparency = 1
			weatherRow.Parent = panelBody

			local wPresets = GameConfig.WEATHER_PRESETS or { "Default", "Clear", "Rain", "Night" }
			local wCount = #wPresets
			for wi, wName in ipairs(wPresets) do
				local isSelW = (selectedWeatherOverride == wName)
				local wb = Instance.new("TextButton")
				wb.Size = UDim2.new((1 / wCount) - 0.015, 0, 1, 0)
				wb.Position = UDim2.new((wi - 1) * (1 / wCount), 0, 0, 0)
				wb.BackgroundColor3 = if isSelW
					then (if wName == "Rain"
						then Color3.fromRGB(68, 150, 235)
						elseif wName == "Night" then Color3.fromRGB(145, 92, 235)
						elseif wName == "Clear" then Color3.fromRGB(245, 195, 55)
						else Color3.fromRGB(70, 185, 115))
					else Color3.fromRGB(28, 34, 50)
				wb.Font = Enum.Font.GothamBlack
				wb.Text = if wName == "Rain" then "RAIN (-15%)" else string.upper(wName)
				wb.TextColor3 = if isSelW then Color3.fromRGB(16, 18, 26) else Color3.fromRGB(190, 206, 232)
				wb.TextSize = 10
				wb.Parent = weatherRow
				wb.Activated:Connect(function()
					selectedWeatherOverride = wName
					renderActivePanel()
				end)
			end
		end

		-----------------------------------------------------------------
		-- SUB-TAB 1: CLASS-MATCHED QUICK RACE (±30 Rating)
		-----------------------------------------------------------------
		if selectedRaceSubTab == "GHOSTS" then
			local qKey = activeTrack.Id .. "|" .. selectedDistance
			if lastGhostQueryKey ~= qKey and callbacks.OnRequestGhosts then
				lastGhostQueryKey = qKey
				callbacks.OnRequestGhosts(activeTrack.Id, selectedDistance)
			end

			local gHdr = Instance.new("TextLabel")
			gHdr.Size = UDim2.new(1, -4, 0, 26)
			gHdr.BackgroundTransparency = 1
			gHdr.Font = Enum.Font.GothamBlack
			gHdr.TextXAlignment = Enum.TextXAlignment.Left
			gHdr.Text = string.format("COMMUNITY GHOSTS • %s (%s)", string.upper(activeTrack.ShortName or activeTrack.Name), selectedDistance)
			gHdr.TextColor3 = Color3.fromRGB(115, 232, 255)
			gHdr.TextSize = 12
			gHdr.Parent = panelBody

			if #communityGhosts == 0 then
				local emptyG = Instance.new("TextLabel")
				emptyG.Size = UDim2.new(1, -4, 0, 52)
				emptyG.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
				emptyG.Font = Enum.Font.Code
				emptyG.TextWrapped = true
				emptyG.Text = "No Community Ghosts saved on this track & distance yet.\nComplete any clean solo pass to post the first ghost!"
				emptyG.TextColor3 = Color3.fromRGB(155, 175, 208)
				emptyG.TextSize = 11
				emptyG.Parent = panelBody
				stroke(emptyG, Color3.fromRGB(52, 74, 108), 1)
			else
				for gi, g in ipairs(communityGhosts) do
					local gCard = Instance.new("Frame")
					gCard.Size = UDim2.new(1, -4, 0, 62)
					gCard.BackgroundColor3 = Color3.fromRGB(18, 28, 44)
					gCard.Parent = panelBody
					stroke(gCard, Color3.fromRGB(78, 198, 245), 1.5)

					local gName = Instance.new("TextLabel")
					gName.Size = UDim2.new(0.68, 0, 0, 22)
					gName.Position = UDim2.fromOffset(10, 6)
					gName.BackgroundTransparency = 1
					gName.Font = Enum.Font.GothamBlack
					gName.TextXAlignment = Enum.TextXAlignment.Left
					gName.TextTruncate = Enum.TextTruncate.AtEnd
					gName.Text = string.format("#%d %s [%s]", gi, tostring(g.DisplayName or "Racer"), tostring(g.ClassLetter or "D"))
					gName.TextColor3 = Color3.fromRGB(125, 238, 255)
					gName.TextSize = 13
					gName.Parent = gCard

					local gMeta = Instance.new("TextLabel")
					gMeta.Size = UDim2.new(0.68, 0, 0, 26)
					gMeta.Position = UDim2.fromOffset(10, 28)
					gMeta.BackgroundTransparency = 1
					gMeta.Font = Enum.Font.Code
					gMeta.TextXAlignment = Enum.TextXAlignment.Left
					gMeta.TextTruncate = Enum.TextTruncate.AtEnd
					gMeta.Text = string.format("%.3fs @ %.1f MPH • %s", tonumber(g.ET) or 0, tonumber(g.TrapMPH) or 0, tostring(g.CarName or "Car"))
					gMeta.TextColor3 = Color3.fromRGB(205, 224, 248)
					gMeta.TextSize = 10
					gMeta.Parent = gCard

					local raceGhostBtn = Instance.new("TextButton")
					raceGhostBtn.AnchorPoint = Vector2.new(1, 0.5)
					raceGhostBtn.Size = UDim2.new(0.28, 0, 0, 44)
					raceGhostBtn.Position = UDim2.new(1, -8, 0.5, 0)
					raceGhostBtn.BackgroundColor3 = Color3.fromRGB(52, 168, 225)
					raceGhostBtn.Font = Enum.Font.GothamBlack
					raceGhostBtn.Text = "RACE\nGHOST"
					raceGhostBtn.TextColor3 = Color3.fromRGB(14, 18, 26)
					raceGhostBtn.TextSize = 11
					raceGhostBtn.Parent = gCard
					raceGhostBtn.Activated:Connect(function()
						panel.Visible = false
						activeTab = nil
						if updateDockHighlights then
							updateDockHighlights()
						end
						if callbacks.OnRaceGhost then
							callbacks.OnRaceGhost(tostring(g.Id), isAutoTrans)
						end
					end)
				end
			end
			return
		end

		if selectedRaceSubTab == "QUICK" then
			local pStats = CarPhysics.ComputeStats(currentProfile)
			local distScale = GameConfig.TRACK.DISTANCE_REWARD_SCALE[selectedDistance] or 1.0
			local estReward = math.floor(GameConfig.ComputeQuickRaceBaseReward(pStats.Rating) * distScale)

			local qCard = Instance.new("Frame")
			qCard.Size = UDim2.new(1, -4, 0, 168)
			qCard.BackgroundColor3 = Color3.fromRGB(22, 36, 52)
			qCard.Parent = panelBody
			corner(qCard, 12)
			stroke(qCard, Color3.fromRGB(85, 210, 255), 2)

			local qTitle = Instance.new("TextLabel")
			qTitle.Size = UDim2.new(1, -24, 0, 28)
			qTitle.Position = UDim2.new(0, 12, 0, 10)
			qTitle.BackgroundTransparency = 1
			qTitle.Font = Enum.Font.GothamBlack
			qTitle.TextXAlignment = Enum.TextXAlignment.Left
			qTitle.Text = "CLASS-MATCHED QUICK RACE"
			qTitle.TextColor3 = Color3.fromRGB(255, 225, 85)
			qTitle.TextSize = 17
			qTitle.Parent = qCard

			local qDesc = Instance.new("TextLabel")
			qDesc.Size = UDim2.new(1, -24, 0, 68)
			qDesc.Position = UDim2.new(0, 12, 0, 38)
			qDesc.BackgroundTransparency = 1
			qDesc.Font = Enum.Font.Code
			qDesc.TextXAlignment = Enum.TextXAlignment.Left
			qDesc.TextWrapped = true
			qDesc.Text = string.format(
				"YOUR BUILD: [%s] RATING %d (%d HP)\nMATCH WINDOW: RATING %d - %d (±30)\nEST. WIN PAYOUT: %s",
				pStats.ClassLetter,
				pStats.Rating,
				pStats.TotalHP,
				math.max(90, pStats.Rating - 30),
				pStats.Rating + 30,
				formatMoney(estReward)
			)
			qDesc.TextColor3 = Color3.fromRGB(205, 232, 255)
			qDesc.TextSize = 13
			qDesc.Parent = qCard

			local qBtn = Instance.new("TextButton")
			qBtn.Size = UDim2.new(1, -24, 0, 44)
			qBtn.Position = UDim2.new(0, 12, 1, -54)
			qBtn.BackgroundColor3 = Color3.fromRGB(45, 185, 95)
			qBtn.Font = Enum.Font.GothamBlack
			qBtn.Text = "FIND MATCH & RACE!"
			qBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			qBtn.TextSize = 16
			qBtn.Parent = qCard
			corner(qBtn, 9)
			qBtn.Activated:Connect(function()
				panel.Visible = false
				activeTab = nil
				if callbacks.OnStartQuickRace then
					callbacks.OnStartQuickRace(activeTrack.Id, selectedDistance, isAutoTrans, selectedWeatherOverride)
				end
			end)
			return
		end

		-----------------------------------------------------------------
		-- SUB-TAB 2: 8-CAR BRACKET TOURNAMENTS
		-----------------------------------------------------------------
		if selectedRaceSubTab == "TOURNAMENTS" then
			if activeTournament and activeTournament.Status == "ACTIVE" then
				local actBanner = Instance.new("TextButton")
				actBanner.Size = UDim2.new(1, -4, 0, 48)
				actBanner.BackgroundColor3 = Color3.fromRGB(40, 145, 90)
				actBanner.Font = Enum.Font.GothamBlack
				actBanner.Text = "OPEN ACTIVE BRACKET: " .. string.upper(activeTournament.Name)
				actBanner.TextColor3 = Color3.fromRGB(255, 255, 255)
				actBanner.TextSize = 13
				actBanner.Parent = panelBody
				corner(actBanner, 9)
				stroke(actBanner, Color3.fromRGB(130, 255, 175), 2)
				actBanner.Activated:Connect(function()
					renderBracketModal()
					bracketBackdrop.Visible = true
				end)
			end

			for _, t in ipairs(GameConfig.TOURNAMENTS) do
				local trk = GameConfig.GetTrackById(t.TrackId)
				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, -4, 0, 110)
				card.BackgroundColor3 = Color3.fromRGB(24, 29, 44)
				card.Parent = panelBody
				corner(card, 10)
				stroke(card, Color3.fromRGB(t.BadgeColor[1], t.BadgeColor[2], t.BadgeColor[3]), 1.5)

				local nameLbl = Instance.new("TextLabel")
				nameLbl.Size = UDim2.new(0.66, 0, 0, 24)
				nameLbl.Position = UDim2.new(0, 12, 0, 8)
				nameLbl.BackgroundTransparency = 1
				nameLbl.Font = Enum.Font.GothamBlack
				nameLbl.TextXAlignment = Enum.TextXAlignment.Left
				nameLbl.Text = t.Name
				nameLbl.TextColor3 = Color3.fromRGB(255, 232, 110)
				nameLbl.TextSize = 15
				nameLbl.Parent = card

				local metaLbl = Instance.new("TextLabel")
				metaLbl.Size = UDim2.new(0.66, 0, 0, 20)
				metaLbl.Position = UDim2.new(0, 12, 0, 32)
				metaLbl.BackgroundTransparency = 1
				metaLbl.Font = Enum.Font.Code
				metaLbl.TextXAlignment = Enum.TextXAlignment.Left
				metaLbl.Text = string.format("CLASS %s | %s (%s)", t.RecommendedClass, trk.ShortName or trk.Name, t.DistanceName)
				metaLbl.TextColor3 = Color3.fromRGB(145, 210, 255)
				metaLbl.TextSize = 11
				metaLbl.Parent = card

				local prizeLbl = Instance.new("TextLabel")
				prizeLbl.Size = UDim2.new(0.66, 0, 0, 44)
				prizeLbl.Position = UDim2.new(0, 12, 0, 54)
				prizeLbl.BackgroundTransparency = 1
				prizeLbl.Font = Enum.Font.Code
				prizeLbl.TextXAlignment = Enum.TextXAlignment.Left
				prizeLbl.TextWrapped = true
				prizeLbl.Text = string.format("PRIZE: %s\n+ %s", formatMoney(t.PrizePool), t.CrateName)
				prizeLbl.TextColor3 = Color3.fromRGB(125, 245, 165)
				prizeLbl.TextSize = 12
				prizeLbl.Parent = card

				local isAdmin = currentProfile.IsAdmin == true
				local canAfford = isAdmin or ((currentProfile.Cash or 0) >= t.EntryFee)
				local enterBtn = Instance.new("TextButton")
				enterBtn.AnchorPoint = Vector2.new(1, 0.5)
				enterBtn.Size = UDim2.new(0.29, 0, 0, 50)
				enterBtn.Position = UDim2.new(1, -8, 0.5, 0)
				enterBtn.BackgroundColor3 = if canAfford then Color3.fromRGB(235, 155, 35) else Color3.fromRGB(64, 68, 80)
				enterBtn.Font = Enum.Font.GothamBlack
				enterBtn.Text = if isAdmin then "ENTER\nFREE" else ("ENTER\n" .. formatMoney(t.EntryFee))
				enterBtn.TextColor3 = if canAfford then Color3.fromRGB(18, 20, 28) else Color3.fromRGB(165, 170, 185)
				enterBtn.TextSize = 11
				enterBtn.Parent = card
				corner(enterBtn, 9)
				enterBtn.Activated:Connect(function()
					if callbacks.OnStartTournament then
						callbacks.OnStartTournament(t.Id)
					end
				end)
			end

			-- Saved Finals Replays (Last 3, fetched on-demand on first open)
			if not replaysRequested and callbacks.OnRequestTournamentReplays then
				replaysRequested = true
				callbacks.OnRequestTournamentReplays()
			end

			local repHdr = Instance.new("TextLabel")
			repHdr.Size = UDim2.new(1, -4, 0, 24)
			repHdr.BackgroundTransparency = 1
			repHdr.Font = Enum.Font.GothamBlack
			repHdr.TextXAlignment = Enum.TextXAlignment.Left
			repHdr.Text = string.format("SAVED FINALS REPLAYS (%d/3)", #savedReplays)
			repHdr.TextColor3 = Color3.fromRGB(150, 210, 255)
			repHdr.TextSize = 12
			repHdr.Parent = panelBody

			if #savedReplays == 0 then
				local emptyRep = Instance.new("TextLabel")
				emptyRep.Size = UDim2.new(1, -4, 0, 34)
				emptyRep.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
				emptyRep.Font = Enum.Font.Code
				emptyRep.Text = "Reach any Tournament Grand Finals to save a replay!"
				emptyRep.TextColor3 = Color3.fromRGB(145, 158, 185)
				emptyRep.TextSize = 11
				emptyRep.Parent = panelBody
				stroke(emptyRep, Color3.fromRGB(45, 55, 76), 1)
			else
				for _, rp in ipairs(savedReplays) do
					local rCard = Instance.new("Frame")
					rCard.Size = UDim2.new(1, -4, 0, 62)
					rCard.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
					rCard.Parent = panelBody
					stroke(rCard, if rp.Won then Color3.fromRGB(85, 230, 145) else Color3.fromRGB(235, 115, 115), 1.5)

					local rTitle = Instance.new("TextLabel")
					rTitle.Size = UDim2.new(0.68, 0, 0, 22)
					rTitle.Position = UDim2.new(0, 10, 0, 6)
					rTitle.BackgroundTransparency = 1
					rTitle.Font = Enum.Font.GothamBlack
					rTitle.TextXAlignment = Enum.TextXAlignment.Left
					rTitle.TextTruncate = Enum.TextTruncate.AtEnd
					rTitle.Text = string.format("%s (%s)", tostring(rp.TournamentName or "Cup"), if rp.Won then "WIN" else "LOSS")
					rTitle.TextColor3 = if rp.Won then Color3.fromRGB(115, 250, 165) else Color3.fromRGB(255, 155, 155)
					rTitle.TextSize = 12
					rTitle.Parent = rCard

					local rMeta = Instance.new("TextLabel")
					rMeta.Size = UDim2.new(0.68, 0, 0, 26)
					rMeta.Position = UDim2.new(0, 10, 0, 28)
					rMeta.BackgroundTransparency = 1
					rMeta.Font = Enum.Font.Code
					rMeta.TextXAlignment = Enum.TextXAlignment.Left
					rMeta.TextTruncate = Enum.TextTruncate.AtEnd
					rMeta.Text = string.format(
						"YOU %.3fs vs %s %.3fs • %s",
						tonumber(rp.PlayerET) or 0,
						tostring(rp.OpponentName or "Rival"),
						tonumber(rp.OpponentET) or 0,
						tostring(rp.DistanceName or "1/4 Mile")
					)
					rMeta.TextColor3 = Color3.fromRGB(185, 208, 238)
					rMeta.TextSize = 10
					rMeta.Parent = rCard

					local watchBtn = Instance.new("TextButton")
					watchBtn.AnchorPoint = Vector2.new(1, 0.5)
					watchBtn.Size = UDim2.new(0.28, 0, 0, 44)
					watchBtn.Position = UDim2.new(1, -8, 0.5, 0)
					watchBtn.BackgroundColor3 = Color3.fromRGB(62, 128, 238)
					watchBtn.Font = Enum.Font.GothamBlack
					watchBtn.Text = "WATCH"
					watchBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
					watchBtn.TextSize = 12
					watchBtn.Parent = rCard
					watchBtn.Activated:Connect(function()
						panel.Visible = false
						activeTab = nil
						if updateDockHighlights then
							updateDockHighlights()
						end
						if callbacks.OnWatchTournamentReplay then
							callbacks.OnWatchTournamentReplay(rp)
						end
					end)
				end
			end
			return
		end

		-----------------------------------------------------------------
		-- SUB-TAB 3: 6 RACING LEAGUES (30 NAMED OPPONENTS)
		-----------------------------------------------------------------
		local lgGrid = Instance.new("Frame")
		lgGrid.Size = UDim2.new(1, -4, 0, 72)
		lgGrid.BackgroundTransparency = 1
		lgGrid.Parent = panelBody

		for idx, lg in ipairs(GameConfig.LEAGUES) do
			local col = (idx - 1) % 3
			local row = math.floor((idx - 1) / 3)
			local isAct = (selectedLeagueId == lg.Id)
			local lb = Instance.new("TextButton")
			lb.Size = UDim2.new(0.32, 0, 0, 32)
			lb.Position = UDim2.new(col * 0.34, 0, 0, row * 36)
			lb.BackgroundColor3 = if isAct
				then Color3.fromRGB(lg.BadgeColor[1], lg.BadgeColor[2], lg.BadgeColor[3])
				else Color3.fromRGB(30, 36, 52)
			lb.Font = Enum.Font.GothamBlack
			lb.Text = string.format("%s (%s)", lg.ShortName, lg.ClassRange)
			lb.TextColor3 = if isAct then Color3.fromRGB(16, 18, 26) else Color3.fromRGB(205, 218, 240)
			lb.TextSize = 10
			lb.Parent = lgGrid
			corner(lb, 7)
			lb.Activated:Connect(function()
				selectedLeagueId = lg.Id
				renderActivePanel()
			end)
		end

		local leagueOpps = GameConfig.GetOpponentsByLeague(selectedLeagueId)
		for _, opp in ipairs(leagueOpps) do
			local carDef = GameConfig.GetCarById(opp.CarId)
			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -4, 0, 102)
			card.BackgroundColor3 = Color3.fromRGB(24, 29, 44)
			card.Parent = panelBody
			corner(card, 10)
			stroke(card, Color3.fromRGB(58, 70, 98), 1.5)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0.65, 0, 0, 22)
			nameLbl.Position = UDim2.new(0, 12, 0, 7)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBlack
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.Text = opp.Name
			nameLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
			nameLbl.TextSize = 15
			nameLbl.Parent = card

			local carLbl = Instance.new("TextLabel")
			carLbl.Size = UDim2.new(0.65, 0, 0, 18)
			carLbl.Position = UDim2.new(0, 12, 0, 29)
			carLbl.BackgroundTransparency = 1
			carLbl.Font = Enum.Font.Code
			carLbl.TextXAlignment = Enum.TextXAlignment.Left
			carLbl.Text = string.format("%s | %s (R:%d)", opp.Crew or "Rival", carDef.Name, opp.Rating or 150)
			carLbl.TextColor3 = Color3.fromRGB(165, 200, 245)
			carLbl.TextSize = 11
			carLbl.Parent = card

			local ai = opp.AIProfile or {}
			local traits = {}
			if (ai.LaunchSkill or 0) >= 0.92 then
				table.insert(traits, "PRO LAUNCH")
			end
			if (ai.TopEndBias or 1) >= 1.10 then
				table.insert(traits, "TOP-END")
			end
			if (ai.NosTiming or 0) > 0 then
				table.insert(traits, "NOS")
			end
			local traitStr = if #traits > 0 then table.concat(traits, " • ") else "STREET SPEC"

			local diffTag = Instance.new("TextLabel")
			diffTag.Size = UDim2.new(0, 180, 0, 18)
			diffTag.Position = UDim2.new(0, 12, 0, 50)
			diffTag.BackgroundColor3 = Color3.fromRGB(opp.BadgeColor[1], opp.BadgeColor[2], opp.BadgeColor[3])
			diffTag.Font = Enum.Font.GothamBlack
			diffTag.Text = traitStr
			diffTag.TextColor3 = Color3.fromRGB(16, 18, 24)
			diffTag.TextSize = 10
			diffTag.Parent = card
			corner(diffTag, 5)

			local distScale = GameConfig.TRACK.DISTANCE_REWARD_SCALE[selectedDistance] or 1.0
			local estTargetET = CarPhysics.ComputeOpponentTargetET(opp.TargetQuarterET, selectedDistance, activeTrack)
			local infoLbl = Instance.new("TextLabel")
			infoLbl.Size = UDim2.new(0.65, 0, 0, 22)
			infoLbl.Position = UDim2.new(0, 12, 0, 73)
			infoLbl.BackgroundTransparency = 1
			infoLbl.Font = Enum.Font.Code
			infoLbl.TextXAlignment = Enum.TextXAlignment.Left
			infoLbl.Text = string.format("~%.2fs  |  WIN %s", estTargetET, formatMoney(math.floor(opp.Reward * distScale)))
			infoLbl.TextColor3 = Color3.fromRGB(130, 235, 165)
			infoLbl.TextSize = 12
			infoLbl.Parent = card

			local goBtn = Instance.new("TextButton")
			goBtn.AnchorPoint = Vector2.new(1, 0.5)
			goBtn.Size = UDim2.new(0.28, 0, 0, 50)
			goBtn.Position = UDim2.new(1, -8, 0.5, 0)
			goBtn.BackgroundColor3 = Color3.fromRGB(45, 185, 95)
			goBtn.Font = Enum.Font.GothamBlack
			goBtn.Text = "RACE!"
			goBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			goBtn.TextSize = 15
			goBtn.Parent = card
			corner(goBtn, 9)
			goBtn.Activated:Connect(function()
				panel.Visible = false
				activeTab = nil
				callbacks.OnStartRace(opp.Id, activeTrack.Id, selectedDistance, isAutoTrans, selectedWeatherOverride)
			end)
		end
	end

	-- Shared spec-line formatter for upgrade part cards
	local function formatPartSpecs(item: any): string
		local specs = {}
		if item.HP and item.HP > 0 then
			table.insert(specs, "+" .. item.HP .. " HP")
		end
		if item.MaxPSI and item.MaxPSI > 0 then
			table.insert(specs, item.MaxPSI .. " PSI")
		end
		if item.Grip and item.Grip > 0 then
			table.insert(specs, string.format("+%.0f%% GRIP", item.Grip * 100))
		end
		if item.Redline and item.Redline > 0 then
			table.insert(specs, "+" .. item.Redline .. " RPM")
		end
		if item.HasTwoStep then
			table.insert(specs, "2-STEP")
		end
		if item.Weight and item.Weight ~= 0 then
			table.insert(specs, string.format("%+d LBS", item.Weight))
		end
		if item.ShotHP and item.ShotHP > 0 then
			table.insert(specs, "+" .. item.ShotHP .. " NOS HP")
		end
		if item.LaunchTransfer and item.LaunchTransfer > 0 then
			table.insert(specs, string.format("+%.0f%% LAUNCH", item.LaunchTransfer * 100))
		end
		if item.FlameScale and item.FlameScale > 1.0 then
			table.insert(specs, string.format("%.1fx FLAME", item.FlameScale))
		end
		if #specs == 0 then
			table.insert(specs, "Factory Standard")
		end
		return table.concat(specs, "  |  ")
	end

	-- GARAGE: Install / Equip owned parts for the active car (Pixel Car Racer style)
	local function buildInstallPartsPanel()
		local activeCar = GameConfig.GetCarById(currentProfile.SelectedCar)
		local slot = GameConfig.GetCarSlot(currentProfile)
		panelTitle.Text = "INSTALL PARTS: " .. string.upper(activeCar.Name)

		-- Category selector grid (2 rows of 4 for all 8 categories) with owned count
		local catGrid = Instance.new("Frame")
		catGrid.Size = UDim2.new(1, -4, 0, 74)
		catGrid.BackgroundTransparency = 1
		catGrid.Parent = panelBody

		for idx, cat in ipairs(GameConfig.UPGRADE_CATEGORIES) do
			local col = (idx - 1) % 4
			local row = math.floor((idx - 1) / 4)
			local catParts = GameConfig.UPGRADES[cat] or {}
			local ownedCount = 0
			local hasUninstalled = false
			for _, it in ipairs(catParts) do
				if slot.OwnedUpgrades[it.Id] == true then
					ownedCount += 1
					if slot.Equipped[cat] ~= it.Id and (it.Price or 0) > 0 then
						hasUninstalled = true
					end
				end
			end

			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0.24, 0, 0, 32)
			b.Position = UDim2.new(col * 0.253, 0, 0, row * 38)
			local active = (cat == selectedPartCategory)
			b.BackgroundColor3 = if active
				then Color3.fromRGB(245, 175, 45)
				elseif hasUninstalled then Color3.fromRGB(40, 62, 92)
				else Color3.fromRGB(32, 38, 54)
			b.Font = Enum.Font.GothamBold
			b.Text = string.format("%s (%d)", string.upper(string.sub(cat, 1, 5)), ownedCount)
			b.TextColor3 = if active then Color3.fromRGB(18, 20, 28) else Color3.fromRGB(210, 220, 240)
			b.TextSize = 10
			b.Parent = catGrid
			corner(b, 7)
			if hasUninstalled and not active then
				stroke(b, Color3.fromRGB(90, 195, 255), 1.5)
			end
			b.Activated:Connect(function()
				selectedPartCategory = cat
				renderActivePanel()
			end)
		end

		local parts = GameConfig.UPGRADES[selectedPartCategory] or {}
		local equippedId = slot.Equipped[selectedPartCategory]
		local shownOwned = 0

		for _, item in ipairs(parts) do
			local owned = slot.OwnedUpgrades[item.Id] == true
			if not owned then
				continue
			end
			shownOwned += 1
			local equipped = (equippedId == item.Id)

			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -4, 0, 76)
			card.BackgroundColor3 = if equipped then Color3.fromRGB(26, 48, 42) else Color3.fromRGB(24, 29, 44)
			card.Parent = panelBody
			corner(card, 9)
			stroke(card, if equipped then Color3.fromRGB(70, 220, 130) else Color3.fromRGB(70, 115, 195), 1.5)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0.65, 0, 0, 26)
			nameLbl.Position = UDim2.new(0, 12, 0, 10)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.Text = item.Name
			nameLbl.TextColor3 = Color3.fromRGB(242, 246, 255)
			nameLbl.TextSize = 15
			nameLbl.Parent = card

			local specLbl = Instance.new("TextLabel")
			specLbl.Size = UDim2.new(0.65, 0, 0, 24)
			specLbl.Position = UDim2.new(0, 12, 0, 40)
			specLbl.BackgroundTransparency = 1
			specLbl.Font = Enum.Font.Code
			specLbl.TextXAlignment = Enum.TextXAlignment.Left
			specLbl.Text = formatPartSpecs(item)
			specLbl.TextColor3 = Color3.fromRGB(140, 205, 255)
			specLbl.TextSize = 12
			specLbl.Parent = card

			local actBtn = Instance.new("TextButton")
			actBtn.AnchorPoint = Vector2.new(1, 0.5)
			actBtn.Size = UDim2.new(0.29, 0, 0, 42)
			actBtn.Position = UDim2.new(1, -8, 0.5, 0)
			actBtn.Font = Enum.Font.GothamBlack
			actBtn.TextSize = 12
			actBtn.Parent = card
			corner(actBtn, 8)

			if equipped then
				actBtn.BackgroundColor3 = Color3.fromRGB(45, 140, 85)
				actBtn.Text = "INSTALLED ✓"
				actBtn.TextColor3 = Color3.fromRGB(230, 255, 240)
			else
				actBtn.BackgroundColor3 = Color3.fromRGB(58, 124, 225)
				actBtn.Text = "INSTALL"
				actBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			end

			actBtn.Activated:Connect(function()
				if not equipped then
					callbacks.OnEquipUpgrade(selectedPartCategory, item.Id, currentProfile.SelectedCar)
				end
			end)
		end

		if shownOwned <= 1 then
			local hintCard = Instance.new("Frame")
			hintCard.Size = UDim2.new(1, -4, 0, 48)
			hintCard.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
			hintCard.Parent = panelBody
			stroke(hintCard, Color3.fromRGB(56, 68, 96), 1.5)

			local hintLbl = Instance.new("TextLabel")
			hintLbl.Size = UDim2.new(1, -16, 1, 0)
			hintLbl.Position = UDim2.fromOffset(8, 0)
			hintLbl.BackgroundTransparency = 1
			hintLbl.Font = Enum.Font.Code
			hintLbl.TextWrapped = true
			hintLbl.Text = "No aftermarket " .. selectedPartCategory .. " parts in inventory yet. Buy upgrades at the Car Shop!"
			hintLbl.TextColor3 = Color3.fromRGB(178, 194, 224)
			hintLbl.TextSize = 11
			hintLbl.Parent = hintCard
		end

		local shopLinkBtn = Instance.new("TextButton")
		shopLinkBtn.Size = UDim2.new(1, -4, 0, 42)
		shopLinkBtn.BackgroundColor3 = Color3.fromRGB(38, 152, 82)
		shopLinkBtn.Font = Enum.Font.GothamBlack
		shopLinkBtn.Text = "BUY MORE PARTS AT CAR SHOP →"
		shopLinkBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		shopLinkBtn.TextSize = 13
		shopLinkBtn.Parent = panelBody
		stroke(shopLinkBtn, Color3.fromRGB(102, 232, 146), 1.5)
		shopLinkBtn.Activated:Connect(function()
			if callbacks.OnNavigateScene then
				callbacks.OnNavigateScene("SHOP", "PARTS_STORE")
			end
		end)
	end

	-- CAR SHOP: Buy parts for any owned car (goes to inventory; install in Garage!)
	local function buildPartsStorePanel()
		local ownedList = {}
		for _, car in ipairs(GameConfig.CARS) do
			local isOwned = (currentProfile.GarageSlots and currentProfile.GarageSlots[car.Id] ~= nil)
				or (currentProfile.OwnedCars and currentProfile.OwnedCars[car.Id] == true)
			if isOwned then
				table.insert(ownedList, car)
			end
		end
		if #ownedList == 0 then
			table.insert(ownedList, GameConfig.CARS[1])
		end

		-- Resolve currently targeted car in the Parts Store ◀ CAR ▶ switcher
		local targetIdx = 1
		local desiredId = shopPartCarId or currentProfile.SelectedCar
		for idx, c in ipairs(ownedList) do
			if c.Id == desiredId then
				targetIdx = idx
				break
			end
		end
		local targetCar = ownedList[targetIdx]
		shopPartCarId = targetCar.Id
		local slot = GameConfig.GetCarSlot(currentProfile, targetCar.Id)

		panelTitle.Text = "PARTS STORE"

		-- ◀ CAR ▶ Target Car Switcher Card
		local carBar = Instance.new("Frame")
		carBar.Size = UDim2.new(1, -4, 0, 46)
		carBar.BackgroundColor3 = Color3.fromRGB(22, 32, 48)
		carBar.Parent = panelBody
		stroke(carBar, Color3.fromRGB(74, 158, 240), 1.5)

		local prevCarBtn = Instance.new("TextButton")
		prevCarBtn.Size = UDim2.fromOffset(36, 36)
		prevCarBtn.Position = UDim2.fromOffset(5, 5)
		prevCarBtn.BackgroundColor3 = Color3.fromRGB(40, 52, 76)
		prevCarBtn.Font = Enum.Font.GothamBlack
		prevCarBtn.Text = "◀"
		prevCarBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		prevCarBtn.TextSize = 14
		prevCarBtn.Parent = carBar
		prevCarBtn.Activated:Connect(function()
			local nextIdx = if targetIdx <= 1 then #ownedList else (targetIdx - 1)
			shopPartCarId = ownedList[nextIdx].Id
			renderActivePanel()
		end)

		local nextCarBtn = Instance.new("TextButton")
		nextCarBtn.AnchorPoint = Vector2.new(1, 0)
		nextCarBtn.Size = UDim2.fromOffset(36, 36)
		nextCarBtn.Position = UDim2.new(1, -5, 0, 5)
		nextCarBtn.BackgroundColor3 = Color3.fromRGB(40, 52, 76)
		nextCarBtn.Font = Enum.Font.GothamBlack
		nextCarBtn.Text = "▶"
		nextCarBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		nextCarBtn.TextSize = 14
		nextCarBtn.Parent = carBar
		nextCarBtn.Activated:Connect(function()
			local nextIdx = if targetIdx >= #ownedList then 1 else (targetIdx + 1)
			shopPartCarId = ownedList[nextIdx].Id
			renderActivePanel()
		end)

		local carTag = Instance.new("TextLabel")
		carTag.Size = UDim2.new(1, -92, 0, 16)
		carTag.Position = UDim2.fromOffset(46, 4)
		carTag.BackgroundTransparency = 1
		carTag.Font = Enum.Font.Code
		carTag.Text = string.format("SHOPPING FOR (%d/%d) — INSTALL IN GARAGE", targetIdx, #ownedList)
		carTag.TextColor3 = Color3.fromRGB(130, 210, 255)
		carTag.TextSize = 10
		carTag.TextTruncate = Enum.TextTruncate.AtEnd
		carTag.Parent = carBar

		local carNameLbl = Instance.new("TextLabel")
		carNameLbl.Size = UDim2.new(1, -92, 0, 22)
		carNameLbl.Position = UDim2.fromOffset(46, 20)
		carNameLbl.BackgroundTransparency = 1
		carNameLbl.Font = Enum.Font.GothamBlack
		carNameLbl.Text = string.upper(targetCar.Name) .. (if targetCar.Id == currentProfile.SelectedCar then " (ACTIVE)" else "")
		carNameLbl.TextColor3 = Color3.fromRGB(255, 228, 92)
		carNameLbl.TextSize = 13
		carNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		carNameLbl.Parent = carBar

		-- Category selector row (2 rows of 4 for all 8 categories)
		local catGrid = Instance.new("Frame")
		catGrid.Size = UDim2.new(1, -4, 0, 74)
		catGrid.BackgroundTransparency = 1
		catGrid.Parent = panelBody

		for idx, cat in ipairs(GameConfig.UPGRADE_CATEGORIES) do
			local col = (idx - 1) % 4
			local row = math.floor((idx - 1) / 4)
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0.24, 0, 0, 32)
			b.Position = UDim2.new(col * 0.253, 0, 0, row * 38)
			local active = (cat == selectedPartCategory)
			b.BackgroundColor3 = if active then Color3.fromRGB(245, 175, 45) else Color3.fromRGB(32, 38, 54)
			b.Font = Enum.Font.GothamBold
			b.Text = string.upper(cat)
			b.TextColor3 = if active then Color3.fromRGB(18, 20, 28) else Color3.fromRGB(210, 220, 240)
			b.TextSize = 11
			b.Parent = catGrid
			corner(b, 7)
			b.Activated:Connect(function()
				selectedPartCategory = cat
				renderActivePanel()
			end)
		end

		local parts = GameConfig.UPGRADES[selectedPartCategory] or {}
		local equippedId = slot.Equipped[selectedPartCategory]

		for _, item in ipairs(parts) do
			local owned = slot.OwnedUpgrades[item.Id] == true
			local equipped = (equippedId == item.Id)

			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -4, 0, 76)
			card.BackgroundColor3 = if equipped then Color3.fromRGB(24, 42, 38) elseif owned then Color3.fromRGB(24, 34, 48) else Color3.fromRGB(24, 29, 44)
			card.Parent = panelBody
			corner(card, 9)
			stroke(card, if equipped then Color3.fromRGB(70, 220, 130) elseif owned then Color3.fromRGB(90, 155, 225) else Color3.fromRGB(56, 66, 92), 1.5)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0.65, 0, 0, 26)
			nameLbl.Position = UDim2.new(0, 12, 0, 10)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.Text = item.Name
			nameLbl.TextColor3 = Color3.fromRGB(242, 246, 255)
			nameLbl.TextSize = 15
			nameLbl.Parent = card

			local specLbl = Instance.new("TextLabel")
			specLbl.Size = UDim2.new(0.65, 0, 0, 24)
			specLbl.Position = UDim2.new(0, 12, 0, 40)
			specLbl.BackgroundTransparency = 1
			specLbl.Font = Enum.Font.Code
			specLbl.TextXAlignment = Enum.TextXAlignment.Left
			specLbl.Text = formatPartSpecs(item)
			specLbl.TextColor3 = Color3.fromRGB(140, 205, 255)
			specLbl.TextSize = 12
			specLbl.Parent = card

			local actBtn = Instance.new("TextButton")
			actBtn.AnchorPoint = Vector2.new(1, 0.5)
			actBtn.Size = UDim2.new(0.29, 0, 0, 42)
			actBtn.Position = UDim2.new(1, -8, 0.5, 0)
			actBtn.Font = Enum.Font.GothamBlack
			actBtn.TextSize = 11
			actBtn.Parent = card
			corner(actBtn, 8)

			if equipped then
				actBtn.BackgroundColor3 = Color3.fromRGB(40, 118, 76)
				actBtn.Text = "INSTALLED"
				actBtn.TextColor3 = Color3.fromRGB(215, 250, 228)
			elseif owned then
				actBtn.BackgroundColor3 = Color3.fromRGB(48, 76, 122)
				actBtn.Text = "OWNED ✓\nIN GARAGE"
				actBtn.TextColor3 = Color3.fromRGB(205, 228, 255)
			else
				local isAdmin = currentProfile.IsAdmin == true
				local canAfford = isAdmin or ((currentProfile.Cash or 0) >= item.Price)
				actBtn.BackgroundColor3 = if isAdmin
					then Color3.fromRGB(40, 172, 96)
					elseif canAfford then Color3.fromRGB(235, 155, 35)
					else Color3.fromRGB(65, 68, 78)
				actBtn.Text = if isAdmin then "FREE\n(ADMIN)" else ("BUY\n" .. formatMoney(item.Price))
				actBtn.TextColor3 = if isAdmin
					then Color3.fromRGB(255, 255, 255)
					elseif canAfford then Color3.fromRGB(18, 20, 26)
					else Color3.fromRGB(165, 170, 180)
			end

			actBtn.Activated:Connect(function()
				if not owned then
					local isAdmin = currentProfile.IsAdmin == true
					if not isAdmin and (currentProfile.Cash or 0) < item.Price and callbacks.OnShortOnCash then
						callbacks.OnShortOnCash(item.Name, item.Price)
					else
						callbacks.OnBuyUpgrade(selectedPartCategory, item.Id, targetCar.Id)
					end
				elseif not equipped and callbacks.OnNavigateScene then
					callbacks.OnNavigateScene("GARAGE", "INSTALL_PARTS")
				end
			end)
		end

		local garageLinkBtn = Instance.new("TextButton")
		garageLinkBtn.Size = UDim2.new(1, -4, 0, 42)
		garageLinkBtn.BackgroundColor3 = Color3.fromRGB(42, 116, 220)
		garageLinkBtn.Font = Enum.Font.GothamBlack
		garageLinkBtn.Text = "GO TO GARAGE TO INSTALL PARTS →"
		garageLinkBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		garageLinkBtn.TextSize = 13
		garageLinkBtn.Parent = panelBody
		stroke(garageLinkBtn, Color3.fromRGB(115, 185, 255), 1.5)
		garageLinkBtn.Activated:Connect(function()
			if callbacks.OnNavigateScene then
				callbacks.OnNavigateScene("GARAGE", "INSTALL_PARTS")
			end
		end)
	end

	local function buildPaintPanel()
		local slot = GameConfig.GetCarSlot(currentProfile)
		panelTitle.Text = "PAINT, RIMS & STANCE"

		local function addSectionHeader(text: string)
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -4, 0, 24)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBold
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Text = text
			lbl.TextColor3 = Color3.fromRGB(175, 195, 230)
			lbl.TextSize = 13
			lbl.Parent = panelBody
		end

		addSectionHeader("BODY PAINT (FREE CUSTOMIZATION)")
		local paintGrid = Instance.new("Frame")
		paintGrid.Size = UDim2.new(1, -4, 0, 92)
		paintGrid.BackgroundTransparency = 1
		paintGrid.Parent = panelBody

		for i, p in ipairs(GameConfig.PAINTS) do
			local col = (i - 1) % 5
			local row = math.floor((i - 1) / 5)
			local sw = Instance.new("TextButton")
			sw.Size = UDim2.new(0.184, 0, 0, 38)
			sw.Position = UDim2.new(col * 0.204, 0, 0, row * 46)
			sw.BackgroundColor3 = Color3.fromRGB(p.RGB[1], p.RGB[2], p.RGB[3])
			sw.Text = ""
			sw.Parent = paintGrid
			corner(sw, 8)
			stroke(sw, Color3.fromRGB(235, 240, 250), 1.5)
			sw.Activated:Connect(function()
				callbacks.OnUpdateCosmetics({ Paint = p.RGB })
			end)
		end

		addSectionHeader("WHEEL RIM FINISH")
		local rimGrid = Instance.new("Frame")
		rimGrid.Size = UDim2.new(1, -4, 0, 44)
		rimGrid.BackgroundTransparency = 1
		rimGrid.Parent = panelBody

		local rimCount = math.max(1, #GameConfig.RIM_COLORS)
		local rimStep = 1 / rimCount
		for i, r in ipairs(GameConfig.RIM_COLORS) do
			local sw = Instance.new("TextButton")
			sw.Size = UDim2.new(rimStep - 0.022, 0, 0, 38)
			sw.Position = UDim2.new((i - 1) * rimStep, 0, 0, 0)
			sw.BackgroundColor3 = Color3.fromRGB(r.RGB[1], r.RGB[2], r.RGB[3])
			sw.Text = ""
			sw.Parent = rimGrid
			corner(sw, 19)
			stroke(sw, Color3.fromRGB(220, 228, 240), 1.5)
			sw.Activated:Connect(function()
				callbacks.OnUpdateCosmetics({ RimColor = r.RGB })
			end)
		end

		addSectionHeader("REAR AERO / SPOILER")
		local spGrid = Instance.new("Frame")
		spGrid.Size = UDim2.new(1, -4, 0, 84)
		spGrid.BackgroundTransparency = 1
		spGrid.Parent = panelBody

		for i, sp in ipairs(GameConfig.SPOILERS) do
			local col = (i - 1) % 2
			local row = math.floor((i - 1) / 2)
			local active = slot.Cosmetics.Spoiler == sp.Id
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0.48, 0, 0, 36)
			b.Position = UDim2.new(col * 0.52, 0, 0, row * 42)
			b.BackgroundColor3 = if active then Color3.fromRGB(55, 165, 110) else Color3.fromRGB(32, 38, 56)
			b.Font = Enum.Font.GothamBold
			b.Text = sp.Name
			b.TextColor3 = Color3.fromRGB(240, 245, 255)
			b.TextSize = 13
			b.Parent = spGrid
			corner(b, 8)
			b.Activated:Connect(function()
				callbacks.OnUpdateCosmetics({ Spoiler = sp.Id })
			end)
		end

		addSectionHeader("LIVERIES & RACING STRIPES")
		local livRows = math.max(1, math.ceil(#GameConfig.LIVERIES / 2))
		local livGrid = Instance.new("Frame")
		livGrid.Size = UDim2.new(1, -4, 0, livRows * 40 + 2)
		livGrid.BackgroundTransparency = 1
		livGrid.Parent = panelBody

		for i, liv in ipairs(GameConfig.LIVERIES) do
			local col = (i - 1) % 2
			local row = math.floor((i - 1) / 2)
			local active = (slot.Cosmetics.Livery or "none") == liv.Code
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0.48, 0, 0, 34)
			b.Position = UDim2.new(col * 0.52, 0, 0, row * 40)
			b.BackgroundColor3 = if active then Color3.fromRGB(55, 165, 110) else Color3.fromRGB(32, 38, 56)
			b.Font = Enum.Font.GothamBold
			b.Text = liv.Name
			b.TextColor3 = Color3.fromRGB(240, 245, 255)
			b.TextSize = 12
			b.Parent = livGrid
			corner(b, 8)
			b.Activated:Connect(function()
				callbacks.OnUpdateCosmetics({ Livery = liv.Code })
			end)
		end

		addSectionHeader("UNDERGLOW NEON KIT")
		local ugRow = Instance.new("Frame")
		ugRow.Size = UDim2.new(1, -4, 0, 42)
		ugRow.BackgroundTransparency = 1
		ugRow.Parent = panelBody

		local ugOn = slot.Cosmetics.UnderglowEnabled == true
		local ugToggle = Instance.new("TextButton")
		ugToggle.Size = UDim2.new(0.18, 0, 0, 36)
		ugToggle.BackgroundColor3 = if ugOn then Color3.fromRGB(45, 180, 115) else Color3.fromRGB(58, 64, 82)
		ugToggle.Font = Enum.Font.GothamBlack
		ugToggle.Text = if ugOn then "ON" else "OFF"
		ugToggle.TextColor3 = Color3.fromRGB(255, 255, 255)
		ugToggle.TextSize = 13
		ugToggle.Parent = ugRow
		corner(ugToggle, 8)
		ugToggle.Activated:Connect(function()
			callbacks.OnUpdateCosmetics({ UnderglowEnabled = not ugOn })
		end)

		local ugCount = math.max(1, #GameConfig.UNDERGLOW_COLORS)
		local ugStep = 0.80 / ugCount
		for i, uc in ipairs(GameConfig.UNDERGLOW_COLORS) do
			local sw = Instance.new("TextButton")
			sw.Size = UDim2.new(ugStep - 0.015, 0, 0, 34)
			sw.Position = UDim2.new(0.20 + (i - 1) * ugStep, 0, 0, 1)
			sw.BackgroundColor3 = Color3.fromRGB(uc.RGB[1], uc.RGB[2], uc.RGB[3])
			sw.Text = ""
			sw.Parent = ugRow
			corner(sw, 8)
			stroke(sw, Color3.fromRGB(235, 240, 250), 1.5)
			sw.Activated:Connect(function()
				callbacks.OnUpdateCosmetics({ UnderglowEnabled = true, UnderglowColor = uc.RGB })
			end)
		end

		addSectionHeader("RACE TIRE LETTERING")
		local tlGrid = Instance.new("Frame")
		tlGrid.Size = UDim2.new(1, -4, 0, 40)
		tlGrid.BackgroundTransparency = 1
		tlGrid.Parent = panelBody

		for i, tl in ipairs(GameConfig.TIRE_LETTERING) do
			local active = (slot.Cosmetics.TireLettering or "none") == tl.Code
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0.235, 0, 0, 34)
			b.Position = UDim2.new((i - 1) * 0.255, 0, 0, 0)
			b.BackgroundColor3 = if active then Color3.fromRGB(55, 165, 110) else Color3.fromRGB(32, 38, 56)
			b.Font = Enum.Font.GothamBold
			b.Text = tl.Name
			b.TextColor3 = Color3.fromRGB(240, 245, 255)
			b.TextSize = 11
			b.Parent = tlGrid
			corner(b, 7)
			b.Activated:Connect(function()
				callbacks.OnUpdateCosmetics({ TireLettering = tl.Code })
			end)
		end

		local ownsFlex = currentProfile.Monetization
			and currentProfile.Monetization.OwnedPasses
			and currentProfile.Monetization.OwnedPasses.CustomFlex == true

		addSectionHeader(if ownsFlex then "FLEX TIRE SMOKE COLOR (UNLOCKED)" else "FLEX TIRE SMOKE COLOR (CUSTOM FLEX PASS)")
		local smGrid = Instance.new("Frame")
		smGrid.Size = UDim2.new(1, -4, 0, 40)
		smGrid.BackgroundTransparency = 1
		smGrid.Parent = panelBody
		local smCount = math.max(1, #GameConfig.SMOKE_COLORS)
		local smStep = 1 / smCount
		for i, sc in ipairs(GameConfig.SMOKE_COLORS) do
			local active = (slot.Cosmetics.SmokeColor or "default") == sc.Code
			local locked = (sc.Code ~= "default") and not ownsFlex
			local sw = Instance.new("TextButton")
			sw.Size = UDim2.new(smStep - 0.018, 0, 0, 34)
			sw.Position = UDim2.new((i - 1) * smStep, 0, 0, 0)
			sw.BackgroundColor3 = Color3.fromRGB(sc.RGB[1], sc.RGB[2], sc.RGB[3])
			sw.Font = Enum.Font.GothamBlack
			sw.Text = if active then "✓" elseif locked then "🔒" else ""
			sw.TextColor3 = Color3.fromRGB(16, 20, 28)
			sw.TextSize = 14
			sw.Parent = smGrid
			stroke(sw, if active then Color3.fromRGB(255, 232, 82) else Color3.fromRGB(215, 224, 240), if active then 2.5 else 1.5)
			sw.Activated:Connect(function()
				if locked then
					if callbacks.OnOpenLiveOps then
						callbacks.OnOpenLiveOps("STORE", "PASSES")
					end
				else
					callbacks.OnUpdateCosmetics({ SmokeColor = sc.Code })
				end
			end)
		end

		addSectionHeader(if ownsFlex then "FLEX EXHAUST FLAME COLOR (UNLOCKED)" else "FLEX EXHAUST FLAME COLOR (CUSTOM FLEX PASS)")
		local flGrid = Instance.new("Frame")
		flGrid.Size = UDim2.new(1, -4, 0, 40)
		flGrid.BackgroundTransparency = 1
		flGrid.Parent = panelBody
		local flCount = math.max(1, #GameConfig.FLAME_COLORS)
		local flStep = 1 / flCount
		for i, fc in ipairs(GameConfig.FLAME_COLORS) do
			local active = (slot.Cosmetics.FlameColor or "default") == fc.Code
			local locked = (fc.Code ~= "default") and not ownsFlex
			local sw = Instance.new("TextButton")
			sw.Size = UDim2.new(flStep - 0.018, 0, 0, 34)
			sw.Position = UDim2.new((i - 1) * flStep, 0, 0, 0)
			sw.BackgroundColor3 = Color3.fromRGB(fc.Mid[1], fc.Mid[2], fc.Mid[3])
			sw.Font = Enum.Font.GothamBlack
			sw.Text = if active then "✓" elseif locked then "🔒" else ""
			sw.TextColor3 = Color3.fromRGB(16, 20, 28)
			sw.TextSize = 14
			sw.Parent = flGrid
			stroke(sw, if active then Color3.fromRGB(255, 232, 82) else Color3.fromRGB(215, 224, 240), if active then 2.5 else 1.5)
			sw.Activated:Connect(function()
				if locked then
					if callbacks.OnOpenLiveOps then
						callbacks.OnOpenLiveOps("STORE", "PASSES")
					end
				else
					callbacks.OnUpdateCosmetics({ FlameColor = fc.Code })
				end
			end)
		end

		local carStats = CarPhysics.ComputeStats(currentProfile)
		addSectionHeader(string.format("SUSPENSION STANCE (%.1f\" to %+.1f\")", carStats.StanceMin * 10, carStats.StanceMax * 10))
		local stanceRow = Instance.new("Frame")
		stanceRow.Size = UDim2.new(1, -4, 0, 46)
		stanceRow.BackgroundColor3 = Color3.fromRGB(24, 29, 44)
		stanceRow.Parent = panelBody
		corner(stanceRow, 8)

		local rh = slot.Cosmetics.RideHeight or 0
		local rhLbl = Instance.new("TextLabel")
		rhLbl.Size = UDim2.new(0.5, 0, 1, 0)
		rhLbl.Position = UDim2.new(0.25, 0, 0, 0)
		rhLbl.BackgroundTransparency = 1
		rhLbl.Font = Enum.Font.Code
		rhLbl.Text = string.format("%+.2f in", rh * 10)
		rhLbl.TextColor3 = Color3.fromRGB(255, 225, 110)
		rhLbl.TextSize = 16
		rhLbl.Parent = stanceRow

		local lowerBtn = Instance.new("TextButton")
		lowerBtn.Size = UDim2.new(0, 84, 0, 34)
		lowerBtn.Position = UDim2.new(0, 8, 0.5, -17)
		lowerBtn.BackgroundColor3 = Color3.fromRGB(60, 72, 102)
		lowerBtn.Font = Enum.Font.GothamBlack
		lowerBtn.Text = "LOWER -"
		lowerBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		lowerBtn.TextSize = 12
		lowerBtn.Parent = stanceRow
		corner(lowerBtn, 6)
		lowerBtn.Activated:Connect(function()
			callbacks.OnUpdateCosmetics({ RideHeight = math.max(carStats.StanceMin, rh - 0.1) })
		end)

		local raiseBtn = Instance.new("TextButton")
		raiseBtn.Size = UDim2.new(0, 84, 0, 34)
		raiseBtn.Position = UDim2.new(1, -92, 0.5, -17)
		raiseBtn.BackgroundColor3 = Color3.fromRGB(60, 72, 102)
		raiseBtn.Font = Enum.Font.GothamBlack
		raiseBtn.Text = "RAISE +"
		raiseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		raiseBtn.TextSize = 12
		raiseBtn.Parent = stanceRow
		corner(raiseBtn, 6)
		raiseBtn.Activated:Connect(function()
			callbacks.OnUpdateCosmetics({ RideHeight = math.min(carStats.StanceMax, rh + 0.1) })
		end)
	end

	local function estimateClientSellValue(carId: string): number
		local car = GameConfig.GetCarById(carId)
		local val = math.floor((car.Price or 0) * 0.60)
		local slot = currentProfile.GarageSlots and currentProfile.GarageSlots[carId]
		if type(slot) == "table" and type(slot.OwnedUpgrades) == "table" then
			for upgId, isOwned in pairs(slot.OwnedUpgrades) do
				if isOwned == true then
					local part = GameConfig.FindUpgradeAnyCategory(upgId)
					if part and (part.Price or 0) > 0 then
						val += math.floor(part.Price * 0.50)
					end
				end
			end
		end
		return val
	end

	-- GARAGE: My Owned Cars Carousel (select / drive / sell)
	local function buildMyCarsPanel()
		panelTitle.Text = "MY OWNED CARS"

		-- Collect owned cars in catalog order for the Garage Carousel
		local ownedList = {}
		for _, car in ipairs(GameConfig.CARS) do
			local isOwned = (currentProfile.GarageSlots and currentProfile.GarageSlots[car.Id] ~= nil)
				or (currentProfile.OwnedCars and currentProfile.OwnedCars[car.Id] == true)
			if isOwned then
				table.insert(ownedList, car)
			end
		end
		if #ownedList == 0 then
			table.insert(ownedList, GameConfig.CARS[1])
		end
		if carouselIndex > #ownedList then
			carouselIndex = 1
		elseif carouselIndex < 1 then
			carouselIndex = #ownedList
		end

		local cCar = ownedList[carouselIndex]
		local cStats = CarPhysics.ComputeStats(currentProfile, cCar.Id)
		local cSlot = GameConfig.GetCarSlot(currentProfile, cCar.Id)
		local isDriving = (currentProfile.SelectedCar == cCar.Id)

		-- MY GARAGE CAROUSEL CARD (with live miniature 2D pixel car preview!)
		local garageCard = Instance.new("Frame")
		garageCard.Size = UDim2.new(1, -4, 0, 178)
		garageCard.BackgroundColor3 = Color3.fromRGB(22, 34, 48)
		garageCard.Parent = panelBody
		corner(garageCard, 0)
		stroke(garageCard, Color3.fromRGB(90, 175, 255), 2)

		local gHeader = Instance.new("TextLabel")
		gHeader.Size = UDim2.new(1, -24, 0, 18)
		gHeader.Position = UDim2.new(0, 12, 0, 6)
		gHeader.BackgroundTransparency = 1
		gHeader.Font = Enum.Font.Code
		gHeader.TextXAlignment = Enum.TextXAlignment.Left
		gHeader.Text = string.format("MY GARAGE (%d / %d OWNED)", carouselIndex, #ownedList)
		gHeader.TextColor3 = Color3.fromRGB(130, 210, 255)
		gHeader.TextSize = 11
		gHeader.Parent = garageCard

		-- Mini 2D Pixel Car Preview Bay
		local previewBay = Instance.new("Frame")
		previewBay.Size = UDim2.new(1, -96, 0, 62)
		previewBay.Position = UDim2.new(0, 48, 0, 24)
		previewBay.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
		previewBay.BorderSizePixel = 0
		previewBay.ClipsDescendants = true
		previewBay.Parent = garageCard
		stroke(previewBay, Color3.fromRGB(48, 62, 88), 1.5)
		local floorLine = Instance.new("Frame")
		floorLine.Size = UDim2.new(1, 0, 0, 8)
		floorLine.Position = UDim2.new(0, 0, 1, -8)
		floorLine.BackgroundColor3 = Color3.fromRGB(52, 58, 72)
		floorLine.BorderSizePixel = 0
		floorLine.Parent = previewBay

		local miniCar = PixelCar2D.Build({
			CarId = cCar.Id,
			Paint = cSlot.Cosmetics.Paint,
			RimColor = cSlot.Cosmetics.RimColor,
			Spoiler = cSlot.Cosmetics.Spoiler,
			RideHeight = cSlot.Cosmetics.RideHeight,
			Livery = cSlot.Cosmetics.Livery,
			UnderglowEnabled = cSlot.Cosmetics.UnderglowEnabled,
			UnderglowColor = cSlot.Cosmetics.UnderglowColor,
			TireLettering = cSlot.Cosmetics.TireLettering,
			ExhaustFlameScale = cStats.ExhaustFlameScale,
			TurboVisual = cStats.TurboVisual,
			TireVisual = cStats.TireVisual,
		}, previewBay)
		miniCar.Root.AnchorPoint = Vector2.new(0.5, 0.5)
		miniCar.Root.Position = UDim2.fromScale(0.5, 0.54)
		miniCar.Root.Size = UDim2.fromOffset(124, 53)

		local gName = Instance.new("TextLabel")
		gName.Size = UDim2.new(1, -24, 0, 20)
		gName.Position = UDim2.new(0, 12, 0, 90)
		gName.BackgroundTransparency = 1
		gName.Font = Enum.Font.GothamBlack
		gName.Text = string.format("[%s] %s (%s)", cStats.ClassLetter, cCar.Name, cStats.Drivetrain)
		gName.TextColor3 = Color3.fromRGB(255, 232, 110)
		gName.TextSize = 13
		gName.Parent = garageCard

		local bestQ = if (cSlot.BestQuarterET or 99) < 90 then string.format("%.3fs", cSlot.BestQuarterET) else "--"
		local bestE = if (cSlot.BestEighthET or 99) < 90 then string.format("%.3fs", cSlot.BestEighthET) else "--"
		local gStats = Instance.new("TextLabel")
		gStats.Size = UDim2.new(1, -24, 0, 18)
		gStats.Position = UDim2.new(0, 12, 0, 110)
		gStats.BackgroundTransparency = 1
		gStats.Font = Enum.Font.Code
		gStats.Text = string.format("%d HP | %d LBS | 1/4: %s | 1/8: %s", cStats.TotalHP, cStats.Weight, bestQ, bestE)
		gStats.TextColor3 = Color3.fromRGB(210, 230, 250)
		gStats.TextSize = 11
		gStats.Parent = garageCard

		local prevBtn = Instance.new("TextButton")
		prevBtn.Size = UDim2.new(0, 34, 0, 62)
		prevBtn.Position = UDim2.new(0, 8, 0, 24)
		prevBtn.BackgroundColor3 = Color3.fromRGB(40, 52, 74)
		prevBtn.Font = Enum.Font.GothamBlack
		prevBtn.Text = "<"
		prevBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		prevBtn.TextSize = 18
		prevBtn.Parent = garageCard
		corner(prevBtn, 0)
		prevBtn.Activated:Connect(function()
			confirmSellCarId = nil
			carouselIndex = if carouselIndex <= 1 then #ownedList else (carouselIndex - 1)
			renderActivePanel()
		end)

		local nextBtn = Instance.new("TextButton")
		nextBtn.Size = UDim2.new(0, 34, 0, 62)
		nextBtn.Position = UDim2.new(1, -42, 0, 24)
		nextBtn.BackgroundColor3 = Color3.fromRGB(40, 52, 74)
		nextBtn.Font = Enum.Font.GothamBlack
		nextBtn.Text = ">"
		nextBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		nextBtn.TextSize = 18
		nextBtn.Parent = garageCard
		corner(nextBtn, 0)
		nextBtn.Activated:Connect(function()
			confirmSellCarId = nil
			carouselIndex = if carouselIndex >= #ownedList then 1 else (carouselIndex + 1)
			renderActivePanel()
		end)

		local driveBtn = Instance.new("TextButton")
		driveBtn.Size = UDim2.new(0.46, 0, 0, 34)
		driveBtn.Position = UDim2.new(0, 12, 1, -42)
		driveBtn.BackgroundColor3 = if isDriving then Color3.fromRGB(45, 145, 85) else Color3.fromRGB(55, 125, 225)
		driveBtn.Font = Enum.Font.GothamBlack
		driveBtn.Text = if isDriving then "DRIVING NOW" else "SWITCH & DRIVE"
		driveBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		driveBtn.TextSize = 12
		driveBtn.Parent = garageCard
		corner(driveBtn, 7)
		driveBtn.Activated:Connect(function()
			if not isDriving then
				confirmSellCarId = nil
				callbacks.OnBuyOrSelectCar(cCar.Id)
			end
		end)

		local sellVal = estimateClientSellValue(cCar.Id)
		local canSell = (#ownedList > 1) and (not cCar.BossExclusive) and (not cCar.AdminExclusive) and (not cCar.SpecialSource)
		local isConfirming = (confirmSellCarId == cCar.Id)
		local sellBtn = Instance.new("TextButton")
		sellBtn.Size = UDim2.new(0.46, 0, 0, 34)
		sellBtn.Position = UDim2.new(0.51, 0, 1, -42)
		sellBtn.BackgroundColor3 = if not canSell
			then Color3.fromRGB(52, 56, 68)
			elseif isConfirming then Color3.fromRGB(220, 48, 58)
			else Color3.fromRGB(135, 58, 68)
		sellBtn.Font = Enum.Font.GothamBlack
		sellBtn.Text = if cCar.AdminExclusive
			then "ADMIN EXCLUSIVE"
			elseif cCar.BossExclusive then "BOSS TROPHY"
			elseif cCar.SpecialSource then "SPECIAL TROPHY"
			elseif not canSell then "CANNOT SELL LAST"
			elseif isConfirming then ("CONFIRM SELL +" .. formatMoney(sellVal))
			else ("SELL +" .. formatMoney(sellVal))
		sellBtn.TextColor3 = if canSell then Color3.fromRGB(255, 240, 240) else Color3.fromRGB(150, 155, 168)
		sellBtn.TextSize = 11
		sellBtn.Parent = garageCard
		corner(sellBtn, 7)
		sellBtn.Activated:Connect(function()
			if not canSell then
				return
			end
			if isConfirming then
				confirmSellCarId = nil
				if callbacks.OnSellCar then
					callbacks.OnSellCar(cCar.Id)
				end
			else
				confirmSellCarId = cCar.Id
				renderActivePanel()
			end
		end)

		-- Quick owned cars list below the carousel for 1-tap switching!
		for idx, car in ipairs(ownedList) do
			local selected = (currentProfile.SelectedCar == car.Id)
			local builtStats = CarPhysics.ComputeStats(currentProfile, car.Id)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -4, 0, 56)
			row.BackgroundColor3 = if selected then Color3.fromRGB(26, 48, 42) else Color3.fromRGB(24, 29, 44)
			row.Parent = panelBody
			stroke(row, if selected then Color3.fromRGB(70, 225, 130) else Color3.fromRGB(56, 68, 96), 1.5)

			local rName = Instance.new("TextLabel")
			rName.Size = UDim2.new(0.68, 0, 0, 24)
			rName.Position = UDim2.fromOffset(10, 6)
			rName.BackgroundTransparency = 1
			rName.Font = Enum.Font.GothamBlack
			rName.TextXAlignment = Enum.TextXAlignment.Left
			rName.Text = string.format("[%s] %s", builtStats.ClassLetter, car.Name)
			rName.TextColor3 = Color3.fromRGB(244, 248, 255)
			rName.TextSize = 13
			rName.TextTruncate = Enum.TextTruncate.AtEnd
			rName.Parent = row

			local rSub = Instance.new("TextLabel")
			rSub.Size = UDim2.new(0.68, 0, 0, 18)
			rSub.Position = UDim2.fromOffset(10, 31)
			rSub.BackgroundTransparency = 1
			rSub.Font = Enum.Font.Code
			rSub.TextXAlignment = Enum.TextXAlignment.Left
			rSub.Text = string.format("%d HP | %d LBS | %s", builtStats.TotalHP, builtStats.Weight, builtStats.Drivetrain)
			rSub.TextColor3 = Color3.fromRGB(150, 208, 255)
			rSub.TextSize = 11
			rSub.Parent = row

			local pickBtn = Instance.new("TextButton")
			pickBtn.AnchorPoint = Vector2.new(1, 0.5)
			pickBtn.Size = UDim2.new(0.27, 0, 0, 34)
			pickBtn.Position = UDim2.new(1, -8, 0.5, 0)
			pickBtn.BackgroundColor3 = if selected then Color3.fromRGB(45, 145, 85) else Color3.fromRGB(58, 118, 220)
			pickBtn.Font = Enum.Font.GothamBlack
			pickBtn.Text = if selected then "DRIVING" else "DRIVE"
			pickBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			pickBtn.TextSize = 11
			pickBtn.Parent = row
			pickBtn.Activated:Connect(function()
				carouselIndex = idx
				confirmSellCarId = nil
				if not selected then
					callbacks.OnBuyOrSelectCar(car.Id)
				else
					renderActivePanel()
				end
			end)
		end

		local dealerLinkBtn = Instance.new("TextButton")
		dealerLinkBtn.Size = UDim2.new(1, -4, 0, 42)
		dealerLinkBtn.BackgroundColor3 = Color3.fromRGB(38, 152, 82)
		dealerLinkBtn.Font = Enum.Font.GothamBlack
		dealerLinkBtn.Text = "BUY NEW CARS AT CAR SHOP →"
		dealerLinkBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		dealerLinkBtn.TextSize = 13
		dealerLinkBtn.Parent = panelBody
		stroke(dealerLinkBtn, Color3.fromRGB(102, 232, 146), 1.5)
		dealerLinkBtn.Activated:Connect(function()
			if callbacks.OnNavigateScene then
				callbacks.OnNavigateScene("SHOP", "DEALERSHIP")
			end
		end)
	end

	-- CAR SHOP: Dealership Catalog (class filter + buy / inspect cars)
	local function buildDealershipPanel()
		panelTitle.Text = "PIXEL MOTORS DEALERSHIP"

		-- DEALERSHIP CLASS FILTER BAR (ALL, D, C, B, A, S, R1, R2, X)
		local classes = { "ALL", "D", "C", "B", "A", "S", "R1", "R2", "X" }
		local filterRow = Instance.new("Frame")
		filterRow.Size = UDim2.new(1, -4, 0, 32)
		filterRow.BackgroundTransparency = 1
		filterRow.Parent = panelBody
		for idx, cls in ipairs(classes) do
			local fb = Instance.new("TextButton")
			fb.Size = UDim2.new(0.104, 0, 1, 0)
			fb.Position = UDim2.new((idx - 1) * 0.111, 0, 0, 0)
			local isAct = (selectedClassFilter == cls)
			fb.BackgroundColor3 = if isAct then Color3.fromRGB(245, 175, 45) else Color3.fromRGB(30, 36, 52)
			fb.Font = Enum.Font.GothamBlack
			fb.Text = cls
			fb.TextColor3 = if isAct then Color3.fromRGB(18, 20, 28) else Color3.fromRGB(200, 214, 238)
			fb.TextSize = 11
			fb.Parent = filterRow
			corner(fb, 6)
			fb.Activated:Connect(function()
				selectedClassFilter = cls
				renderActivePanel()
			end)
		end

		-- DEALERSHIP CATALOG CARDS
		local isAdminUser = currentProfile.IsAdmin == true
		for _, car in ipairs(GameConfig.CARS) do
			if car.AdminExclusive and not isAdminUser then
				continue
			end
			if selectedClassFilter ~= "ALL" and car.Class ~= selectedClassFilter then
				continue
			end

			local owned = (currentProfile.GarageSlots and currentProfile.GarageSlots[car.Id] ~= nil)
				or (currentProfile.OwnedCars and currentProfile.OwnedCars[car.Id] == true)
			local selected = currentProfile.SelectedCar == car.Id

			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -4, 0, 108)
			card.BackgroundColor3 = if selected then Color3.fromRGB(26, 48, 42) else Color3.fromRGB(24, 29, 44)
			card.Parent = panelBody
			corner(card, 10)
			stroke(card, if selected then Color3.fromRGB(70, 225, 130) else Color3.fromRGB(58, 70, 98), 1.5)

			local displayClass = car.Class
			local statText = string.format("%d HP | %d LBS | %s | %d RPM", car.BaseHP, car.BaseWeight, car.Drivetrain or "RWD", car.Redline)
			if owned then
				local builtStats = CarPhysics.ComputeStats(currentProfile, car.Id)
				local carSlot = GameConfig.GetCarSlot(currentProfile, car.Id)
				displayClass = builtStats.ClassLetter
				local bestStr = if (carSlot.BestQuarterET or 99) < 90
					then string.format(" | %.2fs", carSlot.BestQuarterET)
					else ""
				statText = string.format("%d HP | %d LBS | %s%s", builtStats.TotalHP, builtStats.Weight, builtStats.Drivetrain, bestStr)
			end

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0.65, 0, 0, 24)
			nameLbl.Position = UDim2.new(0, 12, 0, 8)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBlack
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.Text = string.format("[%s] %s", displayClass, car.Name)
			nameLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
			nameLbl.TextSize = 15
			nameLbl.Parent = card

			local statLbl = Instance.new("TextLabel")
			statLbl.Size = UDim2.new(0.65, 0, 0, 20)
			statLbl.Position = UDim2.new(0, 12, 0, 34)
			statLbl.BackgroundTransparency = 1
			statLbl.Font = Enum.Font.Code
			statLbl.TextXAlignment = Enum.TextXAlignment.Left
			statLbl.Text = statText
			statLbl.TextColor3 = Color3.fromRGB(145, 210, 255)
			statLbl.TextSize = 11
			statLbl.Parent = card

			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(0.62, 0, 0, 40)
			descLbl.Position = UDim2.new(0, 12, 0, 56)
			descLbl.BackgroundTransparency = 1
			descLbl.Font = Enum.Font.Gotham
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.TextWrapped = true
			descLbl.Text = car.Description
			descLbl.TextColor3 = Color3.fromRGB(185, 195, 215)
			descLbl.TextSize = 11
			descLbl.Parent = card

			local isPreviewing = (previewedCarId == car.Id)
			local btn = Instance.new("TextButton")
			btn.AnchorPoint = Vector2.new(1, 0)
			btn.Size = UDim2.new(0.29, 0, 0, 42)
			btn.Position = UDim2.new(1, -8, 0, 12)
			btn.Font = Enum.Font.GothamBlack
			btn.TextSize = 11
			btn.Parent = card
			corner(btn, 8)

			if selected then
				btn.BackgroundColor3 = Color3.fromRGB(45, 145, 85)
				btn.Text = "DRIVING"
				btn.TextColor3 = Color3.fromRGB(235, 255, 240)
			elseif owned then
				btn.BackgroundColor3 = Color3.fromRGB(60, 115, 215)
				btn.Text = "SELECT"
				btn.TextColor3 = Color3.fromRGB(255, 255, 255)
			elseif isAdminUser then
				btn.BackgroundColor3 = Color3.fromRGB(40, 172, 96)
				btn.Text = "FREE\n(ADMIN)"
				btn.TextColor3 = Color3.fromRGB(255, 255, 255)
			elseif car.BossExclusive then
				btn.BackgroundColor3 = Color3.fromRGB(98, 48, 125)
				btn.Text = "PINK-SLIP\nSTORY BOSS"
				btn.TextColor3 = Color3.fromRGB(255, 225, 130)
			elseif car.SpecialSource then
				btn.BackgroundColor3 = Color3.fromRGB(118, 52, 168)
				btn.Text = tostring(car.SpecialLabel or "SPECIAL")
				btn.TextColor3 = Color3.fromRGB(255, 228, 112)
			else
				local canAfford = (currentProfile.Cash or 0) >= car.Price
				btn.BackgroundColor3 = if canAfford then Color3.fromRGB(235, 155, 35) else Color3.fromRGB(65, 68, 78)
				btn.Text = formatMoney(car.Price)
				btn.TextColor3 = if canAfford then Color3.fromRGB(18, 20, 26) else Color3.fromRGB(165, 170, 180)
			end

			btn.Activated:Connect(function()
				if selected then
					return
				end
				if not isAdminUser and not owned and car.SpecialSource then
					if callbacks.OnOpenLiveOps then
						if car.SpecialSource == "STARTER_PACK" then
							callbacks.OnOpenLiveOps("STORE", "FEATURED")
						elseif car.SpecialSource == "SEASON_PASS" then
							callbacks.OnOpenLiveOps("SEASON", nil)
						else
							callbacks.OnOpenLiveOps("STORE", "CRATES")
						end
					end
					return
				end
				if not isAdminUser and not owned and not car.BossExclusive and (currentProfile.Cash or 0) < car.Price then
					if callbacks.OnShortOnCash then
						callbacks.OnShortOnCash(car.Name, car.Price)
						return
					end
				end
				confirmSellCarId = nil
				previewedCarId = nil
				callbacks.OnBuyOrSelectCar(car.Id)
			end)

			local tdUsed = currentProfile.Retention
				and currentProfile.Retention.TestDrivesUsed
				and currentProfile.Retention.TestDrivesUsed[car.Id] == true

			local viewBtn = Instance.new("TextButton")
			viewBtn.AnchorPoint = Vector2.new(1, 0)
			viewBtn.Size = if owned then UDim2.new(0.29, 0, 0, 28) else UDim2.new(0.14, 0, 0, 28)
			viewBtn.Position = if owned then UDim2.new(1, -8, 0, 62) else UDim2.new(0.85, -10, 0, 62)
			viewBtn.BackgroundColor3 = if isPreviewing then Color3.fromRGB(42, 168, 225) else Color3.fromRGB(36, 46, 70)
			viewBtn.Font = Enum.Font.GothamBlack
			viewBtn.Text = if isPreviewing then "ON" elseif owned then "PREVIEW" else "VIEW"
			viewBtn.TextColor3 = if isPreviewing then Color3.fromRGB(14, 20, 30) else Color3.fromRGB(175, 218, 255)
			viewBtn.TextSize = 10
			viewBtn.Parent = card
			stroke(viewBtn, if isPreviewing then Color3.fromRGB(145, 232, 255) else Color3.fromRGB(72, 92, 132), 1.5)
			viewBtn.Activated:Connect(function()
				if previewedCarId == car.Id then
					previewedCarId = nil
					if callbacks.OnPreviewCar then
						callbacks.OnPreviewCar(nil)
					end
				else
					previewedCarId = car.Id
					if callbacks.OnPreviewCar then
						callbacks.OnPreviewCar(car.Id)
					end
				end
				renderActivePanel()
			end)

			if not owned then
				local tdBtn = Instance.new("TextButton")
				tdBtn.AnchorPoint = Vector2.new(1, 0)
				tdBtn.Size = UDim2.new(0.14, 0, 0, 28)
				tdBtn.Position = UDim2.new(1, -8, 0, 62)
				tdBtn.BackgroundColor3 = if tdUsed then Color3.fromRGB(44, 48, 60) else Color3.fromRGB(46, 178, 102)
				tdBtn.Font = Enum.Font.GothamBlack
				tdBtn.Text = if tdUsed then "USED" else "TEST"
				tdBtn.TextColor3 = if tdUsed then Color3.fromRGB(135, 144, 165) else Color3.fromRGB(10, 24, 16)
				tdBtn.TextSize = 10
				tdBtn.Parent = card
				stroke(tdBtn, if tdUsed then Color3.fromRGB(68, 74, 92) else Color3.fromRGB(122, 248, 168), 1.5)
				tdBtn.Activated:Connect(function()
					if not tdUsed and callbacks.OnTestDriveCar then
						previewedCarId = nil
						callbacks.OnTestDriveCar(car.Id)
					end
				end)
			end
		end
	end

	local function buildTuningPanel()
		panelTitle.Text = "GEARBOX RATIO TUNING"

		local tip = Instance.new("TextLabel")
		tip.Size = UDim2.new(1, -4, 0, 34)
		tip.BackgroundTransparency = 1
		tip.Font = Enum.Font.Gotham
		tip.TextWrapped = true
		tip.TextXAlignment = Enum.TextXAlignment.Left
		tip.Text = "Higher ratio = faster acceleration, lower top speed per gear. Lower ratio = taller gear."
		tip.TextColor3 = Color3.fromRGB(170, 185, 215)
		tip.TextSize = 12
		tip.Parent = panelBody

		local slot = GameConfig.GetCarSlot(currentProfile)
		local stats = CarPhysics.ComputeStats(currentProfile)
		local draft: { [string]: number } = {}
		for g = 1, 6 do
			local gKey = "G" .. tostring(g)
			draft[gKey] = slot.Tuning[gKey] or GameConfig.DEFAULT_GEAR_RATIOS[gKey]
		end
		draft.FinalDrive = slot.Tuning.FinalDrive or GameConfig.DEFAULT_GEAR_RATIOS.FinalDrive
		draft.TwoStepRPM = tonumber(slot.Tuning.TwoStepRPM) or 0

		-- 2-STEP LAUNCH CONTROL RPM CARD (Unlocked at ECU Stage 2+)
		local twoStepFrame = Instance.new("Frame")
		twoStepFrame.Size = UDim2.new(1, -4, 0, 56)
		twoStepFrame.BackgroundColor3 = if stats.HasTwoStep then Color3.fromRGB(22, 38, 48) else Color3.fromRGB(28, 30, 40)
		twoStepFrame.Parent = panelBody
		corner(twoStepFrame, 8)
		stroke(twoStepFrame, if stats.HasTwoStep then Color3.fromRGB(70, 215, 175) else Color3.fromRGB(62, 68, 86), 1.5)

		local tsLbl = Instance.new("TextLabel")
		tsLbl.Size = UDim2.new(0.46, 0, 0, 22)
		tsLbl.Position = UDim2.new(0, 10, 0, 6)
		tsLbl.BackgroundTransparency = 1
		tsLbl.Font = Enum.Font.GothamBlack
		tsLbl.TextXAlignment = Enum.TextXAlignment.Left
		tsLbl.Text = "2-STEP LAUNCH RPM"
		tsLbl.TextColor3 = if stats.HasTwoStep then Color3.fromRGB(95, 245, 200) else Color3.fromRGB(150, 160, 180)
		tsLbl.TextSize = 12
		tsLbl.Parent = twoStepFrame

		local tsValLbl = Instance.new("TextLabel")
		tsValLbl.Size = UDim2.new(0.55, 0, 0, 22)
		tsValLbl.Position = UDim2.new(0, 10, 0, 28)
		tsValLbl.BackgroundTransparency = 1
		tsValLbl.Font = Enum.Font.Code
		tsValLbl.TextXAlignment = Enum.TextXAlignment.Left
		tsValLbl.TextColor3 = Color3.fromRGB(255, 225, 95)
		tsValLbl.TextSize = 14
		tsValLbl.Parent = twoStepFrame

		local function refreshTwoStepText()
			if not stats.HasTwoStep then
				tsValLbl.Text = "LOCKED — EQUIP ECU STAGE 2+"
			elseif draft.TwoStepRPM < 2500 then
				tsValLbl.Text = "OFF (TAP + TO ENABLE)"
			else
				tsValLbl.Text = string.format("%d RPM (ANTILAG ACTIVE)", draft.TwoStepRPM)
			end
		end
		refreshTwoStepText()

		if stats.HasTwoStep then
			local tsMinBtn = Instance.new("TextButton")
			tsMinBtn.Size = UDim2.new(0, 48, 0, 32)
			tsMinBtn.Position = UDim2.new(1, -112, 0.5, -16)
			tsMinBtn.BackgroundColor3 = Color3.fromRGB(58, 68, 95)
			tsMinBtn.Font = Enum.Font.GothamBlack
			tsMinBtn.Text = "-250"
			tsMinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			tsMinBtn.TextSize = 12
			tsMinBtn.Parent = twoStepFrame
			corner(tsMinBtn, 6)
			tsMinBtn.Activated:Connect(function()
				if draft.TwoStepRPM <= 2500 then
					draft.TwoStepRPM = 0
				else
					draft.TwoStepRPM = math.max(2500, draft.TwoStepRPM - 250)
				end
				refreshTwoStepText()
			end)

			local tsPlusBtn = Instance.new("TextButton")
			tsPlusBtn.Size = UDim2.new(0, 48, 0, 32)
			tsPlusBtn.Position = UDim2.new(1, -56, 0.5, -16)
			tsPlusBtn.BackgroundColor3 = Color3.fromRGB(58, 68, 95)
			tsPlusBtn.Font = Enum.Font.GothamBlack
			tsPlusBtn.Text = "+250"
			tsPlusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			tsPlusBtn.TextSize = 12
			tsPlusBtn.Parent = twoStepFrame
			corner(tsPlusBtn, 6)
			tsPlusBtn.Activated:Connect(function()
				local cap = math.floor((stats.Redline - 300) / 250) * 250
				if draft.TwoStepRPM < 2500 then
					draft.TwoStepRPM = math.min(cap, math.floor((stats.Redline * 0.68) / 250) * 250)
				else
					draft.TwoStepRPM = math.min(cap, draft.TwoStepRPM + 250)
				end
				refreshTwoStepText()
			end)
		end

		local rows = {
			{ Key = "G1", Label = "1ST GEAR", Min = 1.5, Max = 4.8 },
			{ Key = "G2", Label = "2ND GEAR", Min = 1.1, Max = 3.6 },
			{ Key = "G3", Label = "3RD GEAR", Min = 0.85, Max = 2.8 },
			{ Key = "G4", Label = "4TH GEAR", Min = 0.68, Max = 2.2 },
			{ Key = "G5", Label = "5TH GEAR", Min = 0.55, Max = 1.8 },
			{ Key = "G6", Label = "6TH GEAR", Min = 0.45, Max = 1.45 },
			{ Key = "FinalDrive", Label = "FINAL DRIVE", Min = 2.4, Max = 5.2 },
		}

		for _, r in ipairs(rows) do
			local rowFrame = Instance.new("Frame")
			rowFrame.Size = UDim2.new(1, -4, 0, 42)
			rowFrame.BackgroundColor3 = Color3.fromRGB(24, 29, 44)
			rowFrame.Parent = panelBody
			corner(rowFrame, 8)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(0.35, 0, 1, 0)
			lbl.Position = UDim2.new(0.03, 0, 0, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBold
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Text = r.Label
			lbl.TextColor3 = Color3.fromRGB(220, 230, 248)
			lbl.TextSize = 12
			lbl.Parent = rowFrame

			local valLbl = Instance.new("TextLabel")
			valLbl.Size = UDim2.new(0.20, 0, 1, 0)
			valLbl.Position = UDim2.new(0.39, 0, 0, 0)
			valLbl.BackgroundTransparency = 1
			valLbl.Font = Enum.Font.Code
			valLbl.Text = string.format("%.2f", draft[r.Key])
			valLbl.TextColor3 = Color3.fromRGB(255, 220, 80)
			valLbl.TextSize = 15
			valLbl.Parent = rowFrame

			local minusBtn = Instance.new("TextButton")
			minusBtn.Size = UDim2.new(0.18, 0, 0, 32)
			minusBtn.Position = UDim2.new(0.61, 0, 0.5, -16)
			minusBtn.BackgroundColor3 = Color3.fromRGB(58, 68, 95)
			minusBtn.Font = Enum.Font.GothamBlack
			minusBtn.Text = "-0.1"
			minusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			minusBtn.TextSize = 12
			minusBtn.Parent = rowFrame
			corner(minusBtn, 6)
			minusBtn.Activated:Connect(function()
				draft[r.Key] = math.max(r.Min, math.floor((draft[r.Key] - 0.1) * 100 + 0.5) / 100)
				valLbl.Text = string.format("%.2f", draft[r.Key])
			end)

			local plusBtn = Instance.new("TextButton")
			plusBtn.Size = UDim2.new(0.18, 0, 0, 32)
			plusBtn.Position = UDim2.new(0.80, 0, 0.5, -16)
			plusBtn.BackgroundColor3 = Color3.fromRGB(58, 68, 95)
			plusBtn.Font = Enum.Font.GothamBlack
			plusBtn.Text = "+0.1"
			plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			plusBtn.TextSize = 12
			plusBtn.Parent = rowFrame
			corner(plusBtn, 6)
			plusBtn.Activated:Connect(function()
				draft[r.Key] = math.min(r.Max, math.floor((draft[r.Key] + 0.1) * 100 + 0.5) / 100)
				valLbl.Text = string.format("%.2f", draft[r.Key])
			end)
		end

		local btnRow = Instance.new("Frame")
		btnRow.Size = UDim2.new(1, -4, 0, 46)
		btnRow.BackgroundTransparency = 1
		btnRow.Parent = panelBody

		local resetBtn = Instance.new("TextButton")
		resetBtn.Size = UDim2.new(0.46, 0, 1, 0)
		resetBtn.BackgroundColor3 = Color3.fromRGB(75, 58, 68)
		resetBtn.Font = Enum.Font.GothamBlack
		resetBtn.Text = "RESET STOCK"
		resetBtn.TextColor3 = Color3.fromRGB(255, 225, 225)
		resetBtn.TextSize = 14
		resetBtn.Parent = btnRow
		corner(resetBtn, 8)
		resetBtn.Activated:Connect(function()
			callbacks.OnUpdateTuning(GameConfig.DEFAULT_GEAR_RATIOS)
		end)

		local saveBtn = Instance.new("TextButton")
		saveBtn.Size = UDim2.new(0.50, 0, 1, 0)
		saveBtn.Position = UDim2.new(0.50, 0, 0, 0)
		saveBtn.BackgroundColor3 = Color3.fromRGB(45, 175, 95)
		saveBtn.Font = Enum.Font.GothamBlack
		saveBtn.Text = "SAVE TUNE"
		saveBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		saveBtn.TextSize = 14
		saveBtn.Parent = btnRow
		corner(saveBtn, 8)
		saveBtn.Activated:Connect(function()
			callbacks.OnUpdateTuning(draft)
		end)
	end

	type NavDef = { Id: string, Label: string, Color: Color3 }
	local GARAGE_DOCK_DEFS: { NavDef } = {
		{ Id = "MY_CARS", Label = "MY CARS", Color = Color3.fromRGB(50, 130, 230) },
		{ Id = "INSTALL_PARTS", Label = "INSTALL", Color = Color3.fromRGB(235, 125, 35) },
		{ Id = "PAINT", Label = "PAINT", Color = Color3.fromRGB(145, 80, 225) },
		{ Id = "TUNING", Label = "TUNER", Color = Color3.fromRGB(68, 84, 115) },
		{ Id = "DYNO", Label = "DYNO", Color = Color3.fromRGB(215, 60, 75) },
		{ Id = "BACK_MENU", Label = "◀ MENU", Color = Color3.fromRGB(48, 56, 78) },
	}
	local SHOP_DOCK_DEFS: { NavDef } = {
		{ Id = "DEALERSHIP", Label = "DEALERSHIP", Color = Color3.fromRGB(45, 178, 92) },
		{ Id = "PARTS_STORE", Label = "PARTS STORE", Color = Color3.fromRGB(235, 135, 35) },
		{ Id = "BACK_MENU", Label = "◀ MENU", Color = Color3.fromRGB(48, 56, 78) },
	}

	local SCENE_PANEL_TABS: { [PanelScene]: { string } } = {
		GARAGE = { "MY_CARS", "INSTALL_PARTS", "PAINT", "TUNING" },
		SHOP = { "DEALERSHIP", "PARTS_STORE" },
		STORY = { "STORY" },
		RACEHUB = { "RACE" },
	}

	local dockButtons: { [string]: TextButton } = {}
	local dockStrokes: { [string]: UIStroke } = {}
	local navBtnList: { { Id: string, Btn: TextButton } } = {}

	local function getDefaultDockButton(): TextButton?
		if #navBtnList > 0 then
			return navBtnList[1].Btn
		end
		return nil
	end

	local function focusFirstPanelButton()
		if InputResponsive.GetState().InputMode ~= "Gamepad" then
			return
		end
		if not panel.Visible then
			return
		end
		for _, desc in ipairs(panelBody:GetDescendants()) do
			if desc:IsA("GuiButton") and desc.Visible and desc.Selectable then
				GuiService.SelectedObject = desc
				return
			end
		end
		GuiService.SelectedObject = closePanelBtn
	end

	updateDockHighlights = function()
		for id, stObj in pairs(dockStrokes) do
			local isAct = (panel.Visible and activeTab == id)
			stObj.Color = if isAct then Color3.fromRGB(255, 225, 85) else Color3.fromRGB(255, 255, 255)
			stObj.Transparency = if isAct then 0 else 0.78
			stObj.Thickness = if isAct then 2.5 else 1
		end
	end

	local function isFullModalScene(sc: PanelScene): boolean
		return sc == "STORY" or sc == "RACEHUB"
	end

	renderActivePanel = function()
		clearBody()
		if activeTab == "STORY" then
			buildStoryPanel()
		elseif activeTab == "RACE" then
			buildRacePanel()
		elseif activeTab == "INSTALL_PARTS" then
			buildInstallPartsPanel()
		elseif activeTab == "PARTS_STORE" then
			buildPartsStorePanel()
		elseif activeTab == "PAINT" then
			buildPaintPanel()
		elseif activeTab == "MY_CARS" then
			buildMyCarsPanel()
		elseif activeTab == "DEALERSHIP" then
			buildDealershipPanel()
		elseif activeTab == "TUNING" then
			buildTuningPanel()
		end
		if updateDockHighlights then
			updateDockHighlights()
		end
		-- Keep gamepad selection valid if the previous button was rebuilt
		if InputResponsive.GetState().InputMode == "Gamepad" and panel.Visible then
			local cur = GuiService.SelectedObject
			if not cur or not cur:IsDescendantOf(gui) then
				task.defer(focusFirstPanelButton)
			end
		end
	end

	closePanelBtn.Activated:Connect(function()
		if isFullModalScene(currentScene) then
			if callbacks.OnBackToMenu then
				callbacks.OnBackToMenu()
			end
			return
		end
		local prevTab = activeTab
		panel.Visible = false
		activeTab = nil
		if updateDockHighlights then
			updateDockHighlights()
		end
		if InputResponsive.GetState().InputMode == "Gamepad" then
			GuiService.SelectedObject = (prevTab and dockButtons[prevTab]) or getDefaultDockButton()
		end
	end)

	-----------------------------------------------------------------
	-- GAMEPAD HINT STRIP (Visible only when Controller is active)
	-----------------------------------------------------------------
	local gamepadHint = Instance.new("TextLabel")
	gamepadHint.Name = "GamepadHint"
	gamepadHint.AnchorPoint = Vector2.new(0.5, 1)
	gamepadHint.Size = UDim2.new(0, 560, 0, 20)
	gamepadHint.Position = UDim2.new(0.5, 0, 1, -72)
	gamepadHint.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	gamepadHint.BackgroundTransparency = 0.2
	gamepadHint.Font = Enum.Font.Code
	gamepadHint.Text = ""
	gamepadHint.TextColor3 = Color3.fromRGB(185, 215, 255)
	gamepadHint.TextSize = 11
	gamepadHint.Visible = false
	gamepadHint.Parent = safeRoot
	corner(gamepadHint, 6)

	-----------------------------------------------------------------
	-- SCENE-AWARE BOTTOM NAVIGATION DOCK (Garage vs Car Shop; hidden on Story/RaceHub)
	-----------------------------------------------------------------
	local dock = Instance.new("Frame")
	dock.Name = "BottomDock"
	dock.AnchorPoint = Vector2.new(0.5, 1)
	dock.Size = UDim2.new(0, 740, 0, 64)
	dock.Position = UDim2.new(0.5, 0, 1, 0)
	dock.BackgroundColor3 = Color3.fromRGB(16, 19, 28)
	dock.BackgroundTransparency = 0.08
	dock.Parent = safeRoot
	corner(dock, 14)
	stroke(dock, Color3.fromRGB(68, 82, 114), 2)

	local function rebuildDockForScene(scene: PanelScene)
		for _, child in ipairs(dock:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		table.clear(dockButtons)
		table.clear(dockStrokes)
		table.clear(navBtnList)

		local defs: { NavDef }? = nil
		if scene == "GARAGE" then
			defs = GARAGE_DOCK_DEFS
		elseif scene == "SHOP" then
			defs = SHOP_DOCK_DEFS
		end

		if not defs then
			dock.Visible = false
			return
		end
		dock.Visible = true

		for _, nav in ipairs(defs) do
			local b = Instance.new("TextButton")
			b.Name = "Nav_" .. nav.Id
			b.BackgroundColor3 = nav.Color
			b.Font = Enum.Font.GothamBlack
			b.Text = nav.Label
			b.TextColor3 = Color3.fromRGB(255, 255, 255)
			b.TextScaled = true
			b.Selectable = true
			b.Parent = dock
			corner(b, 9)
			local bPad = Instance.new("UIPadding")
			bPad.PaddingLeft = UDim.new(0, 4)
			bPad.PaddingRight = UDim.new(0, 4)
			bPad.PaddingTop = UDim.new(0, 4)
			bPad.PaddingBottom = UDim.new(0, 4)
			bPad.Parent = b
			local bTc = Instance.new("UITextSizeConstraint")
			bTc.MinTextSize = 9
			bTc.MaxTextSize = 14
			bTc.Parent = b

			local bStroke = Instance.new("UIStroke")
			bStroke.Color = Color3.fromRGB(255, 255, 255)
			bStroke.Transparency = 0.78
			bStroke.Thickness = 1
			bStroke.Parent = b

			dockButtons[nav.Id] = b
			dockStrokes[nav.Id] = bStroke
			table.insert(navBtnList, { Id = nav.Id, Btn = b })

			b.Activated:Connect(function()
				if nav.Id == "BACK_MENU" then
					panel.Visible = false
					activeTab = nil
					if callbacks.OnBackToMenu then
						callbacks.OnBackToMenu()
					end
					return
				end
				if nav.Id == "DYNO" then
					panel.Visible = false
					activeTab = nil
					if updateDockHighlights then
						updateDockHighlights()
					end
					callbacks.OnStartDyno()
					return
				end
				if activeTab == nav.Id and panel.Visible then
					panel.Visible = false
					activeTab = nil
					if previewedCarId ~= nil then
						previewedCarId = nil
						if callbacks.OnPreviewCar then
							callbacks.OnPreviewCar(nil)
						end
					end
					if updateDockHighlights then
						updateDockHighlights()
					end
				else
					activeTab = nav.Id
					if nav.Id ~= "DEALERSHIP" and previewedCarId ~= nil then
						previewedCarId = nil
						if callbacks.OnPreviewCar then
							callbacks.OnPreviewCar(nil)
						end
					end
					panel.Visible = true
					renderActivePanel()
					if InputResponsive.GetState().InputMode == "Gamepad" then
						task.defer(focusFirstPanelButton)
					end
				end
			end)
		end
	end

	-----------------------------------------------------------------
	-- RESPONSIVE LAYOUT ENGINE (Desktop, Phone Landscape, Phone Portrait)
	-----------------------------------------------------------------
	local function applyLayout(st: InputResponsive.LayoutState)
		local sw = st.SafeSize.X
		local sh = st.SafeSize.Y
		local topH = 0 -- TopBarUI lives inside the Roblox topbar strip above safeRoot!
		local modalMode = isFullModalScene(currentScene)
		local dockH = 0

		-- 1. SCENE-AWARE BOTTOM NAVIGATION DOCK
		if not modalMode and #navBtnList > 0 then
			local count = #navBtnList
			if (st.IsPortrait or sw < 500) and count > 3 then
				local rowH = if st.IsTouchDevice then 44 else 35
				dockH = rowH * 2 + 17
				dock.Size = UDim2.fromOffset(sw, dockH)
				dock.Position = UDim2.new(0.5, 0, 1, 0)

				local padX = 6
				local gapX = 5
				local row1Count = math.ceil(count / 2)
				local row2Count = count - row1Count
				local w1 = math.floor((sw - padX * 2 - gapX * (row1Count - 1)) / row1Count)
				for i = 1, row1Count do
					local b = navBtnList[i].Btn
					b.Size = UDim2.fromOffset(w1, rowH)
					b.Position = UDim2.fromOffset(padX + (i - 1) * (w1 + gapX), 6)
				end
				if row2Count > 0 then
					local w2 = math.floor((sw - padX * 2 - gapX * (row2Count - 1)) / row2Count)
					for i = row1Count + 1, count do
						local col = i - row1Count - 1
						local b = navBtnList[i].Btn
						b.Size = UDim2.fromOffset(w2, rowH)
						b.Position = UDim2.fromOffset(padX + col * (w2 + gapX), 6 + rowH + 5)
					end
				end
			else
				dockH = if st.IsTouchDevice then 56 elseif st.IsCompact then 46 else 60
				local maxDockW = if count <= 3 then 480 else 740
				local dockW = math.min(maxDockW, sw)
				dock.Size = UDim2.fromOffset(dockW, dockH)
				dock.Position = UDim2.new(0.5, 0, 1, 0)

				local padX = if st.IsCompact then 6 else 12
				local gapX = if st.IsCompact then 5 else 8
				local btnH = math.max(if st.IsTouchDevice then 44 else 32, dockH - (if st.IsCompact then 10 else 14))
				local btnW = math.floor((dockW - padX * 2 - gapX * (count - 1)) / count)
				for i, entry in ipairs(navBtnList) do
					entry.Btn.Size = UDim2.fromOffset(btnW, btnH)
					entry.Btn.Position = UDim2.new(0, padX + (i - 1) * (btnW + gapX), 0.5, -math.floor(btnH / 2))
				end
			end
		end

		-- 2. GAMEPAD HINT BAR
		local showGamepadHint = (st.InputMode == "Gamepad")
		gamepadHint.Visible = showGamepadHint
		local hintExtraH = if showGamepadHint then 24 else 0
		if showGamepadHint then
			gamepadHint.Size = UDim2.fromOffset(math.min(580, sw), 20)
			gamepadHint.Position = UDim2.new(0.5, 0, 1, -(dockH + 4))
			if currentScene == "GARAGE" then
				gamepadHint.Text = string.format(
					"[%s] TABS  •  [%s] SUB-TAB  •  [%s] SELECT  •  [%s] BACK  •  [%s] DYNO",
					InputResponsive.GetGlyph("TABS", st),
					InputResponsive.GetGlyph("SUBTABS", st),
					InputResponsive.GetGlyph("CONFIRM", st),
					InputResponsive.GetGlyph("BACK", st),
					InputResponsive.GetGlyph("DYNO", st)
				)
			elseif currentScene == "SHOP" then
				gamepadHint.Text = string.format(
					"[%s] TABS  •  [%s] FILTER  •  [%s] BUY  •  [%s] BACK",
					InputResponsive.GetGlyph("TABS", st),
					InputResponsive.GetGlyph("SUBTABS", st),
					InputResponsive.GetGlyph("CONFIRM", st),
					InputResponsive.GetGlyph("BACK", st)
				)
			else
				gamepadHint.Text = string.format(
					"[%s] SUB-TAB  •  [%s] RACE  •  [%s] BACK TO PLAY MENU",
					InputResponsive.GetGlyph("SUBTABS", st),
					InputResponsive.GetGlyph("CONFIRM", st),
					InputResponsive.GetGlyph("BACK", st)
				)
			end
		end

		-- 3. PANEL HEADER BUTTON (◀ BACK on Story/RaceHub vs X close on Garage/Shop)
		local closeH = if st.IsTouchDevice then 44 else 34
		if modalMode then
			closePanelBtn.Size = UDim2.fromOffset(88, closeH)
			closePanelBtn.Position = UDim2.new(1, -94, 0, 4)
			closePanelBtn.Text = "◀ BACK"
			closePanelBtn.TextSize = 12
			closePanelBtn.BackgroundColor3 = Color3.fromRGB(54, 66, 94)
			panelTitle.Size = UDim2.new(1, -112, 0, 36)
		else
			closePanelBtn.Size = UDim2.fromOffset(closeH, closeH)
			closePanelBtn.Position = UDim2.new(1, -(closeH + 6), 0, 4)
			closePanelBtn.Text = "X"
			closePanelBtn.TextSize = 16
			closePanelBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 72)
			panelTitle.Size = UDim2.new(1, -(closeH + 18), 0, 36)
		end

		-- 4. ADAPTIVE PANEL (Centered Full-Height Hub for Story/RaceHub; Side Slide-Over / Portrait Sheet for Garage/Shop)
		local availH = math.max(180, sh - topH - dockH - hintExtraH - 10)
		if modalMode then
			local modalW = if st.IsPortrait then sw else math.clamp(math.floor(sw * 0.72), 460, 680)
			panel.AnchorPoint = Vector2.new(0.5, 0)
			panel.Size = UDim2.fromOffset(modalW, availH)
			panel.Position = UDim2.new(0.5, 0, 0, topH + 4)
			panelTitle.TextSize = if st.IsPortrait then 16 else 19
		elseif st.IsPortrait or sw < 520 then
			local sheetH = math.clamp(math.floor(availH * 0.64), 220, availH)
			panel.AnchorPoint = Vector2.new(0.5, 1)
			panel.Size = UDim2.fromOffset(sw, sheetH)
			panel.Position = UDim2.new(0.5, 0, 1, -(dockH + hintExtraH + 6))
			panelTitle.TextSize = 15
		elseif st.IsCompact then
			local pW = math.clamp(math.floor(sw * 0.56), 296, 420)
			panel.AnchorPoint = Vector2.new(1, 0)
			panel.Size = UDim2.fromOffset(pW, availH)
			panel.Position = UDim2.new(1, 0, 0, topH + 4)
			panelTitle.TextSize = 16
		else
			panel.AnchorPoint = Vector2.new(1, 0)
			panel.Size = UDim2.fromOffset(428, availH)
			panel.Position = UDim2.new(1, 0, 0, topH + 6)
			panelTitle.TextSize = 19
		end
		panelBody.ScrollBarThickness = if st.IsTouchDevice then 8 else 6

		-- 5. TOAST & DYNO CARD
		toastLbl.Size = UDim2.fromOffset(math.min(440, sw - 12), if st.IsCompact then 28 else 32)
		toastLbl.Position = UDim2.new(0.5, 0, 0, topH + 6)
		toastLbl.TextSize = if st.IsCompact then 12 else 14

		dynoCard.Size = UDim2.fromOffset(math.min(360, sw - 16), if st.IsCompact then 104 else 118)
		dynoCard.Position = UDim2.new(0.5, 0, 0, topH + 8)

		-- 6. 8-CAR BRACKET TOURNAMENT MODAL (Responsive Scale + Portrait Horizontal Scroll)
		local centerX = st.SafeLeft + st.SafeSize.X * 0.5
		local centerY = st.SafeTop + st.SafeSize.Y * 0.5
		bracketBox.Position = UDim2.fromOffset(math.floor(centerX), math.floor(centerY))
		if st.IsPortrait or sw < 520 then
			local bW = math.min(sw - 10, 480)
			local bH = math.min(470, sh - 16)
			bracketBox.Size = UDim2.fromOffset(bW, bH)
			bracketScale.Scale = 1
			bracketContent.Size = UDim2.new(1, -24, 1, -162)
			bracketContent.Position = UDim2.fromOffset(12, 94)
		else
			bracketBox.Size = UDim2.fromOffset(760, 470)
			bracketScale.Scale = math.clamp(math.min((sw - 14) / 760, (sh - 14) / 470), 0.52, 1.0)
			bracketContent.Size = UDim2.new(1, -32, 0, 302)
			bracketContent.Position = UDim2.fromOffset(16, 94)
		end
	end

	rebuildDockForScene(currentScene)
	applyLayout(InputResponsive.GetState())
	InputResponsive.OnChanged(applyLayout)

	-----------------------------------------------------------------
	-- PUBLIC METHODS
	-----------------------------------------------------------------
	local api = {}

	function api.GetScene(): PanelScene
		return currentScene
	end

	function api.ShowScene(scene: PanelScene, initialTab: string?)
		currentScene = scene
		gui.Enabled = true
		dynoCard.Visible = false
		confirmSellCarId = nil
		previewedCarId = nil
		if scene == "SHOP" then
			shopPartCarId = currentProfile.SelectedCar
		end

		rebuildDockForScene(scene)

		if scene == "STORY" then
			activeTab = "STORY"
			panel.Visible = true
		elseif scene == "RACEHUB" then
			activeTab = "RACE"
			panel.Visible = true
		elseif scene == "SHOP" then
			activeTab = initialTab or "DEALERSHIP"
			panel.Visible = true
		else
			-- GARAGE: show the 2D Pixel Garage unobstructed unless an initialTab was requested
			activeTab = initialTab
			panel.Visible = (initialTab ~= nil)
		end

		applyLayout(InputResponsive.GetState())
		if panel.Visible and activeTab then
			renderActivePanel()
		elseif updateDockHighlights then
			updateDockHighlights()
		end
		task.defer(api.FocusDefault)
	end

	function api.SetVisible(visible: boolean)
		gui.Enabled = visible
		if not visible then
			dynoCard.Visible = false
			bracketBackdrop.Visible = false
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
		else
			applyLayout(InputResponsive.GetState())
		end
	end

	function api.SetMutedVisual(_muted: boolean)
		-- Mute button now lives in TopBarUI
	end

	function api.IsPanelOpen(): boolean
		return gui.Enabled and panel.Visible
	end

	function api.IsBracketOpen(): boolean
		return gui.Enabled and bracketBackdrop.Visible
	end

	function api.FocusDefault()
		if not gui.Enabled or InputResponsive.GetState().InputMode ~= "Gamepad" then
			return
		end
		if bracketBackdrop.Visible and bracketPrimaryBtn then
			GuiService.SelectedObject = bracketPrimaryBtn
		elseif panel.Visible then
			focusFirstPanelButton()
		else
			GuiService.SelectedObject = getDefaultDockButton()
		end
	end

	function api.CycleTab(delta: number)
		if not gui.Enabled or bracketBackdrop.Visible then
			return
		end
		local tabs = SCENE_PANEL_TABS[currentScene]
		if not tabs or #tabs <= 1 then
			return
		end
		local idx = 1
		if activeTab and panel.Visible then
			local found = table.find(tabs, activeTab)
			if found then
				idx = ((found - 1 + delta) % #tabs) + 1
			end
		elseif delta < 0 then
			idx = #tabs
		end
		activeTab = tabs[idx]
		panel.Visible = true
		renderActivePanel()
		task.defer(focusFirstPanelButton)
	end

	function api.CycleSubTab(delta: number)
		if not gui.Enabled or bracketBackdrop.Visible or not panel.Visible or not activeTab then
			return
		end
		if activeTab == "STORY" then
			local count = math.max(1, #GameConfig.STORY_CHAPTERS)
			selectedStoryChapterIdx = ((selectedStoryChapterIdx - 1 + delta) % count) + 1
			renderActivePanel()
		elseif activeTab == "RACE" then
			local subs: { "LEAGUES" | "QUICK" | "TOURNAMENTS" | "GHOSTS" } = { "LEAGUES", "QUICK", "TOURNAMENTS", "GHOSTS" }
			local curIdx = table.find(subs, selectedRaceSubTab) or 1
			selectedRaceSubTab = subs[((curIdx - 1 + delta) % #subs) + 1]
			renderActivePanel()
		elseif activeTab == "INSTALL_PARTS" or activeTab == "PARTS_STORE" then
			local cats = GameConfig.UPGRADE_CATEGORIES
			local curIdx = table.find(cats, selectedPartCategory) or 1
			selectedPartCategory = cats[((curIdx - 1 + delta) % #cats) + 1]
			renderActivePanel()
		elseif activeTab == "MY_CARS" then
			local ownedCount = 0
			for _, car in ipairs(GameConfig.CARS) do
				local isOwned = (currentProfile.GarageSlots and currentProfile.GarageSlots[car.Id] ~= nil)
					or (currentProfile.OwnedCars and currentProfile.OwnedCars[car.Id] == true)
				if isOwned then
					ownedCount += 1
				end
			end
			ownedCount = math.max(1, ownedCount)
			confirmSellCarId = nil
			carouselIndex = ((carouselIndex - 1 + delta) % ownedCount) + 1
			renderActivePanel()
		elseif activeTab == "DEALERSHIP" then
			local classes = { "ALL", "D", "C", "B", "A", "S", "R1", "R2", "X" }
			local curIdx = table.find(classes, selectedClassFilter) or 1
			selectedClassFilter = classes[((curIdx - 1 + delta) % #classes) + 1]
			renderActivePanel()
		elseif activeTab == "PAINT" then
			local slot = GameConfig.GetCarSlot(currentProfile)
			local carStats = CarPhysics.ComputeStats(currentProfile)
			local rh = (slot.Cosmetics.RideHeight or 0) + (delta * 0.1)
			callbacks.OnUpdateCosmetics({ RideHeight = math.clamp(rh, carStats.StanceMin, carStats.StanceMax) })
		end
		task.defer(focusFirstPanelButton)
	end

	-- Returns true if handled locally (closed bracket or closed side panel);
	-- returns false when at top level of the scene (caller should navigate back to Main/Play Menu).
	function api.HandleBack(): boolean
		if not gui.Enabled then
			return false
		end
		if bracketBackdrop.Visible then
			bracketBackdrop.Visible = false
			if InputResponsive.GetState().InputMode == "Gamepad" then
				task.defer(api.FocusDefault)
			end
			return true
		end
		if isFullModalScene(currentScene) then
			return false
		end
		if panel.Visible then
			local prevTab = activeTab
			panel.Visible = false
			activeTab = nil
			if updateDockHighlights then
				updateDockHighlights()
			end
			if InputResponsive.GetState().InputMode == "Gamepad" then
				GuiService.SelectedObject = (prevTab and dockButtons[prevTab]) or getDefaultDockButton()
			end
			return true
		end
		return false
	end

	function api.SetStorySeriesState(series: any?)
		activeStorySeries = series
		if panel.Visible and activeTab == "STORY" then
			renderActivePanel()
		end
	end

	function api.OpenTab(tabId: string)
		activeTab = tabId
		panel.Visible = true
		renderActivePanel()
		if InputResponsive.GetState().InputMode == "Gamepad" then
			task.defer(focusFirstPanelButton)
		end
	end

	function api.SetTournamentState(bracket: any?, openModal: boolean?)
		activeTournament = bracket
		if bracket then
			if bracket.Status ~= "ACTIVE" then
				bracketViewSide = "GRAND_FINALS"
			elseif bracket.ActiveBracketSide == "LOSERS" then
				bracketViewSide = "LOSERS"
			elseif bracket.ActiveBracketSide == "GRAND_FINALS" then
				bracketViewSide = "GRAND_FINALS"
			else
				bracketViewSide = "WINNERS"
			end
		end
		if openModal and bracket then
			renderBracketModal()
			bracketBackdrop.Visible = true
			if InputResponsive.GetState().InputMode == "Gamepad" and bracketPrimaryBtn then
				GuiService.SelectedObject = bracketPrimaryBtn
			end
		elseif bracketBackdrop.Visible then
			renderBracketModal()
		end
		if panel.Visible and activeTab == "RACE" then
			renderActivePanel()
		end
	end

	function api.SetTournamentReplays(replays: { any }?)
		savedReplays = if type(replays) == "table" then replays else {}
		if panel.Visible and activeTab == "RACE" and selectedRaceSubTab == "TOURNAMENTS" then
			renderActivePanel()
		end
		if bracketBackdrop.Visible then
			renderBracketModal()
		end
	end

	function api.SetCommunityGhosts(trackId: string, distanceName: string, list: { any }?)
		if trackId == selectedTrackId and distanceName == selectedDistance then
			communityGhosts = if type(list) == "table" then list else {}
			if panel.Visible and activeTab == "RACE" and selectedRaceSubTab == "GHOSTS" then
				renderActivePanel()
			end
		end
	end

	function api.ShowToast(msg: string, isError: boolean?)
		toastLbl.Text = msg
		toastLbl.TextColor3 = if isError then Color3.fromRGB(255, 105, 115) else Color3.fromRGB(115, 245, 165)
		toastLbl.Visible = true
		task.delay(2.4, function()
			if toastLbl.Text == msg then
				toastLbl.Visible = false
			end
		end)
	end

	function api.UpdateProfile(profile: any)
		currentProfile = profile
		if panel.Visible and activeTab then
			renderActivePanel()
		end
	end

	function api.SetDynoDisplay(visible: boolean, title: string?, body: string?)
		dynoCard.Visible = visible
		if title then
			dynoTitle.Text = title
		end
		if body then
			dynoBody.Text = body
		end
	end

	return api
end

return GarageUI
