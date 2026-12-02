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
	{ Id = "livery_most_wanted", Code = "most_wanted", Name = "Most Wanted Blue" },
	{ Id = "livery_furious_tribal", Code = "furious_tribal", Name = "Furious Tribal" },
	{ Id = "livery_bayside_stripes", Code = "bayside_stripes", Name = "Bayside R34" },
	{ Id = "livery_tokyo_drift", Code = "tokyo_drift", Name = "Tokyo Two-Tone" },
	{ Id = "livery_hyper_tangerine", Code = "hyper_tangerine", Name = "Carbon Tangerine" },
}

-- Custom Flex Pass Cosmetic Presets (Tire Smoke & Exhaust Flame Colors)
CosmeticsData.SMOKE_COLORS = {
	{ Id = "smoke_default", Code = "default", Name = "Classic White", RGB = { 228, 232, 240 } },
	{ Id = "smoke_cyan", Code = "cyan", Name = "Cyber Cyan", RGB = { 65, 230, 255 } },
	{ Id = "smoke_pink", Code = "pink", Name = "Tokyo Pink", RGB = { 255, 78, 198 } },
	{ Id = "smoke_gold", Code = "gold", Name = "24K Gold", RGB = { 255, 208, 62 } },
	{ Id = "smoke_lime", Code = "lime", Name = "Nitro Lime", RGB = { 92, 255, 112 } },
	{ Id = "smoke_crimson", Code = "crimson", Name = "Redline Red", RGB = { 255, 58, 72 } },
}

CosmeticsData.FLAME_COLORS = {
	{ Id = "flame_default", Code = "default", Name = "Classic Orange", Outer = { 220, 42, 18 }, Mid = { 255, 128, 22 }, Core = { 255, 244, 155 } },
	{ Id = "flame_plasma", Code = "plasma", Name = "Plasma Purple", Outer = { 130, 32, 235 }, Mid = { 215, 78, 255 }, Core = { 250, 225, 255 } },
	{ Id = "flame_emerald", Code = "emerald", Name = "Venom Green", Outer = { 24, 165, 58 }, Mid = { 78, 255, 120 }, Core = { 225, 255, 230 } },
	{ Id = "flame_crimson", Code = "crimson", Name = "Hellfire Red", Outer = { 185, 12, 28 }, Mid = { 255, 48, 65 }, Core = { 255, 210, 210 } },
	{ Id = "flame_gold", Code = "gold", Name = "Solar Gold", Outer = { 215, 125, 15 }, Mid = { 255, 205, 42 }, Core = { 255, 252, 215 } },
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

function CosmeticsData.FindSmokeColorByCode(code: string): any?
	for _, sc in ipairs(CosmeticsData.SMOKE_COLORS) do
		if sc.Code == code then
			return sc
		end
	end
	return nil
end

function CosmeticsData.FindFlameColorByCode(code: string): any?
	for _, fc in ipairs(CosmeticsData.FLAME_COLORS) do
		if fc.Code == code then
			return fc
		end
	end
	return nil
end

return CosmeticsData
