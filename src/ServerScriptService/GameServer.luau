--!strict
-- GameServer.luau
-- Server-side world dressing, DataStore persistence, economy, shop validation, and race payouts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local ShopService = require(script.Parent:WaitForChild("ShopService"))

local lastRaceTime: { [number]: number } = {}

---------------------------------------------------------------------
-- SCENIC 2.5D DRAG STRIP WORLD BUILDER (supplements static Workspace)
---------------------------------------------------------------------
local function buildScenicBackdrop()
	local existing = workspace:FindFirstChild("DragStripScenery")
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "DragStripScenery"
	folder.Parent = workspace

	local function makePart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = folder
		return p
	end

	local function addSign(parent: BasePart, text: string, textColor: Color3, bgColor: Color3)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(320, 120)
		gui.Parent = parent

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = bgColor
		bg.BorderSizePixel = 0
		bg.Parent = gui

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Text = text
		lbl.TextColor3 = textColor
		lbl.Font = Enum.Font.Code
		lbl.TextScaled = true
		lbl.Parent = bg
	end

	-- Distance markers along the far snowbank (facing +Z toward the 2.5D camera!)
	-- Styled like crisp highway overhead/roadside signs matching the winter Pixel Car Racer aesthetic
	local markers = {
		{ X = 0, Label = "START", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(22, 125, 72), Line = Color3.fromRGB(246, 250, 255) },
		{ X = 60, Label = "60 FT", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(26, 112, 74), Line = Color3.fromRGB(228, 236, 248) },
		{ X = 330, Label = "330 FT", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(26, 112, 74), Line = Color3.fromRGB(228, 236, 248) },
		{ X = 660, Label = "1/8 MILE", Color = Color3.fromRGB(255, 240, 120), Bg = Color3.fromRGB(24, 88, 152), Line = Color3.fromRGB(115, 205, 255) },
		{ X = 1000, Label = "1000 FT", Color = Color3.fromRGB(255, 255, 255), Bg = Color3.fromRGB(26, 112, 74), Line = Color3.fromRGB(228, 236, 248) },
		{ X = 1320, Label = "1/4 MILE", Color = Color3.fromRGB(255, 240, 120), Bg = Color3.fromRGB(185, 38, 52), Line = Color3.fromRGB(255, 95, 110) },
	}

	for _, m in ipairs(markers) do
		makePart(
			"MarkerPostL_" .. m.Label,
			Vector3.new(0.55, 7.5, 0.55),
			CFrame.new(m.X - 3.2, 4.2, -28.2),
			Color3.fromRGB(165, 174, 188),
			Enum.Material.Metal
		)
		makePart(
			"MarkerPostR_" .. m.Label,
			Vector3.new(0.55, 7.5, 0.55),
			CFrame.new(m.X + 3.2, 4.2, -28.2),
			Color3.fromRGB(165, 174, 188),
			Enum.Material.Metal
		)
		-- Crisp white highway sign backing border
		makePart(
			"MarkerFrame_" .. m.Label,
			Vector3.new(10.2, 3.8, 0.35),
			CFrame.new(m.X, 8.2, -27.9),
			Color3.fromRGB(242, 246, 252),
			Enum.Material.SmoothPlastic
		)
		local board = makePart(
			"MarkerBoard_" .. m.Label,
			Vector3.new(9.6, 3.2, 0.45),
			CFrame.new(m.X, 8.2, -27.75) * CFrame.Angles(0, math.rad(180), 0),
			m.Bg,
			Enum.Material.SmoothPlastic
		)
		addSign(board, m.Label, m.Color, m.Bg)

		-- Clean painted stripe across all 4 highway lanes at milestone
		makePart(
			"TrackLine_" .. m.Label,
			Vector3.new(1.15, 0.06, 40.4),
			CFrame.new(m.X, 0.05, 0),
			m.Line,
			Enum.Material.SmoothPlastic
		)
	end

	-- Guardrail steel posts & bright snow-reflector markers every 24 studs for strong 2.5D speed feel
	for x = -72, 1656, 24 do
		makePart("NorthPost_" .. x, Vector3.new(0.45, 2.3, 0.45), CFrame.new(x, 1.25, -26.3), Color3.fromRGB(145, 156, 172), Enum.Material.Metal)
		makePart("SouthPost_" .. x, Vector3.new(0.4, 1.35, 0.4), CFrame.new(x, 0.68, 25.15), Color3.fromRGB(145, 156, 172), Enum.Material.Metal)
		if x % 48 == 0 then
			makePart("NorthReflector_" .. x, Vector3.new(0.55, 0.35, 0.2), CFrame.new(x, 2.05, -25.6), Color3.fromRGB(255, 232, 140), Enum.Material.Neon)
		end
	end

	-- Highway streetlamps & snow-capped pixel pine trees along the upper snowy embankment
	local rng = Random.new(42069)
	for x = -60, 1640, 90 do
		-- Galvanized silver highway light pole
		makePart("Pole_" .. x, Vector3.new(0.65, 21, 0.65), CFrame.new(x, 11, -30.5), Color3.fromRGB(172, 182, 196), Enum.Material.Metal)
		makePart("PoleArm_" .. x, Vector3.new(0.5, 0.5, 6.2), CFrame.new(x, 21.2, -27.6), Color3.fromRGB(172, 182, 196), Enum.Material.Metal)
		makePart("Lamp_" .. x, Vector3.new(2.8, 0.55, 1.2), CFrame.new(x, 20.8, -24.8), Color3.fromRGB(245, 250, 255), Enum.Material.Neon)

		-- Layered pixel snowdrift mound behind guardrail
		local moundW = rng:NextInteger(22, 42)
		local moundH = rng:NextNumber(2.2, 4.4)
		makePart(
			"SnowMound_" .. x,
			Vector3.new(moundW, moundH, 9),
			CFrame.new(x + 25, 1.8 + moundH * 0.5, -34.5),
			Color3.fromRGB(244, 248, 255),
			Enum.Material.SmoothPlastic
		)
	end

	-- Snow-dusted voxel pine trees lining the snowy highway ridge (Z = -36 to -56)
	for x = -80, 1680, 34 do
		if rng:NextNumber() > 0.22 then
			local tx = x + rng:NextInteger(-8, 8)
			local tz = -rng:NextInteger(36, 56)
			local scale = rng:NextNumber(0.85, 1.45)
			local baseY = 2.6

			-- Tree trunk
			makePart("PineTrunk_" .. x, Vector3.new(1.1 * scale, 4.0 * scale, 1.1 * scale), CFrame.new(tx, baseY + 2.0 * scale, tz), Color3.fromRGB(84, 66, 56), Enum.Material.SmoothPlastic)
			-- 3 stacked voxel foliage tiers with bright snow caps
			local tiers = {
				{ W = 6.2, H = 3.2, Y = 4.6 },
				{ W = 4.6, H = 3.0, Y = 7.4 },
				{ W = 2.8, H = 2.6, Y = 9.9 },
			}
			for ti, tier in ipairs(tiers) do
				local tw = tier.W * scale
				local th = tier.H * scale
				local ty = baseY + tier.Y * scale
				makePart(
					("PineLeaf_%d_%d"):format(x, ti),
					Vector3.new(tw, th, tw * 0.85),
					CFrame.new(tx, ty, tz),
					Color3.fromRGB(48, 78, 74),
					Enum.Material.SmoothPlastic
				)
				makePart(
					("PineSnow_%d_%d"):format(x, ti),
					Vector3.new(tw * 0.96, 0.75 * scale, tw * 0.88),
					CFrame.new(tx, ty + th * 0.5 + 0.15 * scale, tz),
					Color3.fromRGB(242, 247, 255),
					Enum.Material.SmoothPlastic
				)
			end
		end
	end

	-- Distant snow-capped winter mountain & alpine skyline silhouettes (cool pale icy blue-gray!)
	for x = -220, 1840, 88 do
		local h = rng:NextInteger(38, 96)
		local w = rng:NextInteger(65, 110)
		local z = -rng:NextInteger(115, 165)
		local shade = rng:NextInteger(168, 192)
		makePart(
			"WinterPeak_" .. x,
			Vector3.new(w, h, 26),
			CFrame.new(x, h * 0.5 - 2, z),
			Color3.fromRGB(shade, shade + 12, shade + 28),
			Enum.Material.SmoothPlastic
		)
		-- Crisp white snow cap ridge along upper third
		local capH = math.floor(h * 0.34)
		makePart(
			"WinterPeakCap_" .. x,
			Vector3.new(w * 0.78, capH, 27),
			CFrame.new(x, h - capH * 0.5 - 1.5, z + 0.5),
			Color3.fromRGB(238, 245, 255),
			Enum.Material.SmoothPlastic
		)
	end

	-- Overhead Highway Finish Gantries at 1/8 Mile (660) and 1/4 Mile (1320)
	local function buildGantry(xPos: number, label: string, bannerColor: Color3)
		makePart("GantryPillarL_" .. xPos, Vector3.new(2.0, 23, 2.0), CFrame.new(xPos, 11.5, -25.5), Color3.fromRGB(168, 178, 192), Enum.Material.Metal)
		makePart("GantryPillarR_" .. xPos, Vector3.new(2.0, 23, 2.0), CFrame.new(xPos, 11.5, 25.5), Color3.fromRGB(168, 178, 192), Enum.Material.Metal)
		makePart("GantryBeam_" .. xPos, Vector3.new(3.0, 3.6, 53), CFrame.new(xPos, 21.8, 0), Color3.fromRGB(185, 194, 208), Enum.Material.Metal)
		makePart("GantryTrim_" .. xPos, Vector3.new(3.3, 0.7, 51), CFrame.new(xPos, 19.7, 0), bannerColor, Enum.Material.SmoothPlastic)
		-- Checkered finish strip across the 4-lane asphalt
		for ci = -9, 9 do
			local checkCol = if (ci % 2 == 0) then Color3.fromRGB(245, 248, 255) else Color3.fromRGB(34, 38, 46)
			makePart(("FinishCheck_%d_%d"):format(xPos, ci), Vector3.new(2.4, 0.06, 2.0), CFrame.new(xPos, 0.055, ci * 2.05), checkCol, Enum.Material.SmoothPlastic)
		end
	end
	buildGantry(660, "1/8 MILE", Color3.fromRGB(38, 130, 215))
	buildGantry(1320, "1/4 MILE", Color3.fromRGB(220, 48, 62))

	-- Bright Modern Tuning Garage Bay near X = -120 (where the player's car sits in Garage Mode!)
	local gx = -120
	local gz = GameConfig.TRACK.LANE_PLAYER_Z
	makePart("GarageFloor", Vector3.new(48, 1, 36), CFrame.new(gx, -0.45, 0), Color3.fromRGB(155, 162, 174), Enum.Material.Concrete)
	makePart("GarageDynoRoller1", Vector3.new(3.2, 0.32, 9.6), CFrame.new(gx - 4.8, 0.06, gz), Color3.fromRGB(205, 52, 52), Enum.Material.DiamondPlate)
	makePart("GarageDynoRoller2", Vector3.new(3.2, 0.32, 9.6), CFrame.new(gx + 4.8, 0.06, gz), Color3.fromRGB(205, 52, 52), Enum.Material.DiamondPlate)
	makePart("GarageBackWall", Vector3.new(48, 22, 2), CFrame.new(gx, 10.5, -13), Color3.fromRGB(220, 226, 236), Enum.Material.SmoothPlastic)
	makePart("GarageLowerWall", Vector3.new(48.2, 6.5, 2.1), CFrame.new(gx, 3.25, -12.95), Color3.fromRGB(72, 78, 92), Enum.Material.SmoothPlastic)
	makePart("GarageStripeRed", Vector3.new(48.3, 1.1, 2.2), CFrame.new(gx, 6.8, -12.9), Color3.fromRGB(225, 52, 62), Enum.Material.SmoothPlastic)
	makePart("GarageStripeBlue", Vector3.new(48.3, 0.65, 2.2), CFrame.new(gx, 7.7, -12.9), Color3.fromRGB(45, 125, 230), Enum.Material.SmoothPlastic)
	makePart("GarageLightBar", Vector3.new(36, 0.65, 0.9), CFrame.new(gx, 17.8, -11.6), Color3.fromRGB(245, 250, 255), Enum.Material.Neon)

	local garageSign = makePart(
		"GarageSignBoard",
		Vector3.new(21, 4.2, 0.6),
		CFrame.new(gx, 13.6, -11.7) * CFrame.Angles(0, math.rad(180), 0),
		Color3.fromRGB(24, 30, 42)
	)
	addSign(garageSign, "PIXEL TUNING GARAGE", Color3.fromRGB(255, 220, 75), Color3.fromRGB(24, 30, 42))

	-- Red & blue tool cabinets in garage background
	makePart("ToolChest1", Vector3.new(6.5, 4.8, 2.8), CFrame.new(gx - 15.5, 2.4, -10.0), Color3.fromRGB(215, 48, 48), Enum.Material.Metal)
	makePart("ToolChest2", Vector3.new(5.5, 3.6, 2.8), CFrame.new(gx + 15.5, 1.8, -10.0), Color3.fromRGB(45, 122, 220), Enum.Material.Metal)

	-- Invisible holding platform high out of view so player characters stay safely parked
	local lobbyPad = makePart("PlayerHoldingPad", Vector3.new(30, 1, 30), CFrame.new(0, 200, 0), Color3.fromRGB(30, 30, 30))
	lobbyPad.Transparency = 1
	lobbyPad.CanCollide = true
end

buildScenicBackdrop()

---------------------------------------------------------------------
-- PLAYER LIFECYCLE
---------------------------------------------------------------------
Players.PlayerAdded:Connect(function(player)
	ProfileService.LoadProfile(player)

	player.CharacterAdded:Connect(function(char)
		task.defer(function()
			local hrp = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
			if hrp then
				hrp.CFrame = CFrame.new(0, 204, 0)
				hrp.Anchored = true
			end
		end)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	ProfileService.ReleaseProfile(player)
	lastRaceTime[player.UserId] = nil
end)

game:BindToClose(function()
	if RunService:IsStudio() then
		return
	end
	ProfileService.SaveAll()
end)

-- Handle players who joined before script connected
for _, player in ipairs(Players:GetPlayers()) do
	ProfileService.GetProfile(player)
end

---------------------------------------------------------------------
-- REMOTE HANDLERS
---------------------------------------------------------------------
local GetPlayerData = Remotes:WaitForChild("GetPlayerData") :: RemoteFunction
GetPlayerData.OnServerInvoke = function(player)
	return ProfileService.GetSnapshot(player)
end

local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade") :: RemoteFunction
BuyUpgrade.OnServerInvoke = function(player, category, upgradeId)
	return ShopService.BuyUpgrade(player, category, upgradeId)
end

local EquipUpgrade = Remotes:WaitForChild("EquipUpgrade") :: RemoteFunction
EquipUpgrade.OnServerInvoke = function(player, category, upgradeId)
	return ShopService.EquipUpgrade(player, category, upgradeId)
end

local BuyCar = Remotes:WaitForChild("BuyCar") :: RemoteFunction
BuyCar.OnServerInvoke = function(player, carId)
	return ShopService.BuyCar(player, carId)
end

local SelectCar = Remotes:WaitForChild("SelectCar") :: RemoteFunction
SelectCar.OnServerInvoke = function(player, carId)
	return ShopService.SelectCar(player, carId)
end

local UpdateCosmetics = Remotes:WaitForChild("UpdateCosmetics") :: RemoteFunction
UpdateCosmetics.OnServerInvoke = function(player, cosmetics)
	return ShopService.UpdateCosmetics(player, cosmetics)
end

local UpdateTuning = Remotes:WaitForChild("UpdateTuning") :: RemoteFunction
UpdateTuning.OnServerInvoke = function(player, tuning)
	return ShopService.UpdateTuning(player, tuning)
end

local SubmitRaceResult = Remotes:WaitForChild("SubmitRaceResult") :: RemoteFunction
SubmitRaceResult.OnServerInvoke = function(player, payload: any)
	local now = os.clock()
	if lastRaceTime[player.UserId] and (now - lastRaceTime[player.UserId]) < 3.0 then
		return { Success = false, Message = "Race cooldown." }
	end
	lastRaceTime[player.UserId] = now

	if type(payload) ~= "table" then
		return { Success = false }
	end

	local profile, slot = ProfileService.GetActiveSlot(player)
	local opp = GameConfig.GetOpponentById(tostring(payload.OpponentId or "rookie"))
	local distName = if payload.DistanceName == "1/8 Mile" then "1/8 Mile" else "1/4 Mile"
	local distFt = GameConfig.TRACK.DISTANCES[distName]

	local playerET = tonumber(payload.PlayerET) or 99
	local oppET = tonumber(payload.OpponentET) or opp.TargetQuarterET
	local trapMPH = math.clamp(tonumber(payload.TrapMPH) or 0, 0, 420)
	local perfectShifts = math.clamp(math.floor(tonumber(payload.PerfectShifts) or 0), 0, 12)
	local falseStart = payload.FalseStart == true

	-- Sanity check against active car's physical capability
	local stats = CarPhysics.ComputeStats(profile)
	local minValidET = CarPhysics.EstimateMinValidET(stats, distFt)
	if playerET < minValidET * 0.75 then
		playerET = minValidET
	end

	local won = (not falseStart) and (playerET <= oppET)
	local distScale = if distName == "1/8 Mile" then 0.72 else 1.0
	local baseReward = math.floor(opp.Reward * distScale)
	local shiftBonus = perfectShifts * 120
	local totalReward = 0

	if won then
		totalReward = baseReward + shiftBonus
		profile.Stats.Wins = (profile.Stats.Wins or 0) + 1
	else
		-- Participation / tuning cash even on loss so player can always upgrade
		totalReward = math.floor(baseReward * 0.25) + math.floor(shiftBonus * 0.5)
		profile.Stats.Losses = (profile.Stats.Losses or 0) + 1
	end

	profile.Cash += totalReward

	local newRecord = false
	if not falseStart then
		local roundedET = math.floor(playerET * 1000 + 0.5) / 1000
		local roundedMPH = math.floor(trapMPH * 10 + 0.5) / 10

		if distName == "1/4 Mile" then
			if roundedET < (profile.Stats.BestQuarterET or 99.999) then
				profile.Stats.BestQuarterET = roundedET
				newRecord = true
			end
			if roundedET < (slot.BestQuarterET or 99.999) then
				slot.BestQuarterET = roundedET
			end
		elseif distName == "1/8 Mile" then
			if roundedET < (profile.Stats.BestEighthET or 99.999) then
				profile.Stats.BestEighthET = roundedET
				newRecord = true
			end
			if roundedET < (slot.BestEighthET or 99.999) then
				slot.BestEighthET = roundedET
			end
		end

		if roundedMPH > (profile.Stats.BestTrapMPH or 0) then
			profile.Stats.BestTrapMPH = roundedMPH
		end
		if roundedMPH > (slot.BestTrapMPH or 0) then
			slot.BestTrapMPH = roundedMPH
		end
	end

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Won = won,
		Reward = totalReward,
		ShiftBonus = shiftBonus,
		NewRecord = newRecord,
		Profile = ProfileService.DeepCopy(profile),
	}
end

return true
