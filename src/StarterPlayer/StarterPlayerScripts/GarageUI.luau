--!strict
-- GarageUI.luau
-- Pixel Car Racer inspired Garage HUD: Race Selector, Parts Shop, Paint & Stance, Dealership, Gear Tuner, and Live Dyno.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))

local GarageUI = {}

export type GarageCallbacks = {
	OnStartRace: (opponentId: string, trackId: string, distanceName: string, isAuto: boolean) -> (),
	OnSelectTrack: ((trackId: string) -> ())?,
	OnBuyOrEquipUpgrade: (category: string, upgradeId: string) -> (),
	OnBuyOrSelectCar: (carId: string) -> (),
	OnSellCar: ((carId: string) -> ())?,
	OnUpdateCosmetics: (cosmetics: any) -> (),
	OnUpdateTuning: (tuning: any) -> (),
	OnStartDyno: () -> (),
}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 1.5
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
	gui.Enabled = true
	gui.Parent = playerGui

	local currentProfile: any = GameConfig.CreateDefaultProfile()
	local activeTab: string? = nil
	local selectedPartCategory = "Engine"
	local selectedTrackId = "alpine_highway"
	local selectedDistance = "1/4 Mile"
	local isAutoTrans = false
	local selectedClassFilter = "ALL"
	local carouselIndex = 1
	local confirmSellCarId: string? = nil

	-----------------------------------------------------------------
	-- TOP HEADER BAR
	-----------------------------------------------------------------
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.new(1, -32, 0, 66)
	topBar.Position = UDim2.new(0, 16, 0, 14)
	topBar.BackgroundColor3 = Color3.fromRGB(16, 19, 28)
	topBar.BackgroundTransparency = 0.08
	topBar.Parent = gui
	corner(topBar, 12)
	stroke(topBar, Color3.fromRGB(62, 74, 102), 2)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(0, 260, 0, 34)
	titleLbl.Position = UDim2.new(0, 18, 0, 6)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBlack
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Text = "PIXEL DRAG RACER"
	titleLbl.TextColor3 = Color3.fromRGB(255, 210, 65)
	titleLbl.TextSize = 22
	titleLbl.Parent = topBar

	local subStatsLbl = Instance.new("TextLabel")
	subStatsLbl.Size = UDim2.new(0, 380, 0, 20)
	subStatsLbl.Position = UDim2.new(0, 18, 0, 38)
	subStatsLbl.BackgroundTransparency = 1
	subStatsLbl.Font = Enum.Font.Code
	subStatsLbl.TextXAlignment = Enum.TextXAlignment.Left
	subStatsLbl.Text = "WINS: 0  |  BEST 1/4: --"
	subStatsLbl.TextColor3 = Color3.fromRGB(160, 175, 205)
	subStatsLbl.TextSize = 13
	subStatsLbl.Parent = topBar

	-- Car Class + HP Card (Center Top)
	local carBadge = Instance.new("TextLabel")
	carBadge.Size = UDim2.new(0, 360, 0, 44)
	carBadge.Position = UDim2.new(0.5, -180, 0.5, -22)
	carBadge.BackgroundColor3 = Color3.fromRGB(24, 29, 44)
	carBadge.Font = Enum.Font.Code
	carBadge.Text = "[D] CIVIC HATCH '92 | 175 HP | 2350 LBS"
	carBadge.TextColor3 = Color3.fromRGB(235, 240, 255)
	carBadge.TextSize = 14
	carBadge.Parent = topBar
	corner(carBadge, 8)
	stroke(carBadge, Color3.fromRGB(80, 96, 130), 1.5)

	-- Cash Pill (Right Top)
	local cashLbl = Instance.new("TextLabel")
	cashLbl.Size = UDim2.new(0, 190, 0, 44)
	cashLbl.Position = UDim2.new(1, -204, 0.5, -22)
	cashLbl.BackgroundColor3 = Color3.fromRGB(24, 62, 42)
	cashLbl.Font = Enum.Font.Code
	cashLbl.Text = "$3,500"
	cashLbl.TextColor3 = Color3.fromRGB(95, 250, 145)
	cashLbl.TextSize = 24
	cashLbl.Parent = topBar
	corner(cashLbl, 10)
	stroke(cashLbl, Color3.fromRGB(65, 195, 115), 2)

	-- Toast notification banner
	local toastLbl = Instance.new("TextLabel")
	toastLbl.Size = UDim2.new(0, 420, 0, 34)
	toastLbl.Position = UDim2.new(0.5, -210, 0, 90)
	toastLbl.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
	toastLbl.Font = Enum.Font.GothamBold
	toastLbl.Text = ""
	toastLbl.TextColor3 = Color3.fromRGB(115, 245, 165)
	toastLbl.TextSize = 15
	toastLbl.Visible = false
	toastLbl.ZIndex = 15
	toastLbl.Parent = gui
	corner(toastLbl, 8)
	stroke(toastLbl, Color3.fromRGB(85, 200, 135), 1.5)

	-- Dyno Live Readout Overlay (center-top during dyno pull)
	local dynoCard = Instance.new("Frame")
	dynoCard.Size = UDim2.new(0, 360, 0, 120)
	dynoCard.Position = UDim2.new(0.5, -180, 0, 100)
	dynoCard.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	dynoCard.BackgroundTransparency = 0.08
	dynoCard.Visible = false
	dynoCard.ZIndex = 12
	dynoCard.Parent = gui
	corner(dynoCard, 12)
	stroke(dynoCard, Color3.fromRGB(255, 150, 45), 2)

	local dynoTitle = Instance.new("TextLabel")
	dynoTitle.Size = UDim2.new(1, -16, 0, 26)
	dynoTitle.Position = UDim2.new(0, 8, 0, 8)
	dynoTitle.BackgroundTransparency = 1
	dynoTitle.Font = Enum.Font.GothamBlack
	dynoTitle.Text = "DYNO PULL IN PROGRESS..."
	dynoTitle.TextColor3 = Color3.fromRGB(255, 195, 65)
	dynoTitle.TextSize = 16
	dynoTitle.ZIndex = 13
	dynoTitle.Parent = dynoCard

	local dynoBody = Instance.new("TextLabel")
	dynoBody.Size = UDim2.new(1, -24, 0, 76)
	dynoBody.Position = UDim2.new(0, 12, 0, 36)
	dynoBody.BackgroundTransparency = 1
	dynoBody.Font = Enum.Font.Code
	dynoBody.Text = "RPM: 1000   WHP: 0"
	dynoBody.TextColor3 = Color3.fromRGB(235, 242, 255)
	dynoBody.TextSize = 18
	dynoBody.ZIndex = 13
	dynoBody.Parent = dynoCard

	-----------------------------------------------------------------
	-- RIGHT SLIDE-OVER PANEL (Leaves left/center open to view car!)
	-----------------------------------------------------------------
	local panel = Instance.new("Frame")
	panel.Name = "SidePanel"
	panel.Size = UDim2.new(0, 420, 1, -188)
	panel.Position = UDim2.new(1, -436, 0, 92)
	panel.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	panel.BackgroundTransparency = 0.06
	panel.Visible = false
	panel.Parent = gui
	corner(panel, 12)
	stroke(panel, Color3.fromRGB(68, 82, 114), 2)

	local panelTitle = Instance.new("TextLabel")
	panelTitle.Size = UDim2.new(1, -54, 0, 40)
	panelTitle.Position = UDim2.new(0, 16, 0, 6)
	panelTitle.BackgroundTransparency = 1
	panelTitle.Font = Enum.Font.GothamBlack
	panelTitle.TextXAlignment = Enum.TextXAlignment.Left
	panelTitle.Text = "MENU"
	panelTitle.TextColor3 = Color3.fromRGB(255, 215, 75)
	panelTitle.TextSize = 20
	panelTitle.Parent = panel

	local closePanelBtn = Instance.new("TextButton")
	closePanelBtn.Size = UDim2.new(0, 32, 0, 32)
	closePanelBtn.Position = UDim2.new(1, -42, 0, 10)
	closePanelBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 72)
	closePanelBtn.Font = Enum.Font.GothamBlack
	closePanelBtn.Text = "X"
	closePanelBtn.TextColor3 = Color3.fromRGB(240, 240, 245)
	closePanelBtn.TextSize = 16
	closePanelBtn.Parent = panel
	corner(closePanelBtn, 8)

	local panelBody = Instance.new("ScrollingFrame")
	panelBody.Size = UDim2.new(1, -24, 1, -60)
	panelBody.Position = UDim2.new(0, 12, 0, 50)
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

	local function clearBody()
		for _, child in ipairs(panelBody:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
	end

	-----------------------------------------------------------------
	-- PANEL CONTENT BUILDERS
	-----------------------------------------------------------------
	local renderActivePanel: () -> ()

	local function buildRacePanel()
		panelTitle.Text = "DRAG RACE SETUP"

		local activeTrack = GameConfig.GetTrackById(selectedTrackId)
		if not GameConfig.TrackSupportsDistance(activeTrack.Id, selectedDistance) then
			selectedDistance = GameConfig.GetTrackDefaultDistance(activeTrack.Id)
		end

		-- Track selector header + 2x3 grid of all 6 biomes
		local trkHdr = Instance.new("TextLabel")
		trkHdr.Size = UDim2.new(1, -4, 0, 20)
		trkHdr.BackgroundTransparency = 1
		trkHdr.Font = Enum.Font.GothamBold
		trkHdr.TextXAlignment = Enum.TextXAlignment.Left
		trkHdr.Text = "SELECT TRACK BIOME"
		trkHdr.TextColor3 = Color3.fromRGB(165, 190, 230)
		trkHdr.TextSize = 12
		trkHdr.Parent = panelBody

		local trkGrid = Instance.new("Frame")
		trkGrid.Size = UDim2.new(1, -4, 0, 114)
		trkGrid.BackgroundTransparency = 1
		trkGrid.Parent = panelBody

		for idx, trk in ipairs(GameConfig.TRACKS) do
			local col = (idx - 1) % 2
			local row = math.floor((idx - 1) / 2)
			local isSel = (trk.Id == activeTrack.Id)
			local tb = Instance.new("TextButton")
			tb.Size = UDim2.new(0.49, 0, 0, 34)
			tb.Position = UDim2.new(col * 0.51, 0, 0, row * 38)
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
			tb.MouseButton1Click:Connect(function()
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

		-- Active Track physics & weather summary strip
		local trkInfo = Instance.new("TextLabel")
		trkInfo.Size = UDim2.new(1, -4, 0, 26)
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

		-- Distance selector filtered strictly to the active track's supported distances!
		local distRow = Instance.new("Frame")
		distRow.Size = UDim2.new(1, -4, 0, 36)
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
			db.MouseButton1Click:Connect(function()
				selectedDistance = dName
				renderActivePanel()
			end)
		end

		-- Transmission toggle
		local transBtn = Instance.new("TextButton")
		transBtn.Size = UDim2.new(1, -4, 0, 36)
		transBtn.BackgroundColor3 = Color3.fromRGB(42, 48, 68)
		transBtn.Font = Enum.Font.GothamBold
		transBtn.Text = if isAutoTrans then "TRANSMISSION: EASY AUTO" else "TRANSMISSION: MANUAL SHIFT (PCR)"
		transBtn.TextColor3 = Color3.fromRGB(255, 220, 105)
		transBtn.TextSize = 13
		transBtn.Parent = panelBody
		corner(transBtn, 8)
		transBtn.MouseButton1Click:Connect(function()
			isAutoTrans = not isAutoTrans
			renderActivePanel()
		end)

		-- Opponent cards
		for _, opp in ipairs(GameConfig.OPPONENTS) do
			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -4, 0, 96)
			card.BackgroundColor3 = Color3.fromRGB(24, 29, 44)
			card.Parent = panelBody
			corner(card, 10)
			stroke(card, Color3.fromRGB(58, 70, 98), 1.5)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0.62, 0, 0, 26)
			nameLbl.Position = UDim2.new(0, 12, 0, 8)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBlack
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.Text = opp.Name
			nameLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
			nameLbl.TextSize = 17
			nameLbl.Parent = card

			local diffTag = Instance.new("TextLabel")
			diffTag.Size = UDim2.new(0, 84, 0, 22)
			diffTag.Position = UDim2.new(0, 12, 0, 36)
			diffTag.BackgroundColor3 = Color3.fromRGB(opp.BadgeColor[1], opp.BadgeColor[2], opp.BadgeColor[3])
			diffTag.Font = Enum.Font.GothamBlack
			diffTag.Text = opp.DifficultyLabel
			diffTag.TextColor3 = Color3.fromRGB(16, 18, 24)
			diffTag.TextSize = 11
			diffTag.Parent = card
			corner(diffTag, 5)

			local distScale = GameConfig.TRACK.DISTANCE_REWARD_SCALE[selectedDistance] or 1.0
			local estTargetET = CarPhysics.ComputeOpponentTargetET(opp.TargetQuarterET, selectedDistance, activeTrack)
			local etText = string.format("TARGET: ~%.2fs", estTargetET)
			local infoLbl = Instance.new("TextLabel")
			infoLbl.Size = UDim2.new(0.62, 0, 0, 24)
			infoLbl.Position = UDim2.new(0, 12, 0, 64)
			infoLbl.BackgroundTransparency = 1
			infoLbl.Font = Enum.Font.Code
			infoLbl.TextXAlignment = Enum.TextXAlignment.Left
			infoLbl.Text = string.format("%s  |  WIN %s", etText, formatMoney(math.floor(opp.Reward * distScale)))
			infoLbl.TextColor3 = Color3.fromRGB(130, 235, 165)
			infoLbl.TextSize = 13
			infoLbl.Parent = card

			local goBtn = Instance.new("TextButton")
			goBtn.Size = UDim2.new(0, 108, 0, 52)
			goBtn.Position = UDim2.new(1, -120, 0.5, -26)
			goBtn.BackgroundColor3 = Color3.fromRGB(45, 185, 95)
			goBtn.Font = Enum.Font.GothamBlack
			goBtn.Text = "RACE!"
			goBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			goBtn.TextSize = 18
			goBtn.Parent = card
			corner(goBtn, 9)
			goBtn.MouseButton1Click:Connect(function()
				panel.Visible = false
				activeTab = nil
				callbacks.OnStartRace(opp.Id, activeTrack.Id, selectedDistance, isAutoTrans)
			end)
		end
	end

	local function buildPartsPanel()
		local activeCar = GameConfig.GetCarById(currentProfile.SelectedCar)
		local slot = GameConfig.GetCarSlot(currentProfile)
		panelTitle.Text = "PARTS: " .. string.upper(activeCar.Name)

		-- Category selector row (2 rows of 4 for all 8 categories!)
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
			b.MouseButton1Click:Connect(function()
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
			card.BackgroundColor3 = if equipped then Color3.fromRGB(26, 48, 42) else Color3.fromRGB(24, 29, 44)
			card.Parent = panelBody
			corner(card, 9)
			stroke(card, if equipped then Color3.fromRGB(70, 220, 130) else Color3.fromRGB(56, 66, 92), 1.5)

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

			local specLbl = Instance.new("TextLabel")
			specLbl.Size = UDim2.new(0.65, 0, 0, 24)
			specLbl.Position = UDim2.new(0, 12, 0, 40)
			specLbl.BackgroundTransparency = 1
			specLbl.Font = Enum.Font.Code
			specLbl.TextXAlignment = Enum.TextXAlignment.Left
			specLbl.Text = table.concat(specs, "  |  ")
			specLbl.TextColor3 = Color3.fromRGB(140, 205, 255)
			specLbl.TextSize = 12
			specLbl.Parent = card

			local actBtn = Instance.new("TextButton")
			actBtn.Size = UDim2.new(0, 112, 0, 42)
			actBtn.Position = UDim2.new(1, -124, 0.5, -21)
			actBtn.Font = Enum.Font.GothamBlack
			actBtn.TextSize = 13
			actBtn.Parent = card
			corner(actBtn, 8)

			if equipped then
				actBtn.BackgroundColor3 = Color3.fromRGB(45, 140, 85)
				actBtn.Text = "EQUIPPED"
				actBtn.TextColor3 = Color3.fromRGB(230, 255, 240)
			elseif owned then
				actBtn.BackgroundColor3 = Color3.fromRGB(65, 115, 215)
				actBtn.Text = "EQUIP"
				actBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			else
				local canAfford = (currentProfile.Cash or 0) >= item.Price
				actBtn.BackgroundColor3 = if canAfford then Color3.fromRGB(235, 155, 35) else Color3.fromRGB(65, 68, 78)
				actBtn.Text = formatMoney(item.Price)
				actBtn.TextColor3 = if canAfford then Color3.fromRGB(18, 20, 26) else Color3.fromRGB(165, 170, 180)
			end

			actBtn.MouseButton1Click:Connect(function()
				if not equipped then
					callbacks.OnBuyOrEquipUpgrade(selectedPartCategory, item.Id)
				end
			end)
		end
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
		paintGrid.Size = UDim2.new(1, -4, 0, 96)
		paintGrid.BackgroundTransparency = 1
		paintGrid.Parent = panelBody

		for i, p in ipairs(GameConfig.PAINTS) do
			local col = (i - 1) % 5
			local row = math.floor((i - 1) / 5)
			local sw = Instance.new("TextButton")
			sw.Size = UDim2.new(0, 68, 0, 40)
			sw.Position = UDim2.new(0, col * 76, 0, row * 48)
			sw.BackgroundColor3 = Color3.fromRGB(p.RGB[1], p.RGB[2], p.RGB[3])
			sw.Text = ""
			sw.Parent = paintGrid
			corner(sw, 8)
			stroke(sw, Color3.fromRGB(235, 240, 250), 1.5)
			sw.MouseButton1Click:Connect(function()
				callbacks.OnUpdateCosmetics({ Paint = p.RGB })
			end)
		end

		addSectionHeader("WHEEL RIM FINISH")
		local rimGrid = Instance.new("Frame")
		rimGrid.Size = UDim2.new(1, -4, 0, 44)
		rimGrid.BackgroundTransparency = 1
		rimGrid.Parent = panelBody

		for i, r in ipairs(GameConfig.RIM_COLORS) do
			local sw = Instance.new("TextButton")
			sw.Size = UDim2.new(0, 56, 0, 38)
			sw.Position = UDim2.new(0, (i - 1) * 63, 0, 0)
			sw.BackgroundColor3 = Color3.fromRGB(r.RGB[1], r.RGB[2], r.RGB[3])
			sw.Text = ""
			sw.Parent = rimGrid
			corner(sw, 19)
			stroke(sw, Color3.fromRGB(220, 228, 240), 1.5)
			sw.MouseButton1Click:Connect(function()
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
			b.MouseButton1Click:Connect(function()
				callbacks.OnUpdateCosmetics({ Spoiler = sp.Id })
			end)
		end

		addSectionHeader("LIVERIES & RACING STRIPES")
		local livGrid = Instance.new("Frame")
		livGrid.Size = UDim2.new(1, -4, 0, 122)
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
			b.MouseButton1Click:Connect(function()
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
		ugToggle.Size = UDim2.new(0, 74, 0, 36)
		ugToggle.BackgroundColor3 = if ugOn then Color3.fromRGB(45, 180, 115) else Color3.fromRGB(58, 64, 82)
		ugToggle.Font = Enum.Font.GothamBlack
		ugToggle.Text = if ugOn then "ON" else "OFF"
		ugToggle.TextColor3 = Color3.fromRGB(255, 255, 255)
		ugToggle.TextSize = 13
		ugToggle.Parent = ugRow
		corner(ugToggle, 8)
		ugToggle.MouseButton1Click:Connect(function()
			callbacks.OnUpdateCosmetics({ UnderglowEnabled = not ugOn })
		end)

		for i, uc in ipairs(GameConfig.UNDERGLOW_COLORS) do
			local sw = Instance.new("TextButton")
			sw.Size = UDim2.new(0, 44, 0, 34)
			sw.Position = UDim2.new(0, 82 + (i - 1) * 50, 0, 1)
			sw.BackgroundColor3 = Color3.fromRGB(uc.RGB[1], uc.RGB[2], uc.RGB[3])
			sw.Text = ""
			sw.Parent = ugRow
			corner(sw, 8)
			stroke(sw, Color3.fromRGB(235, 240, 250), 1.5)
			sw.MouseButton1Click:Connect(function()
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
			b.MouseButton1Click:Connect(function()
				callbacks.OnUpdateCosmetics({ TireLettering = tl.Code })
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
		lowerBtn.MouseButton1Click:Connect(function()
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
		raiseBtn.MouseButton1Click:Connect(function()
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

	local function buildCarsPanel()
		panelTitle.Text = "GARAGE CAROUSEL & DEALERSHIP"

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

		-- MY GARAGE CAROUSEL CARD
		local garageCard = Instance.new("Frame")
		garageCard.Size = UDim2.new(1, -4, 0, 128)
		garageCard.BackgroundColor3 = Color3.fromRGB(22, 34, 48)
		garageCard.Parent = panelBody
		corner(garageCard, 10)
		stroke(garageCard, Color3.fromRGB(90, 175, 255), 2)

		local gHeader = Instance.new("TextLabel")
		gHeader.Size = UDim2.new(1, -24, 0, 20)
		gHeader.Position = UDim2.new(0, 12, 0, 6)
		gHeader.BackgroundTransparency = 1
		gHeader.Font = Enum.Font.GothamBlack
		gHeader.TextXAlignment = Enum.TextXAlignment.Left
		gHeader.Text = string.format("MY GARAGE (%d / %d OWNED)", carouselIndex, #ownedList)
		gHeader.TextColor3 = Color3.fromRGB(130, 210, 255)
		gHeader.TextSize = 11
		gHeader.Parent = garageCard

		local gName = Instance.new("TextLabel")
		gName.Size = UDim2.new(1, -96, 0, 24)
		gName.Position = UDim2.new(0, 48, 0, 28)
		gName.BackgroundTransparency = 1
		gName.Font = Enum.Font.GothamBlack
		gName.Text = string.format("[%s] %s (%s)", cStats.ClassLetter, cCar.Name, cStats.Drivetrain)
		gName.TextColor3 = Color3.fromRGB(255, 232, 110)
		gName.TextSize = 14
		gName.Parent = garageCard

		local bestQ = if (cSlot.BestQuarterET or 99) < 90 then string.format("%.3fs", cSlot.BestQuarterET) else "--"
		local bestE = if (cSlot.BestEighthET or 99) < 90 then string.format("%.3fs", cSlot.BestEighthET) else "--"
		local gStats = Instance.new("TextLabel")
		gStats.Size = UDim2.new(1, -96, 0, 22)
		gStats.Position = UDim2.new(0, 48, 0, 52)
		gStats.BackgroundTransparency = 1
		gStats.Font = Enum.Font.Code
		gStats.Text = string.format("%d HP | %d LBS | 1/4: %s | 1/8: %s", cStats.TotalHP, cStats.Weight, bestQ, bestE)
		gStats.TextColor3 = Color3.fromRGB(210, 230, 250)
		gStats.TextSize = 11
		gStats.Parent = garageCard

		local prevBtn = Instance.new("TextButton")
		prevBtn.Size = UDim2.new(0, 34, 0, 44)
		prevBtn.Position = UDim2.new(0, 8, 0, 28)
		prevBtn.BackgroundColor3 = Color3.fromRGB(40, 52, 74)
		prevBtn.Font = Enum.Font.GothamBlack
		prevBtn.Text = "<"
		prevBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		prevBtn.TextSize = 18
		prevBtn.Parent = garageCard
		corner(prevBtn, 7)
		prevBtn.MouseButton1Click:Connect(function()
			confirmSellCarId = nil
			carouselIndex = if carouselIndex <= 1 then #ownedList else (carouselIndex - 1)
			renderActivePanel()
		end)

		local nextBtn = Instance.new("TextButton")
		nextBtn.Size = UDim2.new(0, 34, 0, 44)
		nextBtn.Position = UDim2.new(1, -42, 0, 28)
		nextBtn.BackgroundColor3 = Color3.fromRGB(40, 52, 74)
		nextBtn.Font = Enum.Font.GothamBlack
		nextBtn.Text = ">"
		nextBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		nextBtn.TextSize = 18
		nextBtn.Parent = garageCard
		corner(nextBtn, 7)
		nextBtn.MouseButton1Click:Connect(function()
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
		driveBtn.MouseButton1Click:Connect(function()
			if not isDriving then
				confirmSellCarId = nil
				callbacks.OnBuyOrSelectCar(cCar.Id)
			end
		end)

		local sellVal = estimateClientSellValue(cCar.Id)
		local canSell = (#ownedList > 1)
		local isConfirming = (confirmSellCarId == cCar.Id)
		local sellBtn = Instance.new("TextButton")
		sellBtn.Size = UDim2.new(0.46, 0, 0, 34)
		sellBtn.Position = UDim2.new(0.51, 0, 1, -42)
		sellBtn.BackgroundColor3 = if not canSell
			then Color3.fromRGB(52, 56, 68)
			elseif isConfirming then Color3.fromRGB(220, 48, 58)
			else Color3.fromRGB(135, 58, 68)
		sellBtn.Font = Enum.Font.GothamBlack
		sellBtn.Text = if not canSell
			then "CANNOT SELL LAST"
			elseif isConfirming then ("CONFIRM SELL +" .. formatMoney(sellVal))
			else ("SELL +" .. formatMoney(sellVal))
		sellBtn.TextColor3 = if canSell then Color3.fromRGB(255, 240, 240) else Color3.fromRGB(150, 155, 168)
		sellBtn.TextSize = 11
		sellBtn.Parent = garageCard
		corner(sellBtn, 7)
		sellBtn.MouseButton1Click:Connect(function()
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
			fb.MouseButton1Click:Connect(function()
				selectedClassFilter = cls
				renderActivePanel()
			end)
		end

		-- DEALERSHIP CATALOG CARDS (24 Cars!)
		for _, car in ipairs(GameConfig.CARS) do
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

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(0, 112, 0, 46)
			btn.Position = UDim2.new(1, -124, 0.5, -23)
			btn.Font = Enum.Font.GothamBlack
			btn.TextSize = 13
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
			else
				local canAfford = (currentProfile.Cash or 0) >= car.Price
				btn.BackgroundColor3 = if canAfford then Color3.fromRGB(235, 155, 35) else Color3.fromRGB(65, 68, 78)
				btn.Text = formatMoney(car.Price)
				btn.TextColor3 = if canAfford then Color3.fromRGB(18, 20, 26) else Color3.fromRGB(165, 170, 180)
			end

			btn.MouseButton1Click:Connect(function()
				if not selected then
					confirmSellCarId = nil
					callbacks.OnBuyOrSelectCar(car.Id)
				end
			end)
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
			tsMinBtn.MouseButton1Click:Connect(function()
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
			tsPlusBtn.MouseButton1Click:Connect(function()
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
			lbl.Size = UDim2.new(0, 120, 1, 0)
			lbl.Position = UDim2.new(0, 12, 0, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBold
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Text = r.Label
			lbl.TextColor3 = Color3.fromRGB(220, 230, 248)
			lbl.TextSize = 13
			lbl.Parent = rowFrame

			local valLbl = Instance.new("TextLabel")
			valLbl.Size = UDim2.new(0, 74, 1, 0)
			valLbl.Position = UDim2.new(0.5, -18, 0, 0)
			valLbl.BackgroundTransparency = 1
			valLbl.Font = Enum.Font.Code
			valLbl.Text = string.format("%.2f", draft[r.Key])
			valLbl.TextColor3 = Color3.fromRGB(255, 220, 80)
			valLbl.TextSize = 16
			valLbl.Parent = rowFrame

			local minusBtn = Instance.new("TextButton")
			minusBtn.Size = UDim2.new(0, 46, 0, 30)
			minusBtn.Position = UDim2.new(1, -110, 0.5, -15)
			minusBtn.BackgroundColor3 = Color3.fromRGB(58, 68, 95)
			minusBtn.Font = Enum.Font.GothamBlack
			minusBtn.Text = "-0.1"
			minusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			minusBtn.TextSize = 12
			minusBtn.Parent = rowFrame
			corner(minusBtn, 6)
			minusBtn.MouseButton1Click:Connect(function()
				draft[r.Key] = math.max(r.Min, math.floor((draft[r.Key] - 0.1) * 100 + 0.5) / 100)
				valLbl.Text = string.format("%.2f", draft[r.Key])
			end)

			local plusBtn = Instance.new("TextButton")
			plusBtn.Size = UDim2.new(0, 46, 0, 30)
			plusBtn.Position = UDim2.new(1, -56, 0.5, -15)
			plusBtn.BackgroundColor3 = Color3.fromRGB(58, 68, 95)
			plusBtn.Font = Enum.Font.GothamBlack
			plusBtn.Text = "+0.1"
			plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			plusBtn.TextSize = 12
			plusBtn.Parent = rowFrame
			corner(plusBtn, 6)
			plusBtn.MouseButton1Click:Connect(function()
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
		resetBtn.MouseButton1Click:Connect(function()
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
		saveBtn.MouseButton1Click:Connect(function()
			callbacks.OnUpdateTuning(draft)
		end)
	end

	renderActivePanel = function()
		clearBody()
		if activeTab == "RACE" then
			buildRacePanel()
		elseif activeTab == "PARTS" then
			buildPartsPanel()
		elseif activeTab == "PAINT" then
			buildPaintPanel()
		elseif activeTab == "CARS" then
			buildCarsPanel()
		elseif activeTab == "TUNING" then
			buildTuningPanel()
		end
	end

	closePanelBtn.MouseButton1Click:Connect(function()
		panel.Visible = false
		activeTab = nil
	end)

	-----------------------------------------------------------------
	-- BOTTOM NAVIGATION DOCK
	-----------------------------------------------------------------
	local dock = Instance.new("Frame")
	dock.Name = "BottomDock"
	dock.Size = UDim2.new(0, 740, 0, 68)
	dock.Position = UDim2.new(0.5, -370, 1, -84)
	dock.BackgroundColor3 = Color3.fromRGB(16, 19, 28)
	dock.BackgroundTransparency = 0.08
	dock.Parent = gui
	corner(dock, 14)
	stroke(dock, Color3.fromRGB(68, 82, 114), 2)

	local navButtons = {
		{ Id = "RACE", Label = "RACE!", Color = Color3.fromRGB(45, 185, 95) },
		{ Id = "PARTS", Label = "PARTS SHOP", Color = Color3.fromRGB(235, 145, 35) },
		{ Id = "PAINT", Label = "PAINT & BODY", Color = Color3.fromRGB(145, 80, 225) },
		{ Id = "CARS", Label = "DEALERSHIP", Color = Color3.fromRGB(50, 130, 230) },
		{ Id = "TUNING", Label = "GEAR TUNER", Color = Color3.fromRGB(68, 84, 115) },
		{ Id = "DYNO", Label = "DYNO RUN", Color = Color3.fromRGB(215, 60, 75) },
	}

	for idx, nav in ipairs(navButtons) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0, 112, 0, 48)
		b.Position = UDim2.new(0, 14 + (idx - 1) * 120, 0.5, -24)
		b.BackgroundColor3 = nav.Color
		b.Font = Enum.Font.GothamBlack
		b.Text = nav.Label
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.TextSize = 13
		b.Parent = dock
		corner(b, 9)

		b.MouseButton1Click:Connect(function()
			if nav.Id == "DYNO" then
				panel.Visible = false
				activeTab = nil
				callbacks.OnStartDyno()
				return
			end
			if activeTab == nav.Id and panel.Visible then
				panel.Visible = false
				activeTab = nil
			else
				activeTab = nav.Id
				panel.Visible = true
				renderActivePanel()
			end
		end)
	end

	-----------------------------------------------------------------
	-- PUBLIC METHODS
	-----------------------------------------------------------------
	local api = {}

	function api.SetVisible(visible: boolean)
		gui.Enabled = visible
		if not visible then
			dynoCard.Visible = false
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
		local car = GameConfig.GetCarById(profile.SelectedCar)
		local stats = CarPhysics.ComputeStats(profile)

		cashLbl.Text = formatMoney(profile.Cash or 0)
		carBadge.Text = string.format(
			"[%s] %s (%s) | %d HP | %d LBS",
			stats.ClassLetter,
			string.upper(car.Name),
			stats.Drivetrain,
			stats.TotalHP,
			stats.Weight
		)

		local best14 = if (profile.Stats.BestQuarterET or 99) < 90
			then string.format("%.3fs", profile.Stats.BestQuarterET)
			else "--"
		subStatsLbl.Text = string.format(
			"WINS: %d  |  LOSSES: %d  |  BEST 1/4: %s  |  TOP: %.0f MPH",
			profile.Stats.Wins or 0,
			profile.Stats.Losses or 0,
			best14,
			profile.Stats.BestTrapMPH or 0
		)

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
