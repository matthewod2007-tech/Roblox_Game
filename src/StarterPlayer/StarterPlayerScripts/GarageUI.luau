--!strict
-- GarageUI.luau
-- Pixel Car Racer inspired Garage HUD: Race Selector, Parts Shop, Paint & Stance, Dealership, Gear Tuner, and Live Dyno.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))

local GarageUI = {}

export type GarageCallbacks = {
	OnStartRace: (opponentId: string, distanceName: string, isAuto: boolean) -> (),
	OnBuyOrEquipUpgrade: (category: string, upgradeId: string) -> (),
	OnBuyOrSelectCar: (carId: string) -> (),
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
	local selectedDistance = "1/4 Mile"
	local isAutoTrans = false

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

		-- Distance + Transmission toggles
		local optRow = Instance.new("Frame")
		optRow.Size = UDim2.new(1, -4, 0, 44)
		optRow.BackgroundTransparency = 1
		optRow.Parent = panelBody

		local distBtn = Instance.new("TextButton")
		distBtn.Size = UDim2.new(0.48, 0, 1, 0)
		distBtn.BackgroundColor3 = Color3.fromRGB(36, 52, 82)
		distBtn.Font = Enum.Font.GothamBold
		distBtn.Text = "TRACK: " .. selectedDistance
		distBtn.TextColor3 = Color3.fromRGB(145, 215, 255)
		distBtn.TextSize = 13
		distBtn.Parent = optRow
		corner(distBtn, 8)
		distBtn.MouseButton1Click:Connect(function()
			selectedDistance = if selectedDistance == "1/4 Mile" then "1/8 Mile" else "1/4 Mile"
			renderActivePanel()
		end)

		local transBtn = Instance.new("TextButton")
		transBtn.Size = UDim2.new(0.48, 0, 1, 0)
		transBtn.Position = UDim2.new(0.52, 0, 0, 0)
		transBtn.BackgroundColor3 = Color3.fromRGB(42, 48, 68)
		transBtn.Font = Enum.Font.GothamBold
		transBtn.Text = if isAutoTrans then "TRANS: EASY AUTO" else "TRANS: MANUAL (PCR)"
		transBtn.TextColor3 = Color3.fromRGB(255, 220, 105)
		transBtn.TextSize = 13
		transBtn.Parent = optRow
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

			local distScale = if selectedDistance == "1/8 Mile" then 0.72 else 1.0
			local etText = if selectedDistance == "1/8 Mile"
				then string.format("TARGET: ~%.2fs", opp.TargetQuarterET * 0.65)
				else string.format("TARGET: ~%.2fs", opp.TargetQuarterET)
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
				callbacks.OnStartRace(opp.Id, selectedDistance, isAutoTrans)
			end)
		end
	end

	local function buildPartsPanel()
		local activeCar = GameConfig.GetCarById(currentProfile.SelectedCar)
		local slot = GameConfig.GetCarSlot(currentProfile)
		panelTitle.Text = "PARTS: " .. string.upper(activeCar.Name)

		-- Category selector row (2 rows of 3)
		local catGrid = Instance.new("Frame")
		catGrid.Size = UDim2.new(1, -4, 0, 74)
		catGrid.BackgroundTransparency = 1
		catGrid.Parent = panelBody

		for idx, cat in ipairs(GameConfig.UPGRADE_CATEGORIES) do
			local col = (idx - 1) % 3
			local row = math.floor((idx - 1) / 3)
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0.32, 0, 0, 32)
			b.Position = UDim2.new(col * 0.34, 0, 0, row * 38)
			local active = (cat == selectedPartCategory)
			b.BackgroundColor3 = if active then Color3.fromRGB(245, 175, 45) else Color3.fromRGB(32, 38, 54)
			b.Font = Enum.Font.GothamBold
			b.Text = string.upper(cat)
			b.TextColor3 = if active then Color3.fromRGB(18, 20, 28) else Color3.fromRGB(210, 220, 240)
			b.TextSize = 12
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
			nameLbl.TextSize = 16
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
			if item.Weight and item.Weight ~= 0 then
				table.insert(specs, string.format("%+d LBS", item.Weight))
			end
			if item.ShotHP and item.ShotHP > 0 then
				table.insert(specs, "+" .. item.ShotHP .. " NOS HP")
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

		addSectionHeader("SUSPENSION RIDE HEIGHT (STANCE)")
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
			callbacks.OnUpdateCosmetics({ RideHeight = math.max(-0.45, rh - 0.1) })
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
			callbacks.OnUpdateCosmetics({ RideHeight = math.min(0.35, rh + 0.1) })
		end)
	end

	local function buildCarsPanel()
		panelTitle.Text = "CAR DEALERSHIP & GARAGE"
		for _, car in ipairs(GameConfig.CARS) do
			local owned = (currentProfile.GarageSlots and currentProfile.GarageSlots[car.Id] ~= nil)
				or (currentProfile.OwnedCars and currentProfile.OwnedCars[car.Id] == true)
			local selected = currentProfile.SelectedCar == car.Id

			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -4, 0, 106)
			card.BackgroundColor3 = if selected then Color3.fromRGB(26, 48, 42) else Color3.fromRGB(24, 29, 44)
			card.Parent = panelBody
			corner(card, 10)
			stroke(card, if selected then Color3.fromRGB(70, 225, 130) else Color3.fromRGB(58, 70, 98), 1.5)

			local displayClass = car.Class
			local statText = string.format("%d HP | %d LBS | %d RPM", car.BaseHP, car.BaseWeight, car.Redline)
			if owned then
				local builtStats = CarPhysics.ComputeStats(currentProfile, car.Id)
				local carSlot = GameConfig.GetCarSlot(currentProfile, car.Id)
				displayClass = builtStats.ClassLetter
				local bestStr = if (carSlot.BestQuarterET or 99) < 90
					then string.format(" | %.2fs", carSlot.BestQuarterET)
					else ""
				statText = string.format("%d HP | %d LBS%s", builtStats.TotalHP, builtStats.Weight, bestStr)
			end

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0.65, 0, 0, 24)
			nameLbl.Position = UDim2.new(0, 12, 0, 8)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBlack
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.Text = string.format("[%s] %s", displayClass, car.Name)
			nameLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
			nameLbl.TextSize = 16
			nameLbl.Parent = card

			local statLbl = Instance.new("TextLabel")
			statLbl.Size = UDim2.new(0.65, 0, 0, 20)
			statLbl.Position = UDim2.new(0, 12, 0, 34)
			statLbl.BackgroundTransparency = 1
			statLbl.Font = Enum.Font.Code
			statLbl.TextXAlignment = Enum.TextXAlignment.Left
			statLbl.Text = statText
			statLbl.TextColor3 = Color3.fromRGB(145, 210, 255)
			statLbl.TextSize = 12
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
		local draft: { [string]: number } = {}
		for g = 1, 6 do
			local gKey = "G" .. tostring(g)
			draft[gKey] = slot.Tuning[gKey] or GameConfig.DEFAULT_GEAR_RATIOS[gKey]
		end
		draft.FinalDrive = slot.Tuning.FinalDrive or GameConfig.DEFAULT_GEAR_RATIOS.FinalDrive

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
			"[%s] %s  |  %d HP  |  %d LBS",
			stats.ClassLetter,
			string.upper(car.Name),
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
