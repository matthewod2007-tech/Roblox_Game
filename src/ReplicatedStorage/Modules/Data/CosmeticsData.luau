--!strict
-- Data/CosmeticsData.luau
-- Paint swatches, wheel finishes, and aero spoilers for Pixel Drag Racer.

local CosmeticsData = {}

CosmeticsData.PAINTS = {
	{ Name = "Crimson Red", RGB = { 225, 50, 50 } },
	{ Name = "Bayside Blue", RGB = { 35, 110, 235 } },
	{ Name = "Hemi Orange", RGB = { 245, 120, 25 } },
	{ Name = "Championship White", RGB = { 240, 242, 246 } },
	{ Name = "Midnight Black", RGB = { 32, 34, 40 } },
	{ Name = "Acid Lime", RGB = { 120, 230, 55 } },
	{ Name = "Sunset Yellow", RGB = { 248, 205, 35 } },
	{ Name = "Midnight Purple", RGB = { 118, 48, 195 } },
	{ Name = "Sakura Pink", RGB = { 245, 105, 175 } },
	{ Name = "Gunmetal Silver", RGB = { 130, 140, 152 } },
}

CosmeticsData.RIM_COLORS = {
	{ Name = "Alloy Silver", RGB = { 205, 210, 218 } },
	{ Name = "Matte Black", RGB = { 28, 30, 34 } },
	{ Name = "TE37 Bronze", RGB = { 168, 124, 66 } },
	{ Name = "24K Gold", RGB = { 235, 188, 52 } },
	{ Name = "Race White", RGB = { 245, 245, 248 } },
	{ Name = "Crimson Lip", RGB = { 215, 45, 55 } },
}

CosmeticsData.SPOILERS = {
	{ Id = "none", Name = "No Wing" },
	{ Id = "ducktail", Name = "Ducktail Lip" },
	{ Id = "gt_wing", Name = "GT Carbon Wing" },
	{ Id = "drag_chute", Name = "Pro Drag Wing" },
}

function CosmeticsData.FindSpoilerById(spoilerId: string): any?
	for _, sp in ipairs(CosmeticsData.SPOILERS) do
		if sp.Id == spoilerId then
			return sp
		end
	end
	return nil
end

return CosmeticsData
