--!strict
-- Data/MonetizationData.luau
-- Central catalog of Roblox Gamepasses, Developer Products, Pixel Mystery Crate drop odds,
-- and Studio Test-Mode purchase simulation config.
-- NOTE: Replace Id = 0 placeholders with your published Roblox Creator Hub Gamepass & DevProduct IDs.

local MonetizationData = {}

-- Enables instant zero-cost simulated purchases when testing inside Roblox Studio (never active in live games!)
MonetizationData.ALLOW_STUDIO_TEST_PURCHASES = true

-- Starter Pack availability window after first join (24 hours in seconds)
MonetizationData.STARTER_PACK_DURATION_SEC = 86400

---------------------------------------------------------------------
-- GAMEPASSES (Permanent One-Time Perks)
---------------------------------------------------------------------
MonetizationData.GAMEPASSES = {
	{
		Key = "DoubleCash",
		Id = 0, -- Replace with Roblox Gamepass ID
		DefaultRobux = 199,
		Name = "2x RACE CASH FOREVER",
		ShortTag = "2x CASH",
		AccentColor = { 62, 215, 118 },
		Description = "Permanently doubles all race, league, quick race, tournament & story cash payouts!",
	},
	{
		Key = "VIPClub",
		Id = 0, -- Replace with Roblox Gamepass ID
		DefaultRobux = 299,
		Name = "VIP RACER CLUB",
		ShortTag = "VIP",
		AccentColor = { 255, 205, 48 },
		Description = "Golden [VIP] badge, +25% Cash & Season XP boost, +50% Daily Streak cash, and server flex tag!",
	},
	{
		Key = "CustomFlex",
		Id = 0, -- Replace with Roblox Gamepass ID
		DefaultRobux = 99,
		Name = "CUSTOM FLEX PACK",
		ShortTag = "FLEX",
		AccentColor = { 245, 78, 195 },
		Description = "Unlocks colored Tire Smoke (Cyan, Pink, Gold, Lime, Crimson) & Custom Exhaust Flame colors!",
	},
}

---------------------------------------------------------------------
-- DEVELOPER PRODUCTS (Repeatable & Bundle Purchases via ProcessReceipt)
---------------------------------------------------------------------
MonetizationData.DEV_PRODUCTS = {
	{
		Key = "StarterPack",
		Id = 0, -- Replace with Roblox DevProduct ID
		DefaultRobux = 79,
		Category = "STARTER",
		Name = "STARTER ICON PACK (75% OFF)",
		Description = "Eclipse GSX '95 (Fast & Furious Edition) + $20,000 Cash + 2x Crate Keys!",
		OneTime = true,
		Reward = {
			CarId = "eclipse_gsx_99",
			Cash = 20000,
			CrateKeys = 2,
		},
	},
	{
		Key = "SeasonPass_Premium",
		Id = 0,
		DefaultRobux = 249,
		Category = "SEASON",
		Name = "APEX SEASON PASS PREMIUM",
		Description = "Unlocks all 20 Premium Season Tiers including the RX-7 Fortune '06 grand prize!",
		OneTime = true,
		Reward = {
			UnlockSeasonPremium = true,
		},
	},
	{
		Key = "CashPack_S",
		Id = 0,
		DefaultRobux = 49,
		Category = "CASH",
		Name = "$12,000 CASH STACK",
		Description = "Instant $12,000 bankroll for upgrades or a new ride.",
		Reward = { Cash = 12000 },
	},
	{
		Key = "CashPack_M",
		Id = 0,
		DefaultRobux = 129,
		Category = "CASH",
		Name = "$40,000 TUNER VAULT",
		Description = "Instant $40,000 — enough for Class A legends like the M3 GTR '05!",
		Badge = "POPULAR",
		Reward = { Cash = 40000 },
	},
	{
		Key = "CashPack_L",
		Id = 0,
		DefaultRobux = 249,
		Category = "CASH",
		Name = "$100,000 PRO BANKROLL",
		Description = "Instant $100,000 to build a Class S/R1 supercar monster.",
		Badge = "BEST VALUE",
		Reward = { Cash = 100000 },
	},
	{
		Key = "CashPack_XL",
		Id = 0,
		DefaultRobux = 499,
		Category = "CASH",
		Name = "$275,000 APEX TREASURY",
		Description = "Massive $275,000 cash drop for endgame Class R2/X drag builds.",
		Badge = "MEGA +38%",
		Reward = { Cash = 275000 },
	},
	{
		Key = "CrateKey_1",
		Id = 0,
		DefaultRobux = 49,
		Category = "CRATE",
		Name = "1x MYSTERY CRATE KEY",
		Description = "Open 1 Pixel Mystery Crate for rare cash jackpots & famous icon cars.",
		IsPaidRandom = true,
		Reward = { CrateKeys = 1 },
	},
	{
		Key = "CrateKey_5",
		Id = 0,
		DefaultRobux = 199,
		Category = "CRATE",
		Name = "5x CRATE KEY BUNDLE",
		Description = "5 Pixel Mystery Crate Keys (Save 20%!).",
		Badge = "SAVE 20%",
		IsPaidRandom = true,
		Reward = { CrateKeys = 5 },
	},
	{
		Key = "Boost_Cash30",
		Id = 0,
		DefaultRobux = 39,
		Category = "BOOST",
		Name = "2x CASH BOOST (30 MIN)",
		Description = "Doubles all race cash earnings for 30 minutes (stacks with 2x Cash Pass!).",
		Reward = { BoostCashMin = 30 },
	},
	{
		Key = "Boost_Rep30",
		Id = 0,
		DefaultRobux = 29,
		Category = "BOOST",
		Name = "2x SEASON XP BOOST (30 MIN)",
		Description = "Doubles Season Pass XP & Story Reputation earned for 30 minutes.",
		Reward = { BoostRepMin = 30 },
	},
}

---------------------------------------------------------------------
-- PIXEL MYSTERY CRATE LOOT TABLE (100.0% EXACT TRANSPARENT DROP ODDS)
-- Required by Roblox Paid Random Item policy to display exact probabilities!
---------------------------------------------------------------------
MonetizationData.CRATE_LOOT_TABLE = {
	{
		Id = "crate_common_cash1",
		Rarity = "COMMON",
		ChancePct = 30.0,
		Color = { 165, 178, 198 },
		Name = "$4,500 Street Cash",
		Cash = 4500,
	},
	{
		Id = "crate_common_cash2",
		Rarity = "COMMON",
		ChancePct = 20.0,
		Color = { 165, 178, 198 },
		Name = "$6,500 Tuner Cash",
		Cash = 6500,
	},
	{
		Id = "crate_rare_cash",
		Rarity = "RARE",
		ChancePct = 20.0,
		Color = { 62, 162, 255 },
		Name = "$13,500 Pro Cash",
		Cash = 13500,
	},
	{
		Id = "crate_rare_boost",
		Rarity = "RARE",
		ChancePct = 10.0,
		Color = { 62, 162, 255 },
		Name = "$8,000 + 30m 2x Cash",
		Cash = 8000,
		BoostCashMin = 30,
	},
	{
		Id = "crate_epic_cash",
		Rarity = "EPIC",
		ChancePct = 15.0,
		Color = { 178, 78, 255 },
		Name = "$30,000 Epic Vault",
		Cash = 30000,
	},
	{
		Id = "crate_legendary_r34",
		Rarity = "LEGENDARY",
		ChancePct = 4.0,
		Color = { 255, 185, 38 },
		Name = "Skyline R34 '99 (2F2F)",
		CarId = "skyline_r34_2f",
		DuplicateCash = 65000,
		AnnounceServer = true,
	},
	{
		Id = "crate_mythic_jesko",
		Rarity = "MYTHIC",
		ChancePct = 1.0,
		Color = { 255, 62, 88 },
		Name = "Jesko Absolut '24",
		CarId = "jesko_apex_24",
		DuplicateCash = 180000,
		AnnounceServer = true,
	},
}

-- Summary tiers shown transparently in the Crate Odds header
MonetizationData.CRATE_ODDS_SUMMARY = {
	{ Rarity = "COMMON", ChancePct = 50, Color = { 165, 178, 198 } },
	{ Rarity = "RARE", ChancePct = 30, Color = { 62, 162, 255 } },
	{ Rarity = "EPIC", ChancePct = 15, Color = { 178, 78, 255 } },
	{ Rarity = "LEGENDARY", ChancePct = 4, Color = { 255, 185, 38 } },
	{ Rarity = "MYTHIC", ChancePct = 1, Color = { 255, 62, 88 } },
}

function MonetizationData.FindGamepassByKey(key: string): any?
	for _, gp in ipairs(MonetizationData.GAMEPASSES) do
		if gp.Key == key then
			return gp
		end
	end
	return nil
end

function MonetizationData.FindGamepassById(id: number): any?
	if id <= 0 then
		return nil
	end
	for _, gp in ipairs(MonetizationData.GAMEPASSES) do
		if gp.Id == id then
			return gp
		end
	end
	return nil
end

function MonetizationData.FindProductByKey(key: string): any?
	for _, p in ipairs(MonetizationData.DEV_PRODUCTS) do
		if p.Key == key then
			return p
		end
	end
	return nil
end

function MonetizationData.FindProductById(id: number): any?
	if id <= 0 then
		return nil
	end
	for _, p in ipairs(MonetizationData.DEV_PRODUCTS) do
		if p.Id == id then
			return p
		end
	end
	return nil
end

-- Helper to pick the smallest Cash Pack that covers a cash shortfall
function MonetizationData.RecommendCashPack(shortfall: number): any
	local best: any = nil
	for _, p in ipairs(MonetizationData.DEV_PRODUCTS) do
		if p.Category == "CASH" and p.Reward and (p.Reward.Cash or 0) >= shortfall then
			if not best or p.Reward.Cash < best.Reward.Cash then
				best = p
			end
		end
	end
	return best or MonetizationData.FindProductByKey("CashPack_XL")
end

return MonetizationData
