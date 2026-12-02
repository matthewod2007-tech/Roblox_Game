--!strict
-- MonetizationService.luau
-- Server-authoritative Roblox monetization engine:
--   • Gamepasses (2x Race Cash, VIP Club, Custom Flex) via MarketplaceService + live purchase listener
--   • Developer Products via bulletproof idempotent MarketplaceService.ProcessReceipt
--   • Regional paid-random-item compliance via PolicyService:GetPolicyInfoForPlayerAsync
--   • Weighted Pixel Mystery Crates with duplicate-car cash conversion & Server Flex broadcasts
--   • Studio-only zero-cost test purchase simulation for full local testing before publishing IDs

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local LeaderboardService = require(script.Parent:WaitForChild("LeaderboardService"))

local MonetizationData = GameConfig.MONETIZATION
local MonetizationService = {}

-- Regional compliance cache: true when Roblox policy restricts paid random items for that player
local paidRandomRestricted: { [number]: boolean } = {}

local function fireProfileUpdated(player: Player, toastMessage: string?, isError: boolean?)
	local evt = Remotes:FindFirstChild("ProfileUpdated") :: RemoteEvent?
	if evt then
		evt:FireClient(player, {
			Profile = ProfileService.GetSnapshot(player),
			Toast = toastMessage,
			IsError = isError == true,
		})
	end
end

local function trimReceipts(receipts: { [string]: number })
	local count = 0
	for _ in pairs(receipts) do
		count += 1
	end
	if count <= 100 then
		return
	end
	-- Remove oldest entries beyond 100
	local arr = {}
	for pid, ts in pairs(receipts) do
		table.insert(arr, { Id = pid, Ts = ts })
	end
	table.sort(arr, function(a, b)
		return a.Ts < b.Ts
	end)
	for i = 1, count - 80 do
		receipts[arr[i].Id] = nil
	end
end

local function grantProductReward(player: Player, productDef: any): (boolean, string)
	local profile = ProfileService.GetProfile(player)
	local reward = productDef.Reward or {}
	local msg = "Purchased " .. productDef.Name .. "!"

	if productDef.Key == "StarterPack" then
		profile.Monetization.StarterPackPurchased = true
	end
	if reward.UnlockSeasonPremium then
		profile.Season.PremiumUnlocked = true
		msg = "Apex Season Pass Premium Unlocked!"
	end
	if reward.Cash and reward.Cash > 0 then
		profile.Cash += reward.Cash
	end
	if reward.CrateKeys and reward.CrateKeys > 0 then
		profile.Monetization.CrateKeys = (profile.Monetization.CrateKeys or 0) + reward.CrateKeys
	end
	if reward.BoostCashMin and reward.BoostCashMin > 0 then
		local now = os.time()
		local cur = tonumber(profile.Monetization.ActiveBoosts.Cash2xUntil) or 0
		profile.Monetization.ActiveBoosts.Cash2xUntil = math.max(now, cur) + reward.BoostCashMin * 60
	end
	if reward.BoostRepMin and reward.BoostRepMin > 0 then
		local now = os.time()
		local cur = tonumber(profile.Monetization.ActiveBoosts.Rep2xUntil) or 0
		profile.Monetization.ActiveBoosts.Rep2xUntil = math.max(now, cur) + reward.BoostRepMin * 60
	end
	if reward.CarId then
		local granted = ProfileService.GrantCar(player, reward.CarId, true)
		local car = GameConfig.GetCarById(reward.CarId)
		if granted then
			msg = string.format("Starter Pack Unlocked! %s + $%d + Keys!", car.Name, reward.Cash or 0)
		else
			profile.Cash += 25000
			msg = string.format("Starter Pack Bonus! +$%d Cash & Keys!", (reward.Cash or 0) + 25000)
		end
	end

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	return true, msg
end

---------------------------------------------------------------------
-- PLAYER LIFECYCLE: GAMEPASS & POLICY SYNC
---------------------------------------------------------------------
function MonetizationService.OnPlayerAdded(player: Player)
	local profile = ProfileService.GetProfile(player)
	paidRandomRestricted[player.UserId] = false

	-- 1. Check PolicyService for Paid Random Items compliance
	task.spawn(function()
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok and type(info) == "table" and info.ArePaidRandomItemsRestricted == true then
			paidRandomRestricted[player.UserId] = true
		end
	end)

	-- 2. Sync Roblox Gamepass ownership
	task.spawn(function()
		local changed = false
		for _, gp in ipairs(MonetizationData.GAMEPASSES) do
			if gp.Id and gp.Id > 0 then
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gp.Id)
				end)
				if ok and owns == true and not profile.Monetization.OwnedPasses[gp.Key] then
					profile.Monetization.OwnedPasses[gp.Key] = true
					changed = true
				end
			end
		end
		if changed then
			ProfileService.MarkDirty(player)
			fireProfileUpdated(player, nil, false)
		end
	end)
end

function MonetizationService.OnPlayerRemoving(player: Player)
	paidRandomRestricted[player.UserId] = nil
end

function MonetizationService.IsPaidRandomRestricted(player: Player): boolean
	return paidRandomRestricted[player.UserId] == true
end

function MonetizationService.HasPass(profile: any, passKey: string): boolean
	return type(profile) == "table"
		and type(profile.Monetization) == "table"
		and type(profile.Monetization.OwnedPasses) == "table"
		and profile.Monetization.OwnedPasses[passKey] == true
end

function MonetizationService.IsCashBoostActive(profile: any): boolean
	return type(profile) == "table"
		and type(profile.Monetization) == "table"
		and type(profile.Monetization.ActiveBoosts) == "table"
		and (tonumber(profile.Monetization.ActiveBoosts.Cash2xUntil) or 0) > os.time()
end

function MonetizationService.IsStarterPackAvailable(profile: any): (boolean, number)
	if profile.Monetization.StarterPackPurchased then
		return false, 0
	end
	local firstJoin = tonumber(profile.Retention.FirstJoinUnix) or os.time()
	local expiresAt = firstJoin + MonetizationData.STARTER_PACK_DURATION_SEC
	local remaining = expiresAt - os.time()
	return remaining > 0, math.max(0, remaining)
end

function MonetizationService.GetState(player: Player): any
	local profile = ProfileService.GetProfile(player)
	local starterAvail, starterRem = MonetizationService.IsStarterPackAvailable(profile)
	local now = os.time()
	local cashBoostRem = math.max(0, (tonumber(profile.Monetization.ActiveBoosts.Cash2xUntil) or 0) - now)
	local repBoostRem = math.max(0, (tonumber(profile.Monetization.ActiveBoosts.Rep2xUntil) or 0) - now)

	return {
		IsStudio = RunService:IsStudio(),
		StudioTestEnabled = RunService:IsStudio() and MonetizationData.ALLOW_STUDIO_TEST_PURCHASES,
		PaidRandomRestricted = MonetizationService.IsPaidRandomRestricted(player),
		StarterPackAvailable = starterAvail,
		StarterPackRemainingSec = starterRem,
		CrateKeys = profile.Monetization.CrateKeys or 0,
		CratesOpened = profile.Monetization.CratesOpened or 0,
		OwnedPasses = ProfileService.DeepCopy(profile.Monetization.OwnedPasses),
		CashBoostRemainingSec = cashBoostRem,
		RepBoostRemainingSec = repBoostRem,
	}
end

---------------------------------------------------------------------
-- GAMEPASS LIVE PURCHASE HANDLER
---------------------------------------------------------------------
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamePassId, wasPurchased)
	if not wasPurchased then
		return
	end
	local gp = MonetizationData.FindGamepassById(gamePassId)
	if not gp then
		return
	end
	local profile = ProfileService.GetProfile(player)
	profile.Monetization.OwnedPasses[gp.Key] = true
	ProfileService.MarkDirty(player)
	ProfileService.SaveProfile(player)
	fireProfileUpdated(player, "Unlocked " .. gp.Name .. "!", false)
end)

---------------------------------------------------------------------
-- BULLETPROOF SERVER PROCESSRECEIPT (DEVELOPER PRODUCTS)
---------------------------------------------------------------------
MarketplaceService.ProcessReceipt = function(receiptInfo): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local productDef = MonetizationData.FindProductById(receiptInfo.ProductId)
	if not productDef then
		warn("[MonetizationService] Unknown ProductId in ProcessReceipt: " .. tostring(receiptInfo.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local profile = ProfileService.GetProfile(player)
	local receipts = profile.Monetization.ProcessedReceipts
	if receipts[receiptInfo.PurchaseId] then
		-- Already processed idempotently!
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local okGrant, msg = grantProductReward(player, productDef)
	if not okGrant then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	receipts[receiptInfo.PurchaseId] = os.time()
	trimReceipts(receipts)

	if ProfileService.HasDataStore() then
		local saved = ProfileService.SaveProfile(player)
		if not saved then
			-- Rollback receipt marker so Roblox safely retries until DataStore commits
			receipts[receiptInfo.PurchaseId] = nil
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
	end

	fireProfileUpdated(player, msg, false)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

---------------------------------------------------------------------
-- STUDIO-ONLY TEST PURCHASE SIMULATION (Never active in live games!)
---------------------------------------------------------------------
function MonetizationService.ProcessStudioTestPurchase(player: Player, kind: any, key: any): any
	local isAdmin = GameConfig.ADMIN.IsAdmin(player)
	if not isAdmin and not (RunService:IsStudio() and MonetizationData.ALLOW_STUDIO_TEST_PURCHASES) then
		return { Success = false, Message = "Studio test purchases are disabled in live servers." }
	end
	if type(kind) ~= "string" or type(key) ~= "string" then
		return { Success = false, Message = "Invalid test purchase request." }
	end

	local profile = ProfileService.GetProfile(player)
	if kind == "GAMEPASS" then
		local gp = MonetizationData.FindGamepassByKey(key)
		if not gp then
			return { Success = false, Message = "Unknown Gamepass." }
		end
		profile.Monetization.OwnedPasses[gp.Key] = true
		ProfileService.MarkDirty(player)
		return {
			Success = true,
			Message = "[STUDIO TEST] Unlocked " .. gp.Name .. "!",
			Profile = ProfileService.DeepCopy(profile),
			MonetizationState = MonetizationService.GetState(player),
		}
	elseif kind == "PRODUCT" then
		local prod = MonetizationData.FindProductByKey(key)
		if not prod then
			return { Success = false, Message = "Unknown Product." }
		end
		if prod.IsPaidRandom and MonetizationService.IsPaidRandomRestricted(player) then
			return { Success = false, Message = "Paid crates are unavailable in your region." }
		end
		if prod.Key == "StarterPack" and profile.Monetization.StarterPackPurchased then
			return { Success = false, Message = "Starter Pack already purchased!" }
		end
		if prod.Key == "SeasonPass_Premium" and profile.Season.PremiumUnlocked then
			return { Success = false, Message = "Season Pass Premium already unlocked!" }
		end
		local _, msg = grantProductReward(player, prod)
		return {
			Success = true,
			Message = "[STUDIO TEST] " .. msg,
			Profile = ProfileService.DeepCopy(profile),
			MonetizationState = MonetizationService.GetState(player),
		}
	end

	return { Success = false, Message = "Unsupported test purchase kind." }
end

---------------------------------------------------------------------
-- PIXEL MYSTERY CRATE OPENING (Transparent Weighted RNG)
---------------------------------------------------------------------
function MonetizationService.OpenCrate(player: Player): any
	local profile = ProfileService.GetProfile(player)
	local isAdmin = GameConfig.ADMIN.IsAdmin(player)
	if not isAdmin and (profile.Monetization.CrateKeys or 0) < 1 then
		return { Success = false, Message = "No Crate Keys! Win Tournaments, Contracts, or grab keys in the Store." }
	end

	if not isAdmin then
		profile.Monetization.CrateKeys -= 1
	end
	profile.Monetization.CratesOpened = (profile.Monetization.CratesOpened or 0) + 1

	local totalWeight = 0
	for _, item in ipairs(MonetizationData.CRATE_LOOT_TABLE) do
		totalWeight += item.ChancePct
	end
	local roll = math.random() * totalWeight
	local picked = MonetizationData.CRATE_LOOT_TABLE[1]
	local accum = 0
	for _, item in ipairs(MonetizationData.CRATE_LOOT_TABLE) do
		accum += item.ChancePct
		if roll <= accum then
			picked = item
			break
		end
	end

	local duplicateConverted = false
	local cashAwarded = picked.Cash or 0
	local carAwardedId: string? = nil

	if cashAwarded > 0 then
		profile.Cash += cashAwarded
	end
	if picked.BoostCashMin and picked.BoostCashMin > 0 then
		local now = os.time()
		local cur = tonumber(profile.Monetization.ActiveBoosts.Cash2xUntil) or 0
		profile.Monetization.ActiveBoosts.Cash2xUntil = math.max(now, cur) + picked.BoostCashMin * 60
	end
	if picked.CarId then
		local granted = ProfileService.GrantCar(player, picked.CarId, false)
		if granted then
			carAwardedId = picked.CarId
		else
			duplicateConverted = true
			local dupCash = picked.DuplicateCash or 50000
			cashAwarded += dupCash
			profile.Cash += dupCash
		end
	end

	if picked.AnnounceServer then
		local dName = if player.DisplayName ~= "" then player.DisplayName else player.Name
		LeaderboardService.BroadcastFlex(
			picked.Rarity .. " CRATE DROP!",
			string.format("%s just unboxed %s!", dName, picked.Name),
			picked.Color
		)
	end

	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	return {
		Success = true,
		Item = {
			Id = picked.Id,
			Rarity = picked.Rarity,
			Name = picked.Name,
			Color = picked.Color,
			CarId = carAwardedId,
			CashAwarded = cashAwarded,
			DuplicateConverted = duplicateConverted,
			BoostCashMin = picked.BoostCashMin or 0,
		},
		Profile = ProfileService.DeepCopy(profile),
		MonetizationState = MonetizationService.GetState(player),
	}
end

return MonetizationService
