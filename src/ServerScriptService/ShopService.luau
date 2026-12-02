--!strict
-- ShopService.luau
-- Server-authoritative economy and per-car GarageSlot mutations (parts, dealership, cosmetics, tuning).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local ShopService = {}

-- Resolves the GarageSlot for an explicit owned carId (Car Shop "◀ CAR ▶" switcher),
-- falling back to the player's active car when carId is nil.
local function resolveSlot(player: Player, carId: any): (any, any?, string?)
	if carId == nil then
		local profile, slot, activeId = ProfileService.GetActiveSlot(player)
		return profile, slot, activeId
	end
	local profile = ProfileService.GetProfile(player)
	if type(carId) ~= "string" then
		return profile, nil, nil
	end
	local slot = profile.GarageSlots and profile.GarageSlots[carId]
	if type(slot) ~= "table" then
		return profile, nil, nil
	end
	return profile, slot, carId
end

-- CAR SHOP: buying a part only adds it to that car's parts inventory.
-- Installing happens later in the Garage via EquipUpgrade.
function ShopService.BuyUpgrade(player: Player, category: any, upgradeId: any, carId: any)
	if type(category) ~= "string" or type(upgradeId) ~= "string" then
		return { Success = false, Message = "Invalid part request." }
	end

	local item = GameConfig.FindUpgrade(category, upgradeId)
	if not item then
		return { Success = false, Message = "Invalid part." }
	end

	local profile, slot, resolvedId = resolveSlot(player, carId)
	if not slot or not resolvedId then
		return { Success = false, Message = "Car not owned." }
	end
	local carDef = GameConfig.GetCarById(resolvedId)

	if slot.OwnedUpgrades[upgradeId] then
		return {
			Success = false,
			Message = string.format("Already owned for %s — install it in the Garage!", carDef.Name),
		}
	end

	local isAdmin = GameConfig.ADMIN.IsAdmin(player)
	local price = if isAdmin then 0 else item.Price
	if profile.Cash < price then
		return { Success = false, Message = "Not enough cash!" }
	end

	profile.Cash -= price
	slot.OwnedUpgrades[upgradeId] = true
	-- Not equipped here: installed later from the Garage (EquipUpgrade).

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Message = if isAdmin
			then string.format("[ADMIN FREE] Claimed %s for %s — install in Garage!", item.Name, carDef.Name)
			else string.format("Bought %s for %s — install it in the Garage!", item.Name, carDef.Name),
		Profile = ProfileService.DeepCopy(profile),
	}
end

-- GARAGE: install / equip an owned part.
function ShopService.EquipUpgrade(player: Player, category: any, upgradeId: any, carId: any)
	if type(category) ~= "string" or type(upgradeId) ~= "string" then
		return { Success = false, Message = "Invalid part request." }
	end

	local item = GameConfig.FindUpgrade(category, upgradeId)
	if not item then
		return { Success = false, Message = "Invalid part." }
	end

	local profile, slot = resolveSlot(player, carId)
	if not slot then
		return { Success = false, Message = "Car not owned." }
	end
	if not slot.OwnedUpgrades[upgradeId] then
		return { Success = false, Message = "Part not owned — buy it at the Car Shop." }
	end

	slot.Equipped[category] = upgradeId
	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)

	return {
		Success = true,
		Message = "Installed " .. item.Name .. "!",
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

	local isAdmin = GameConfig.ADMIN.IsAdmin(player)
	if car.AdminExclusive and not isAdmin then
		return { Success = false, Message = "This car is Admin-Only Exclusive!" }
	end
	if not isAdmin then
		if car.BossExclusive then
			return { Success = false, Message = "Win this car in Story Mode Pink-Slip!" }
		end
		if car.SpecialSource then
			return { Success = false, Message = "Unlock via " .. tostring(car.SpecialLabel or car.SpecialSource) .. "!" }
		end
	end

	local price = if isAdmin then 0 else car.Price
	if profile.Cash < price then
		return { Success = false, Message = "Not enough cash!" }
	end

	profile.Cash -= price
	ProfileService.GrantCar(player, carId, true)

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Message = if isAdmin then ("[ADMIN FREE] Unlocked " .. car.Name .. "!") else ("Bought " .. car.Name .. "!"),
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
	if car.AdminExclusive or car.BossExclusive or car.SpecialSource then
		return { Success = false, Message = "Cannot sell exclusive Admin / Trophy / Special car!" }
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

	local ownsFlex = profile.Monetization
		and profile.Monetization.OwnedPasses
		and profile.Monetization.OwnedPasses.CustomFlex == true

	if type(cosmetics.SmokeColor) == "string" and GameConfig.FindSmokeColorByCode(cosmetics.SmokeColor) then
		if cosmetics.SmokeColor == "default" or ownsFlex then
			slot.Cosmetics.SmokeColor = cosmetics.SmokeColor
		end
	end

	if type(cosmetics.FlameColor) == "string" and GameConfig.FindFlameColorByCode(cosmetics.FlameColor) then
		if cosmetics.FlameColor == "default" or ownsFlex then
			slot.Cosmetics.FlameColor = cosmetics.FlameColor
		end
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
