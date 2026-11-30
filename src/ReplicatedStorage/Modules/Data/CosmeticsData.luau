--!strict
-- Data/CosmeticsData.luau
-- Paint swatches, wheel finishes, aero spoilers, liveries/stripes, underglow neon colors, and tire lettering.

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

CosmeticsData.LIVERIES = {
	{ Id = "livery_none", Code = "none", Name = "Clean Factory" },
	{ Id = "livery_racing_stripes", Code = "racing_stripes", Name = "Twin Race Stripes" },
	{ Id = "livery_side_bolt", Code = "side_bolt", Name = "Side Bolt Accent" },
	{ Id = "livery_two_tone", Code = "two_tone", Name = "Two-Tone Panda" },
	{ Id = "livery_carbon_hood", Code = "carbon_hood", Name = "Carbon Hood" },
	{ Id = "livery_apex_checker", Code = "apex_checker", Name = "Apex Checkers" },
}

CosmeticsData.UNDERGLOW_COLORS = {
	{ Name = "Cyber Cyan", RGB = { 45, 225, 255 } },
	{ Name = "Tokyo Magenta", RGB = { 255, 55, 195 } },
	{ Name = "Nitro Green", RGB = { 65, 255, 115 } },
	{ Name = "Solar Amber", RGB = { 255, 185, 35 } },
	{ Name = "Crimson Pulse", RGB = { 255, 45, 65 } },
	{ Name = "Ice White", RGB = { 235, 245, 255 } },
}

CosmeticsData.TIRE_LETTERING = {
	{ Id = "tire_letter_none", Code = "none", Name = "Clean Rubber" },
	{ Id = "tire_letter_white", Code = "white", Name = "White Race" },
	{ Id = "tire_letter_yellow", Code = "yellow", Name = "Yellow Track" },
	{ Id = "tire_letter_red", Code = "red", Name = "Redline Pro" },
}

function CosmeticsData.FindSpoilerById(spoilerId: string): any?
	for _, sp in ipairs(CosmeticsData.SPOILERS) do
		if sp.Id == spoilerId then
			return sp
		end
	end
	return nil
end

function CosmeticsData.FindLiveryByCode(code: string): any?
	for _, liv in ipairs(CosmeticsData.LIVERIES) do
		if liv.Code == code then
			return liv
		end
	end
	return nil
end

function CosmeticsData.FindTireLetteringByCode(code: string): any?
	for _, tl in ipairs(CosmeticsData.TIRE_LETTERING) do
		if tl.Code == code then
			return tl
		end
	end
	return nil
end

return CosmeticsData
