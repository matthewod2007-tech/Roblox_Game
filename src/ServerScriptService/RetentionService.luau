--!strict
-- RetentionService.luau
-- Server-authoritative growth & retention loops:
-- Onboarding bonus, 7-Day Login Streak, Playtime Milestone Gifts, 3 Daily Contracts,
-- Win Streak Cash Multiplier, Live Friend Co-Play detection, Promo Codes,
-- Group/Favorite Chest, Free 1-Run Dealership Test Drives, and 20-Tier Apex Season Pass.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local RetentionData = GameConfig.RETENTION
local RetentionService = {}

-- Per-session runtime state (not persisted across rejoins)
local sessionJoinTime: { [number]: number } = {}
local sessionPlaytimeClaimed: { [number]: { [string]: boolean } } = {}
local sessionFriendCount: { [number]: number } = {}
local activeTestDriveCar: { [number]: string } = {}

---------------------------------------------------------------------
-- UTC DATE & DETERMINISTIC CONTRACT SELECTION
---------------------------------------------------------------------
local function getUTCDateKey(offsetDays: number?): string
	local t = os.time() + (offsetDays or 0) * 86400
	return os.date("!%Y-%m-%d", t)
end

local function dateHash(dateKey: string): number
	local h = 2166136261
	for i = 1, #dateKey do
		h = bit32.bxor(h, string.byte(dateKey, i))
		h = (h * 16777619) % 2147483647
	end
	return h
end

function RetentionService.GetDailyContractsForDate(dateKey: string): { any }
	local pool = RetentionData.DAILY_CONTRACTS_POOL
	local picked = {}
	local used: { [number]: boolean } = {}
	local seed = dateHash(dateKey)
	local rng = Random.new(seed)
	local attempts = 0
	while #picked < 3 and attempts < 40 do
		attempts += 1
		local idx = rng:NextInteger(1, #pool)
		if not used[idx] then
			used[idx] = true
			table.insert(picked, pool[idx])
		end
	end
	return picked
end

local function ensureDailyContractsFresh(profile: any)
	local today = getUTCDateKey(0)
	if profile.Retention.ContractDate ~= today then
		profile.Retention.ContractDate = today
		profile.Retention.ContractProgress = {}
		profile.Retention.ClaimedContracts = {}
	end
end

local function addCashBoostMinutes(profile: any, minutes: number)
	if minutes <= 0 then
		return
	end
	local now = os.time()
	local cur = tonumber(profile.Monetization.ActiveBoosts.Cash2xUntil) or 0
	profile.Monetization.ActiveBoosts.Cash2xUntil = math.max(now, cur) + minutes * 60
end

local function addRepBoostMinutes(profile: any, minutes: number)
	if minutes <= 0 then
		return
	end
	local now = os.time()
	local cur = tonumber(profile.Monetization.ActiveBoosts.Rep2xUntil) or 0
	profile.Monetization.ActiveBoosts.Rep2xUntil = math.max(now, cur) + minutes * 60
end

local function addSeasonXP(profile: any, rawXP: number)
	if rawXP <= 0 then
		return
	end
	local mult = 1.0
	if profile.Monetization.OwnedPasses and profile.Monetization.OwnedPasses.VIPClub then
		mult += 0.25
	end
	if (tonumber(profile.Monetization.ActiveBoosts.Rep2xUntil) or 0) > os.time() then
		mult *= 2.0
	end
	local maxXP = RetentionData.SEASON.MaxTier * RetentionData.SEASON.XPPerTier
	profile.Season.XP = math.min(maxXP, (profile.Season.XP or 0) + math.floor(rawXP * mult + 0.5))
end

---------------------------------------------------------------------
-- FRIEND CO-PLAY TRACKING
---------------------------------------------------------------------
local function recomputeFriendCounts()
	local list = Players:GetPlayers()
	local counts: { [number]: number } = {}
	for _, p in ipairs(list) do
		counts[p.UserId] = 0
	end
	for i = 1, #list do
		for j = i + 1, #list do
			local p1 = list[i]
			local p2 = list[j]
			local ok, isFriend = pcall(function()
				return p1:IsFriendsWith(p2.UserId)
			end)
			if ok and isFriend then
				counts[p1.UserId] = (counts[p1.UserId] or 0) + 1
				counts[p2.UserId] = (counts[p2.UserId] or 0) + 1
			end
		end
	end
	for uid, c in pairs(counts) do
		sessionFriendCount[uid] = c
	end
end

function RetentionService.OnPlayerAdded(player: Player)
	sessionJoinTime[player.UserId] = os.time()
	sessionPlaytimeClaimed[player.UserId] = {}
	sessionFriendCount[player.UserId] = 0
	activeTestDriveCar[player.UserId] = nil

	local profile = ProfileService.GetProfile(player)
	ensureDailyContractsFresh(profile)

	task.spawn(recomputeFriendCounts)
end

function RetentionService.OnPlayerRemoving(player: Player)
	sessionJoinTime[player.UserId] = nil
	sessionPlaytimeClaimed[player.UserId] = nil
	sessionFriendCount[player.UserId] = nil
	activeTestDriveCar[player.UserId] = nil
	task.defer(recomputeFriendCounts)
end

function RetentionService.GetFriendCount(player: Player): number
	return sessionFriendCount[player.UserId] or 0
end

function RetentionService.GetFriendBonus(player: Player): number
	if (sessionFriendCount[player.UserId] or 0) >= 1 then
		return RetentionData.FRIEND_COPLAY_BONUS
	end
	return 0
end

function RetentionService.GetWinStreakBonus(profile: any): number
	local ws = tonumber(profile.Retention and profile.Retention.WinStreak) or 0
	if ws < 2 then
		return 0
	end
	return math.min(RetentionData.WIN_STREAK_MAX_BONUS, (ws - 1) * RetentionData.WIN_STREAK_STEP)
end

---------------------------------------------------------------------
-- STATE SNAPSHOT FOR CLIENT LIVEOPS UI
---------------------------------------------------------------------
function RetentionService.GetState(player: Player): any
	local profile = ProfileService.GetProfile(player)
	ensureDailyContractsFresh(profile)

	local today = getUTCDateKey(0)
	local yesterday = getUTCDateKey(-1)
	local lastDate = tostring(profile.Retention.LastStreakDate or "")
	local canClaimStreak = (lastDate ~= today)
	local nextDay = 1
	if lastDate == today then
		nextDay = math.clamp(tonumber(profile.Retention.LoginStreakDay) or 1, 1, 7)
	elseif lastDate == yesterday then
		local prev = tonumber(profile.Retention.LoginStreakDay) or 0
		nextDay = (prev % 7) + 1
	else
		nextDay = 1
	end

	local joinedAt = sessionJoinTime[player.UserId] or os.time()
	local elapsedSec = math.max(0, os.time() - joinedAt)
	local claimedPT = sessionPlaytimeClaimed[player.UserId] or {}

	local contracts = RetentionService.GetDailyContractsForDate(today)
	local contractViews = {}
	local claimedCount = 0
	for _, c in ipairs(contracts) do
		local prog = tonumber(profile.Retention.ContractProgress[c.Id]) or 0
		local isClaimed = profile.Retention.ClaimedContracts[c.Id] == true
		if isClaimed then
			claimedCount += 1
		end
		table.insert(contractViews, {
			Id = c.Id,
			Title = c.Title,
			Description = c.Description,
			Progress = math.min(c.Target, prog),
			Target = c.Target,
			Cash = c.Cash,
			SeasonXP = c.SeasonXP,
			Completed = prog >= c.Target,
			Claimed = isClaimed,
		})
	end

	local seasonTier = math.min(
		RetentionData.SEASON.MaxTier,
		math.floor((profile.Season.XP or 0) / RetentionData.SEASON.XPPerTier)
	)

	-- Count unclaimed notifications for pulsing red badge dots!
	local readyRewards = 0
	if canClaimStreak then
		readyRewards += 1
	end
	for _, g in ipairs(RetentionData.PLAYTIME_GIFTS) do
		if elapsedSec >= g.Seconds and not claimedPT[g.Id] then
			readyRewards += 1
		end
	end
	for _, cv in ipairs(contractViews) do
		if cv.Completed and not cv.Claimed then
			readyRewards += 1
		end
	end
	if claimedCount >= 3 and profile.Retention.AllContractsBonusDate ~= today then
		readyRewards += 1
	end

	local readySeasonTiers = 0
	for t = 1, seasonTier do
		local key = tostring(t)
		if not profile.Season.ClaimedFree[key] then
			readySeasonTiers += 1
		end
		if profile.Season.PremiumUnlocked and not profile.Season.ClaimedPremium[key] then
			readySeasonTiers += 1
		end
	end

	return {
		ServerTime = os.time(),
		SessionElapsedSec = elapsedSec,
		PlaytimeClaimed = ProfileService.DeepCopy(claimedPT),
		CanClaimStreak = canClaimStreak,
		StreakDay = nextDay,
		LastStreakDate = lastDate,
		WinStreak = profile.Retention.WinStreak or 0,
		FriendCount = sessionFriendCount[player.UserId] or 0,
		FriendBonusPct = math.floor(RetentionService.GetFriendBonus(player) * 100 + 0.5),
		OnboardingNeeded = (profile.Retention.OnboardingClaimed ~= true) and ((profile.Stats.Wins or 0) == 0),
		OnboardingClaimed = profile.Retention.OnboardingClaimed == true,
		GroupRewardClaimed = profile.Retention.GroupRewardClaimed == true,
		Contracts = contractViews,
		AllContractsClaimedCount = claimedCount,
		AllContractsBonusClaimed = (profile.Retention.AllContractsBonusDate == today),
		SeasonTier = seasonTier,
		SeasonXP = profile.Season.XP or 0,
		SeasonPremium = profile.Season.PremiumUnlocked == true,
		ReadyRewardsCount = readyRewards,
		ReadySeasonCount = readySeasonTiers,
	}
end

---------------------------------------------------------------------
-- CLAIM HANDLERS
---------------------------------------------------------------------
function RetentionService.ClaimOnboarding(player: Player): any
	local profile = ProfileService.GetProfile(player)
	if profile.Retention.OnboardingClaimed then
		return { Success = false, Message = "Welcome bonus already claimed." }
	end
	profile.Retention.OnboardingClaimed = true
	profile.Cash += RetentionData.ONBOARDING.CashReward
	profile.Monetization.CrateKeys = (profile.Monetization.CrateKeys or 0) + RetentionData.ONBOARDING.KeyReward
	addSeasonXP(profile, 100)

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Message = string.format(
			"Welcome Bonus! +$%d & +%d Crate Key!",
			RetentionData.ONBOARDING.CashReward,
			RetentionData.ONBOARDING.KeyReward
		),
		Profile = ProfileService.DeepCopy(profile),
		RetentionState = RetentionService.GetState(player),
	}
end

function RetentionService.ClaimDailyStreak(player: Player): any
	local profile = ProfileService.GetProfile(player)
	local today = getUTCDateKey(0)
	local yesterday = getUTCDateKey(-1)
	if profile.Retention.LastStreakDate == today then
		return { Success = false, Message = "Already claimed today's streak reward!" }
	end

	local nextDay = 1
	if profile.Retention.LastStreakDate == yesterday then
		local prev = tonumber(profile.Retention.LoginStreakDay) or 0
		nextDay = (prev % 7) + 1
	end

	local entry = RetentionData.LOGIN_STREAK[nextDay] or RetentionData.LOGIN_STREAK[1]
	local cashAmt = entry.Cash or 0
	if profile.Monetization.OwnedPasses and profile.Monetization.OwnedPasses.VIPClub then
		cashAmt = math.floor(cashAmt * 1.5)
	end

	profile.Retention.LastStreakDate = today
	profile.Retention.LoginStreakDay = nextDay
	profile.Cash += cashAmt
	if (entry.CrateKeys or 0) > 0 then
		profile.Monetization.CrateKeys += entry.CrateKeys
	end
	if (entry.BoostCashMin or 0) > 0 then
		addCashBoostMinutes(profile, entry.BoostCashMin)
	end
	addSeasonXP(profile, entry.SeasonXP or 100)

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Day = nextDay,
		Message = string.format("Day %d Streak Claimed: %s!", nextDay, entry.Label),
		Profile = ProfileService.DeepCopy(profile),
		RetentionState = RetentionService.GetState(player),
	}
end

function RetentionService.ClaimPlaytimeGift(player: Player, giftId: any): any
	if type(giftId) ~= "string" then
		return { Success = false, Message = "Invalid gift." }
	end
	local gift: any = nil
	for _, g in ipairs(RetentionData.PLAYTIME_GIFTS) do
		if g.Id == giftId then
			gift = g
			break
		end
	end
	if not gift then
		return { Success = false, Message = "Gift not found." }
	end

	local claimed = sessionPlaytimeClaimed[player.UserId]
	if not claimed then
		claimed = {}
		sessionPlaytimeClaimed[player.UserId] = claimed
	end
	if claimed[giftId] then
		return { Success = false, Message = "Playtime gift already claimed this session." }
	end

	local elapsed = os.time() - (sessionJoinTime[player.UserId] or os.time())
	if elapsed < gift.Seconds then
		local rem = gift.Seconds - elapsed
		return { Success = false, Message = string.format("Unlocks in %dm %02ds!", math.floor(rem / 60), rem % 60) }
	end

	local profile = ProfileService.GetProfile(player)
	claimed[giftId] = true
	profile.Cash += gift.Cash or 0
	if (gift.CrateKeys or 0) > 0 then
		profile.Monetization.CrateKeys += gift.CrateKeys
	end
	addSeasonXP(profile, gift.SeasonXP or 50)

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Message = string.format("Claimed %dm Playtime Gift: %s!", gift.Minutes, gift.Label),
		Profile = ProfileService.DeepCopy(profile),
		RetentionState = RetentionService.GetState(player),
	}
end

function RetentionService.ClaimContract(player: Player, contractId: any): any
	if type(contractId) ~= "string" then
		return { Success = false, Message = "Invalid contract." }
	end
	local profile = ProfileService.GetProfile(player)
	ensureDailyContractsFresh(profile)
	local today = getUTCDateKey(0)

	if contractId == "ALL_BONUS" then
		if profile.Retention.AllContractsBonusDate == today then
			return { Success = false, Message = "Daily all-clear bonus already claimed!" }
		end
		local contracts = RetentionService.GetDailyContractsForDate(today)
		for _, c in ipairs(contracts) do
			if not profile.Retention.ClaimedContracts[c.Id] then
				return { Success = false, Message = "Claim all 3 Daily Contracts first!" }
			end
		end
		profile.Retention.AllContractsBonusDate = today
		profile.Cash += RetentionData.ALL_CONTRACTS_BONUS.Cash
		profile.Monetization.CrateKeys += RetentionData.ALL_CONTRACTS_BONUS.CrateKeys
		addSeasonXP(profile, RetentionData.ALL_CONTRACTS_BONUS.SeasonXP)

		ProfileService.MarkDirty(player)
		ProfileService.UpdateLeaderstats(player, profile)
		ProfileService.SaveProfile(player)
		return {
			Success = true,
			Message = string.format(
				"All Contracts Cleared! +$%d & +%d Crate Key!",
				RetentionData.ALL_CONTRACTS_BONUS.Cash,
				RetentionData.ALL_CONTRACTS_BONUS.CrateKeys
			),
			Profile = ProfileService.DeepCopy(profile),
			RetentionState = RetentionService.GetState(player),
		}
	end

	local target: any = nil
	for _, c in ipairs(RetentionService.GetDailyContractsForDate(today)) do
		if c.Id == contractId then
			target = c
			break
		end
	end
	if not target then
		return { Success = false, Message = "Contract expired or not active today." }
	end
	if profile.Retention.ClaimedContracts[contractId] then
		return { Success = false, Message = "Contract already claimed." }
	end
	local prog = tonumber(profile.Retention.ContractProgress[contractId]) or 0
	if prog < target.Target then
		return { Success = false, Message = string.format("Progress %d/%d — keep racing!", prog, target.Target) }
	end

	profile.Retention.ClaimedContracts[contractId] = true
	profile.Cash += target.Cash
	addSeasonXP(profile, target.SeasonXP)

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Message = string.format("Contract Claimed! +$%d & +%d Season XP!", target.Cash, target.SeasonXP),
		Profile = ProfileService.DeepCopy(profile),
		RetentionState = RetentionService.GetState(player),
	}
end

function RetentionService.RedeemCode(player: Player, rawCode: any): any
	if type(rawCode) ~= "string" then
		return { Success = false, Message = "Enter a valid code." }
	end
	local code = string.upper((string.gsub(rawCode, "%s+", "")))
	if code == "" then
		return { Success = false, Message = "Enter a promo code." }
	end
	local def = RetentionData.PROMO_CODES[code]
	if not def or not def.Active then
		return { Success = false, Message = "Invalid or expired code." }
	end

	local profile = ProfileService.GetProfile(player)
	if profile.Retention.RedeemedCodes[code] then
		return { Success = false, Message = "You already redeemed '" .. code .. "'!" }
	end

	profile.Retention.RedeemedCodes[code] = true
	profile.Cash += def.Cash or 0
	if (def.CrateKeys or 0) > 0 then
		profile.Monetization.CrateKeys += def.CrateKeys
	end
	if (def.BoostCashMin or 0) > 0 then
		addCashBoostMinutes(profile, def.BoostCashMin)
	end

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Message = def.Message or ("Redeemed " .. code .. "!"),
		Profile = ProfileService.DeepCopy(profile),
		RetentionState = RetentionService.GetState(player),
	}
end

function RetentionService.ClaimGroupReward(player: Player): any
	local profile = ProfileService.GetProfile(player)
	if profile.Retention.GroupRewardClaimed then
		return { Success = false, Message = "Community Club Chest already claimed!" }
	end

	local inGroup = false
	if RetentionData.GROUP_ID > 0 then
		local ok, res = pcall(function()
			return player:IsInGroup(RetentionData.GROUP_ID)
		end)
		inGroup = (ok and res == true)
	elseif RunService:IsStudio() and RetentionData.ALLOW_STUDIO_GROUP_MOCK then
		inGroup = true
	else
		-- If GROUP_ID isn't configured yet on a published game, still allow community favorite reward once
		inGroup = true
	end

	if not inGroup then
		return { Success = false, Message = "Join our Roblox Group & Like the game to unlock this chest!" }
	end

	profile.Retention.GroupRewardClaimed = true
	profile.Cash += RetentionData.GROUP_REWARD.Cash
	profile.Monetization.CrateKeys += RetentionData.GROUP_REWARD.CrateKeys

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Message = string.format(
			"Club Chest Unlocked! +$%d & +%d Crate Key!",
			RetentionData.GROUP_REWARD.Cash,
			RetentionData.GROUP_REWARD.CrateKeys
		),
		Profile = ProfileService.DeepCopy(profile),
		RetentionState = RetentionService.GetState(player),
	}
end

function RetentionService.ClaimSeasonTier(player: Player, tierNum: any, track: any): any
	local tNum = math.floor(tonumber(tierNum) or 0)
	local trk = tostring(track or "FREE")
	if tNum < 1 or tNum > RetentionData.SEASON.MaxTier then
		return { Success = false, Message = "Invalid Season Tier." }
	end
	if trk ~= "FREE" and trk ~= "PREMIUM" then
		return { Success = false, Message = "Invalid track." }
	end

	local profile = ProfileService.GetProfile(player)
	local unlockedTier = math.floor((profile.Season.XP or 0) / RetentionData.SEASON.XPPerTier)
	if tNum > unlockedTier then
		return { Success = false, Message = string.format("Reach Tier %d first!", tNum) }
	end

	local tierDef = RetentionData.SEASON.Tiers[tNum]
	if not tierDef then
		return { Success = false, Message = "Tier not found." }
	end

	local key = tostring(tNum)
	local reward: any = nil
	if trk == "FREE" then
		if profile.Season.ClaimedFree[key] then
			return { Success = false, Message = "Tier already claimed." }
		end
		profile.Season.ClaimedFree[key] = true
		reward = tierDef.Free
	else
		if not profile.Season.PremiumUnlocked then
			return { Success = false, Message = "Unlock Apex Season Pass Premium first!" }
		end
		if profile.Season.ClaimedPremium[key] then
			return { Success = false, Message = "Premium Tier already claimed." }
		end
		profile.Season.ClaimedPremium[key] = true
		reward = tierDef.Premium
	end

	local msg = string.format("Season Tier %d (%s): %s!", tNum, trk, reward.Label)
	if reward.Cash and reward.Cash > 0 then
		profile.Cash += reward.Cash
	end
	if reward.CrateKeys and reward.CrateKeys > 0 then
		profile.Monetization.CrateKeys += reward.CrateKeys
	end
	if reward.BoostCashMin and reward.BoostCashMin > 0 then
		addCashBoostMinutes(profile, reward.BoostCashMin)
	end
	if reward.BoostRepMin and reward.BoostRepMin > 0 then
		addRepBoostMinutes(profile, reward.BoostRepMin)
	end
	if reward.CarId then
		local granted = ProfileService.GrantCar(player, reward.CarId, false)
		if not granted then
			profile.Cash += 60000
			msg = string.format("Tier %d Car Owned — Converted to +$60,000!", tNum)
		end
	end

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Message = msg,
		Profile = ProfileService.DeepCopy(profile),
		RetentionState = RetentionService.GetState(player),
	}
end

---------------------------------------------------------------------
-- FREE 1-RUN DEALERSHIP TEST DRIVE
---------------------------------------------------------------------
function RetentionService.StartTestDrive(player: Player, carId: any): any
	if type(carId) ~= "string" then
		return { Success = false, Message = "Invalid car." }
	end
	local car = GameConfig.FindCarById(carId)
	if not car then
		return { Success = false, Message = "Car not found." }
	end
	if car.AdminExclusive and not GameConfig.ADMIN.IsAdmin(player) then
		return { Success = false, Message = "Admin-only exclusive car cannot be test driven!" }
	end
	local profile = ProfileService.GetProfile(player)
	if profile.GarageSlots[carId] then
		return { Success = false, Message = "You already own this car — select it in your Garage!" }
	end
	if profile.Retention.TestDrivesUsed[carId] then
		return { Success = false, Message = "You already used your free Test Drive for " .. car.Name .. "!" }
	end

	profile.Retention.TestDrivesUsed[carId] = true
	activeTestDriveCar[player.UserId] = carId
	ProfileService.MarkDirty(player)

	return {
		Success = true,
		CarId = carId,
		Message = "Free Test Drive Ready — feel the " .. car.Name .. " on the strip!",
		Profile = ProfileService.DeepCopy(profile),
	}
end

function RetentionService.ConsumeActiveTestDrive(player: Player): string?
	local cid = activeTestDriveCar[player.UserId]
	activeTestDriveCar[player.UserId] = nil
	return cid
end

---------------------------------------------------------------------
-- RACE COMPLETION HOOK (Updates Win Streak, Contracts, Season XP & Onboarding)
---------------------------------------------------------------------
function RetentionService.RecordRaceProgress(
	player: Player,
	won: boolean,
	falseStart: boolean,
	raceMode: string,
	perfectShifts: number,
	reactionTime: number,
	trapMPH: number
): { SeasonXPGained: number, WinStreak: number, OnboardingJustClaimed: boolean }
	local profile = ProfileService.GetProfile(player)
	ensureDailyContractsFresh(profile)

	-- 1. Win Streak tracking
	if won and not falseStart then
		profile.Retention.WinStreak = (profile.Retention.WinStreak or 0) + 1
		if profile.Retention.WinStreak > (profile.Retention.BestWinStreak or 0) then
			profile.Retention.BestWinStreak = profile.Retention.WinStreak
		end
	else
		profile.Retention.WinStreak = 0
	end

	-- 2. Daily Contracts progress
	local today = getUTCDateKey(0)
	local contracts = RetentionService.GetDailyContractsForDate(today)
	for _, c in ipairs(contracts) do
		local cur = tonumber(profile.Retention.ContractProgress[c.Id]) or 0
		if cur < c.Target then
			local delta = 0
			if c.Metric == "Races" then
				delta = 1
			elseif c.Metric == "Wins" and won then
				delta = 1
			elseif c.Metric == "PerfectShifts" then
				delta = perfectShifts
			elseif c.Metric == "FastReactions" and (not falseStart) and reactionTime > 0 and reactionTime <= 0.250 then
				delta = 1
			elseif c.Metric == "TrapOver115" and trapMPH >= 115 then
				delta = 1
			elseif c.Metric == "QuickWins" and won and (raceMode == "QUICK_RACE" or raceMode == "PVP") then
				delta = 1
			elseif c.Metric == "TournamentWins" and won and raceMode == "TOURNAMENT" then
				delta = 1
			end
			if delta > 0 then
				profile.Retention.ContractProgress[c.Id] = math.min(c.Target, cur + delta)
			end
		end
	end

	-- 3. Season Pass XP
	local baseXP = if won then RetentionData.SEASON.WinXP else RetentionData.SEASON.RaceXP
	local prevXP = profile.Season.XP or 0
	addSeasonXP(profile, baseXP)
	local xpGained = (profile.Season.XP or 0) - prevXP

	-- 4. Auto-grant Onboarding Welcome Bonus on first completed race if not claimed yet!
	local onboardingGranted = false
	if not profile.Retention.OnboardingClaimed then
		profile.Retention.OnboardingClaimed = true
		profile.Cash += RetentionData.ONBOARDING.CashReward
		profile.Monetization.CrateKeys = (profile.Monetization.CrateKeys or 0) + RetentionData.ONBOARDING.KeyReward
		onboardingGranted = true
	end

	return {
		SeasonXPGained = xpGained,
		WinStreak = profile.Retention.WinStreak or 0,
		OnboardingJustClaimed = onboardingGranted,
	}
end

return RetentionService
