--!strict
-- Data/UpgradesData.luau
-- Performance upgrade catalog and stock defaults for Pixel Drag Racer.

local UpgradesData = {}

UpgradesData.CATEGORIES = { "Engine", "Turbo", "Tires", "ECU", "Weight", "NOS" }

UpgradesData.PARTS = {
	Engine = {
		{ Id = "eng_0", Name = "Stock Block", Price = 0, HP = 0, Redline = 0, Weight = 0 },
		{ Id = "eng_1", Name = "Forged Pistons", Price = 2200, HP = 95, Redline = 300, Weight = -20 },
		{ Id = "eng_2", Name = "2JZ Swap", Price = 7500, HP = 260, Redline = 600, Weight = 40 },
		{ Id = "eng_3", Name = "LS7 V8 Swap", Price = 18500, HP = 520, Redline = 400, Weight = 80 },
		{ Id = "eng_4", Name = "F1X Billet V10", Price = 45000, HP = 980, Redline = 1100, Weight = -50 },
	},
	Turbo = {
		{ Id = "trb_0", Name = "Naturally Aspirated", Price = 0, HP = 0, MaxPSI = 0, Visual = "None" },
		{ Id = "trb_1", Name = "Street T3 Turbo", Price = 2600, HP = 115, MaxPSI = 14, Visual = "Intercooler" },
		{ Id = "trb_2", Name = "Twin Ball-Bearing", Price = 9200, HP = 320, MaxPSI = 26, Visual = "Intercooler" },
		{ Id = "trb_3", Name = "Roots Supercharger", Price = 21000, HP = 610, MaxPSI = 32, Visual = "Blower" },
		{ Id = "trb_4", Name = "24K Gold Big Turbo", Price = 52000, HP = 1120, MaxPSI = 45, Visual = "Blower" },
	},
	Tires = {
		{ Id = "tir_0", Name = "Street Radials", Price = 0, Grip = 0.0, Visual = "Street" },
		{ Id = "tir_1", Name = "Semi-Slicks", Price = 1800, Grip = 0.16, Visual = "Sport" },
		{ Id = "tir_2", Name = "Nitto Drag Radials", Price = 5800, Grip = 0.34, Visual = "Slick" },
		{ Id = "tir_3", Name = "Pro Hoosier Slicks", Price = 16000, Grip = 0.58, Visual = "ProSlick" },
	},
	ECU = {
		{ Id = "ecu_0", Name = "Factory ECU", Price = 0, HP = 0, Redline = 0, ShiftBonus = 0.0 },
		{ Id = "ecu_1", Name = "Stage 1 Flash", Price = 1500, HP = 45, Redline = 350, ShiftBonus = 0.04 },
		{ Id = "ecu_2", Name = "Standalone 2-Step", Price = 6200, HP = 140, Redline = 700, ShiftBonus = 0.08 },
		{ Id = "ecu_3", Name = "Pro Motec Race ECU", Price = 19000, HP = 310, Redline = 1000, ShiftBonus = 0.13 },
	},
	Weight = {
		{ Id = "wgt_0", Name = "Full Interior", Price = 0, Weight = 0 },
		{ Id = "wgt_1", Name = "Stripped Rear Seats", Price = 1400, Weight = -180 },
		{ Id = "wgt_2", Name = "Carbon Hood & Rollcage", Price = 5200, Weight = -420 },
		{ Id = "wgt_3", Name = "Full Carbon Tub", Price = 15500, Weight = -720 },
	},
	NOS = {
		{ Id = "nos_0", Name = "No Nitrous", Price = 0, ShotHP = 0, Duration = 0 },
		{ Id = "nos_1", Name = "75-Shot Dry NOS", Price = 2400, ShotHP = 120, Duration = 2.6 },
		{ Id = "nos_2", Name = "150-Shot Wet NOS", Price = 7800, ShotHP = 290, Duration = 3.4 },
		{ Id = "nos_3", Name = "Demon 300-Shot", Price = 22000, ShotHP = 620, Duration = 4.2 },
	},
}

function UpgradesData.FindPart(category: string, upgradeId: string): any?
	local list = UpgradesData.PARTS[category]
	if not list then
		return nil
	end
	for _, item in ipairs(list) do
		if item.Id == upgradeId then
			return item
		end
	end
	return nil
end

function UpgradesData.GetPart(category: string, upgradeId: string): any?
	local list = UpgradesData.PARTS[category]
	if not list then
		return nil
	end
	return UpgradesData.FindPart(category, upgradeId) or list[1]
end

function UpgradesData.CreateDefaultEquipped(): { [string]: string }
	local equipped: { [string]: string } = {}
	for _, cat in ipairs(UpgradesData.CATEGORIES) do
		local list = UpgradesData.PARTS[cat]
		if list and list[1] then
			equipped[cat] = list[1].Id
		end
	end
	return equipped
end

function UpgradesData.CreateDefaultOwned(): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for _, cat in ipairs(UpgradesData.CATEGORIES) do
		local list = UpgradesData.PARTS[cat]
		if list and list[1] then
			owned[list[1].Id] = true
		end
	end
	return owned
end

return UpgradesData
