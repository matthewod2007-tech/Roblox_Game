--!strict
-- Data/RetentionData.luau
-- Configuration for Onboarding, 7-Day Login Streaks, Playtime Milestone Gifts,
-- Daily Contracts, Win Streak Multipliers, Friend Co-Play, Promo Codes, Group Chest,
-- and the 20-Tier Apex Season Pass.

local RetentionData = {}

-- Creator Hub Group ID (replace 0 with your real Roblox Group ID before publishing)
RetentionData.GROUP_ID = 0
RetentionData.ALLOW_STUDIO_GROUP_MOCK = true

-- 1. Zero-Friction First-60-Seconds Onboarding Bonus
RetentionData.ONBOARDING = {
	CashReward = 2500,
	KeyReward = 1,
	StarterOpponentId = "rookie",
	StarterTrackId = "alpine_highway",
	StarterDistance = "1/8 Mile",
}

-- 2. Group / Community Favorite Chest (One-Time Claim)
RetentionData.GROUP_REWARD = {
	Cash = 5000,
	CrateKeys = 1,
	Label = "COMMUNITY CLUB CHEST",
}

-- 3. Win Streak Cash Multiplier (+10% per consecutive win starting at 2 wins, max +50%)
RetentionData.WIN_STREAK_STEP = 0.10
RetentionData.WIN_STREAK_MAX_BONUS = 0.50

-- 4. Friend Co-Play Bonus (+15% Cash when at least 1 Roblox friend is in the same server)
RetentionData.FRIEND_COPLAY_BONUS = 0.15

-- 5. 7-Day Daily Login Streak Calendar (loops back to Day 1 after Day 7)
RetentionData.LOGIN_STREAK = {
	{ Day = 1, Label = "$2,500 CASH", Cash = 2500, CrateKeys = 0, BoostCashMin = 0, SeasonXP = 75 },
	{ Day = 2, Label = "$4,000 CASH", Cash = 4000, CrateKeys = 0, BoostCashMin = 0, SeasonXP = 100 },
	{ Day = 3, Label = "1x CRATE KEY", Cash = 1500, CrateKeys = 1, BoostCashMin = 0, SeasonXP = 125 },
	{ Day = 4, Label = "$7,500 CASH", Cash = 7500, CrateKeys = 0, BoostCashMin = 0, SeasonXP = 150 },
	{ Day = 5, Label = "30m 2x CASH", Cash = 2500, CrateKeys = 0, BoostCashMin = 30, SeasonXP = 175 },
	{ Day = 6, Label = "2x CRATE KEYS", Cash = 5000, CrateKeys = 2, BoostCashMin = 0, SeasonXP = 200 },
	{ Day = 7, Label = "$15K + 3 KEYS", Cash = 15000, CrateKeys = 3, BoostCashMin = 30, SeasonXP = 350 },
}

-- 6. In-Session Playtime Milestone Gifts (seconds elapsed in current server session)
RetentionData.PLAYTIME_GIFTS = {
	{ Id = "pt_5m", Minutes = 5, Seconds = 300, Label = "$1,500", Cash = 1500, CrateKeys = 0, SeasonXP = 50 },
	{ Id = "pt_15m", Minutes = 15, Seconds = 900, Label = "$3,500", Cash = 3500, CrateKeys = 0, SeasonXP = 100 },
	{ Id = "pt_30m", Minutes = 30, Seconds = 1800, Label = "1x KEY", Cash = 2000, CrateKeys = 1, SeasonXP = 150 },
	{ Id = "pt_60m", Minutes = 60, Seconds = 3600, Label = "$10K + KEY", Cash = 10000, CrateKeys = 1, SeasonXP = 250 },
}

-- 7. Daily Contracts Pool (3 deterministic contracts selected per UTC day)
RetentionData.DAILY_CONTRACTS_POOL = {
	{
		Id = "dc_win_3",
		Title = "Street Dominator",
		Description = "Win 3 drag races in any mode.",
		Metric = "Wins",
		Target = 3,
		Cash = 3500,
		SeasonXP = 120,
	},
	{
		Id = "dc_shifts_6",
		Title = "Shift Maestro",
		Description = "Hit 6 Perfect Shifts across races.",
		Metric = "PerfectShifts",
		Target = 6,
		Cash = 3000,
		SeasonXP = 100,
	},
	{
		Id = "dc_races_5",
		Title = "Strip Regular",
		Description = "Complete 5 races on any track.",
		Metric = "Races",
		Target = 5,
		Cash = 2800,
		SeasonXP = 100,
	},
	{
		Id = "dc_clean_launch_3",
		Title = "Lightning Reflexes",
		Description = "Launch under 0.250s R/T 3 times.",
		Metric = "FastReactions",
		Target = 3,
		Cash = 3600,
		SeasonXP = 130,
	},
	{
		Id = "dc_trap_115",
		Title = "Speed Demon",
		Description = "Hit 115+ MPH trap speed in a race.",
		Metric = "TrapOver115",
		Target = 1,
		Cash = 3200,
		SeasonXP = 110,
	},
	{
		Id = "dc_quick_2",
		Title = "Quick Match Hustler",
		Description = "Win 2 Class-Matched Quick Races.",
		Metric = "QuickWins",
		Target = 2,
		Cash = 4000,
		SeasonXP = 140,
	},
	{
		Id = "dc_tourney_1",
		Title = "Bracket Contender",
		Description = "Win 1 Tournament heat.",
		Metric = "TournamentWins",
		Target = 1,
		Cash = 4500,
		SeasonXP = 150,
	},
	{
		Id = "dc_win_5",
		Title = "Unstoppable",
		Description = "Win 5 races today.",
		Metric = "Wins",
		Target = 5,
		Cash = 5500,
		SeasonXP = 175,
	},
	{
		Id = "dc_shifts_10",
		Title = "Redline Precision",
		Description = "Hit 10 Perfect Shifts today.",
		Metric = "PerfectShifts",
		Target = 10,
		Cash = 4800,
		SeasonXP = 150,
	},
}

RetentionData.ALL_CONTRACTS_BONUS = {
	Cash = 5000,
	CrateKeys = 1,
	SeasonXP = 200,
}

-- 8. Redeemable Promo Codes (case-insensitive, one-time per player)
RetentionData.PROMO_CODES = {
	RELEASE = {
		Active = true,
		Cash = 5000,
		CrateKeys = 1,
		Message = "Launch Celebration: +$5,000 & 1x Crate Key!",
	},
	TURBO = {
		Active = true,
		Cash = 3500,
		CrateKeys = 0,
		BoostCashMin = 15,
		Message = "Turbo Gift: +$3,500 & 15m 2x Cash Boost!",
	},
	APEX2026 = {
		Active = true,
		Cash = 7500,
		CrateKeys = 1,
		Message = "Apex Gift: +$7,500 & 1x Crate Key!",
	},
	M3GTR = {
		Active = true,
		Cash = 4500,
		CrateKeys = 1,
		Message = "Most Wanted Fan Code: +$4,500 & 1x Crate Key!",
	},
}

-- 9. 20-Tier Apex Season Pass ("Season 1: Midnight Legends")
RetentionData.SEASON = {
	Id = "season_1",
	Name = "SEASON 1: MIDNIGHT LEGENDS",
	XPPerTier = 250,
	MaxTier = 20,
	RaceXP = 25,
	WinXP = 45,
	Tiers = {
		{ Tier = 1, Free = { Label = "$2,000", Cash = 2000 }, Premium = { Label = "$5,000", Cash = 5000 } },
		{ Tier = 2, Free = { Label = "$2,500", Cash = 2500 }, Premium = { Label = "1x KEY", CrateKeys = 1 } },
		{ Tier = 3, Free = { Label = "1x KEY", CrateKeys = 1 }, Premium = { Label = "$7,500", Cash = 7500 } },
		{ Tier = 4, Free = { Label = "$3,500", Cash = 3500 }, Premium = { Label = "30m 2x CASH", BoostCashMin = 30 } },
		{ Tier = 5, Free = { Label = "$4,500", Cash = 4500 }, Premium = { Label = "2x KEYS", CrateKeys = 2 } },
		{ Tier = 6, Free = { Label = "1x KEY", CrateKeys = 1 }, Premium = { Label = "$10,000", Cash = 10000 } },
		{ Tier = 7, Free = { Label = "$5,000", Cash = 5000 }, Premium = { Label = "30m 2x XP", BoostRepMin = 30 } },
		{ Tier = 8, Free = { Label = "$6,000", Cash = 6000 }, Premium = { Label = "2x KEYS", CrateKeys = 2 } },
		{ Tier = 9, Free = { Label = "1x KEY", CrateKeys = 1 }, Premium = { Label = "$14,000", Cash = 14000 } },
		{ Tier = 10, Free = { Label = "$10,000", Cash = 10000 }, Premium = { Label = "3x KEYS + $15K", Cash = 15000, CrateKeys = 3 } },
		{ Tier = 11, Free = { Label = "$7,500", Cash = 7500 }, Premium = { Label = "30m 2x CASH", BoostCashMin = 30 } },
		{ Tier = 12, Free = { Label = "1x KEY", CrateKeys = 1 }, Premium = { Label = "$18,000", Cash = 18000 } },
		{ Tier = 13, Free = { Label = "$8,500", Cash = 8500 }, Premium = { Label = "2x KEYS", CrateKeys = 2 } },
		{ Tier = 14, Free = { Label = "$9,500", Cash = 9500 }, Premium = { Label = "$22,000", Cash = 22000 } },
		{ Tier = 15, Free = { Label = "2x KEYS", CrateKeys = 2 }, Premium = { Label = "3x KEYS + 2x CASH", CrateKeys = 3, BoostCashMin = 30 } },
		{ Tier = 16, Free = { Label = "$12,000", Cash = 12000 }, Premium = { Label = "$28,000", Cash = 28000 } },
		{ Tier = 17, Free = { Label = "2x KEYS", CrateKeys = 2 }, Premium = { Label = "3x KEYS", CrateKeys = 3 } },
		{ Tier = 18, Free = { Label = "$15,000", Cash = 15000 }, Premium = { Label = "$35,000", Cash = 35000 } },
		{ Tier = 19, Free = { Label = "2x KEYS", CrateKeys = 2 }, Premium = { Label = "4x KEYS", CrateKeys = 4 } },
		{
			Tier = 20,
			Free = { Label = "$30,000 + 3 KEYS", Cash = 30000, CrateKeys = 3 },
			Premium = { Label = "RX-7 FORTUNE '06", CarId = "rx7_veilside_06", Cash = 25000 },
		},
	},
}

return RetentionData
