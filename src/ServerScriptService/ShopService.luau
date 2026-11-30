--!strict
-- ShopService.luau
-- Server-authoritative economy and per-car GarageSlot mutations (parts, dealership, cosmetics, tuning).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local ShopService = {}

function ShopService.BuyUpgrade(player: Player, category: any, upgradeId: any)
	if type(category) ~= "string" or type(upgradeId) ~= "string" then
		return { Success = false, Message = "Invalid part request." }
	end

	local item = GameConfig.FindUpgrade(category, upgradeId)
	if not item then
		return { Success = false, Message = "Invalid part." }
	end

	local profile, slot, carId = ProfileService.GetActiveSlot(player)
	local carDef = GameConfig.GetCarById(carId)

	if slot.OwnedUpgrades[upgradeId] then
		slot.Equipped[category] = upgradeId
		ProfileService.MarkDirty(player)
		ProfileService.UpdateLeaderstats(player, profile)
		return {
			Success = true,
			Message = string.format("Equipped %s on %s", item.Name, carDef.Name),
			Profile = ProfileService.DeepCopy(profile),
		}
	end

	if profile.Cash < item.Price then
		return { Success = false, Message = "Not enough cash!" }
	end

	profile.Cash -= item.Price
	slot.OwnedUpgrades[upgradeId] = true
	slot.Equipped[category] = upgradeId

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Message = string.format("Installed %s on %s!", item.Name, carDef.Name),
		Profile = ProfileService.DeepCopy(profile),
	}
end

function ShopService.EquipUpgrade(player: Player, category: any, upgradeId: any)
	if type(category) ~= "string" or type(upgradeId) ~= "string" then
		return { Success = false, Message = "Invalid part request." }
	end

	local item = GameConfig.FindUpgrade(category, upgradeId)
	if not item then
		return { Success = false, Message = "Invalid part." }
	end

	local profile, slot = ProfileService.GetActiveSlot(player)
	if not slot.OwnedUpgrades[upgradeId] then
		return { Success = false, Message = "Part not owned for this car." }
	end

	slot.Equipped[category] = upgradeId
	ProfileService.MarkDirty(player)

	return {
		Success = true,
		Message = "Equipped " .. item.Name,
		Profile = ProfileService.DeepCopy(profile),
	}
end

function ShopService.BuyCar(player: Player, carId: any)
	if type(carId) ~= "string" then
		return { Success = false, Message = "Invalid car." }
	end

	local car = GameConfig.FindCarById(carId)
	if not car then
		return { Success = false, Message = "Invalid car." }
	end

	local profile = ProfileService.GetProfile(player)
	if profile.GarageSlots[carId] then
		profile.SelectedCar = carId
		ProfileService.MarkDirty(player)
		return {
			Success = true,
			Message = "Switched to " .. car.Name,
			Profile = ProfileService.DeepCopy(profile),
		}
	end

	if car.BossExclusive then
		return { Success = false, Message = "Win this car in Story Mode Pink-Slip!" }
	end

	if profile.Cash < car.Price then
		return { Success = false, Message = "Not enough cash!" }
	end

	profile.Cash -= car.Price
	profile.OwnedCars[carId] = true
	profile.GarageSlots[carId] = GameConfig.CreateDefaultCarSlot(carId, "none")
	profile.SelectedCar = carId

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Message = "Bought " .. car.Name .. "!",
		Profile = ProfileService.DeepCopy(profile),
	}
end

function ShopService.SelectCar(player: Player, carId: any)
	if type(carId) ~= "string" then
		return { Success = false, Message = "Invalid car." }
	end

	local profile = ProfileService.GetProfile(player)
	if not profile.GarageSlots[carId] then
		return { Success = false, Message = "Car not owned." }
	end

	local car = GameConfig.GetCarById(carId)
	profile.SelectedCar = carId
	ProfileService.MarkDirty(player)

	return {
		Success = true,
		Message = "Switched to " .. car.Name,
		Profile = ProfileService.DeepCopy(profile),
	}
end

function ShopService.EstimateCarSellValue(profile: any, carId: string): number
	local car = GameConfig.FindCarById(carId)
	if not car then
		return 0
	end
	local value = math.floor((car.Price or 0) * 0.60)
	local slot = profile.GarageSlots and profile.GarageSlots[carId]
	if type(slot) == "table" and type(slot.OwnedUpgrades) == "table" then
		for upgId, owned in pairs(slot.OwnedUpgrades) do
			if owned == true then
				local part = GameConfig.FindUpgradeAnyCategory(upgId)
				if part and (part.Price or 0) > 0 then
					value += math.floor(part.Price * 0.50)
				end
			end
		end
	end
	return value
end

function ShopService.SellCar(player: Player, carId: any)
	if type(carId) ~= "string" then
		return { Success = false, Message = "Invalid car." }
	end

	local profile = ProfileService.GetProfile(player)
	if not profile.GarageSlots[carId] then
		return { Success = false, Message = "Car not owned." }
	end

	local ownedCount = 0
	for _ in pairs(profile.GarageSlots) do
		ownedCount += 1
	end
	if ownedCount <= 1 then
		return { Success = false, Message = "Cannot sell your only car!" }
	end

	local car = GameConfig.GetCarById(carId)
	if car.BossExclusive then
		return { Success = false, Message = "Cannot sell one-of-one Boss Trophy car!" }
	end
	local refund = ShopService.EstimateCarSellValue(profile, carId)

	profile.GarageSlots[carId] = nil
	profile.OwnedCars[carId] = nil
	profile.Cash += refund

	if profile.SelectedCar == carId then
		local nextCarId = next(profile.GarageSlots)
		profile.SelectedCar = nextCarId or "civic_92"
	end

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Refund = refund,
		Message = string.format("Sold %s for $%d!", car.Name, refund),
		Profile = ProfileService.DeepCopy(profile),
	}
end

function ShopService.UpdateCosmetics(player: Player, cosmetics: any)
	if type(cosmetics) ~= "table" then
		return { Success = false }
	end

	local profile, slot = ProfileService.GetActiveSlot(player)

	if type(cosmetics.Paint) == "table" and #cosmetics.Paint >= 3 then
		local r = tonumber(cosmetics.Paint[1])
		local g = tonumber(cosmetics.Paint[2])
		local b = tonumber(cosmetics.Paint[3])
		if r and g and b then
			slot.Cosmetics.Paint = {
				math.clamp(math.floor(r), 0, 255),
				math.clamp(math.floor(g), 0, 255),
				math.clamp(math.floor(b), 0, 255),
			}
		end
	end

	if type(cosmetics.RimColor) == "table" and #cosmetics.RimColor >= 3 then
		local r = tonumber(cosmetics.RimColor[1])
		local g = tonumber(cosmetics.RimColor[2])
		local b = tonumber(cosmetics.RimColor[3])
		if r and g and b then
			slot.Cosmetics.RimColor = {
				math.clamp(math.floor(r), 0, 255),
				math.clamp(math.floor(g), 0, 255),
				math.clamp(math.floor(b), 0, 255),
			}
		end
	end

	if type(cosmetics.Spoiler) == "string" and GameConfig.FindSpoilerById(cosmetics.Spoiler) then
		slot.Cosmetics.Spoiler = cosmetics.Spoiler
	end

	if type(cosmetics.Livery) == "string" and GameConfig.FindLiveryByCode(cosmetics.Livery) then
		slot.Cosmetics.Livery = cosmetics.Livery
	end

	if type(cosmetics.UnderglowEnabled) == "boolean" then
		slot.Cosmetics.UnderglowEnabled = cosmetics.UnderglowEnabled
	end

	if type(cosmetics.UnderglowColor) == "table" and #cosmetics.UnderglowColor >= 3 then
		local r = tonumber(cosmetics.UnderglowColor[1])
		local g = tonumber(cosmetics.UnderglowColor[2])
		local b = tonumber(cosmetics.UnderglowColor[3])
		if r and g and b then
			slot.Cosmetics.UnderglowColor = {
				math.clamp(math.floor(r), 0, 255),
				math.clamp(math.floor(g), 0, 255),
				math.clamp(math.floor(b), 0, 255),
			}
		end
	end

	if type(cosmetics.TireLettering) == "string" and GameConfig.FindTireLetteringByCode(cosmetics.TireLettering) then
		slot.Cosmetics.TireLettering = cosmetics.TireLettering
	end

	if type(cosmetics.RideHeight) == "number" then
		local susPart = GameConfig.GetUpgrade("Suspension", slot.Equipped.Suspension or "sus_0")
		local minRH = if susPart and susPart.StanceMin then susPart.StanceMin else -0.45
		local maxRH = if susPart and susPart.StanceMax then susPart.StanceMax else 0.35
		slot.Cosmetics.RideHeight = math.clamp(cosmetics.RideHeight, minRH, maxRH)
	end

	ProfileService.MarkDirty(player)
	return {
		Success = true,
		Profile = ProfileService.DeepCopy(profile),
	}
end

function ShopService.UpdateTuning(player: Player, tuning: any)
	if type(tuning) ~= "table" then
		return { Success = false }
	end

	local profile, slot = ProfileService.GetActiveSlot(player)

	for g = 1, 6 do
		local gKey = "G" .. tostring(g)
		local val = tuning[gKey]
		if type(val) == "number" then
			slot.Tuning[gKey] = math.clamp(math.floor(val * 100 + 0.5) / 100, 0.45, 5.0)
		end
	end

	if type(tuning.FinalDrive) == "number" then
		slot.Tuning.FinalDrive = math.clamp(math.floor(tuning.FinalDrive * 100 + 0.5) / 100, 2.0, 5.5)
	end

	if type(tuning.TwoStepRPM) == "number" then
		local ecu = GameConfig.GetUpgrade("ECU", slot.Equipped.ECU or "ecu_0")
		if ecu and ecu.HasTwoStep then
			local raw = math.floor(tuning.TwoStepRPM / 50 + 0.5) * 50
			slot.Tuning.TwoStepRPM = if raw >= 2500 then math.clamp(raw, 2500, 10500) else 0
		else
			slot.Tuning.TwoStepRPM = 0
		end
	end

	ProfileService.MarkDirty(player)
	return {
		Success = true,
		Profile = ProfileService.DeepCopy(profile),
	}
end

return ShopService
