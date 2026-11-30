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
-- SERVER PLAYER HOLDING PAD (Client TrackBuilder renders all biome scenery!)
---------------------------------------------------------------------
local function ensureHoldingPad()
	if workspace:FindFirstChild("PlayerHoldingPad") then
		return
	end
	local lobbyPad = Instance.new("Part")
	lobbyPad.Name = "PlayerHoldingPad"
	lobbyPad.Size = Vector3.new(30, 1, 30)
	lobbyPad.CFrame = CFrame.new(0, 200, 0)
	lobbyPad.Color = Color3.fromRGB(30, 30, 30)
	lobbyPad.Anchored = true
	lobbyPad.CanCollide = true
	lobbyPad.Transparency = 1
	lobbyPad.Parent = workspace
end

ensureHoldingPad()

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

local SellCar = Remotes:WaitForChild("SellCar") :: RemoteFunction
SellCar.OnServerInvoke = function(player, carId)
	return ShopService.SellCar(player, carId)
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
	local track = GameConfig.GetTrackById(tostring(payload.TrackId or "alpine_highway"))
	local rawDist = tostring(payload.DistanceName or "1/4 Mile")
	local distName = if GameConfig.TRACK.DISTANCES[rawDist] then rawDist else GameConfig.GetTrackDefaultDistance(track.Id)
	local distFt = GameConfig.TRACK.DISTANCES[distName] or 1320

	local playerET = tonumber(payload.PlayerET) or 99
	local oppET = tonumber(payload.OpponentET) or CarPhysics.ComputeOpponentTargetET(opp.TargetQuarterET, distName, track)
	local trapMPH = math.clamp(tonumber(payload.TrapMPH) or 0, 0, 480)
	local perfectShifts = math.clamp(math.floor(tonumber(payload.PerfectShifts) or 0), 0, 14)
	local falseStart = payload.FalseStart == true

	-- Sanity check against active car's physical capability on this track & distance
	local stats = CarPhysics.ComputeStats(profile)
	local minValidET = CarPhysics.EstimateMinValidET(stats, distFt, track)
	if playerET < minValidET * 0.75 then
		playerET = minValidET
	end

	local won = (not falseStart) and (playerET <= oppET)
	local distScale = GameConfig.TRACK.DISTANCE_REWARD_SCALE[distName] or 1.0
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
		elseif distName == "1/2 Mile" then
			if roundedET < (profile.Stats.BestHalfET or 99.999) then
				profile.Stats.BestHalfET = roundedET
				newRecord = true
			end
			if roundedET < (slot.BestHalfET or 99.999) then
				slot.BestHalfET = roundedET
			end
		elseif distName == "1 Mile" then
			if roundedET < (profile.Stats.BestMileET or 99.999) then
				profile.Stats.BestMileET = roundedET
				newRecord = true
			end
			if roundedET < (slot.BestMileET or 99.999) then
				slot.BestMileET = roundedET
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
