--!strict
-- LeaderboardService.luau
-- Global OrderedDataStore leaderboards (Fastest 1/4 Mile ET, Top Trap MPH, Career Wins)
-- with graceful local Studio fallback, 60s caching, and Server Flex broadcast announcements.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ServerAnnouncement = Remotes:FindFirstChild("ServerAnnouncement") :: RemoteEvent?

local LeaderboardService = {}

local etStore: OrderedDataStore? = nil
local mphStore: OrderedDataStore? = nil
local winsStore: OrderedDataStore? = nil
local pvpEloStore: OrderedDataStore? = nil

do
	pcall(function()
		etStore = DataStoreService:GetOrderedDataStore("PDR_BestQuarterET_v1")
		mphStore = DataStoreService:GetOrderedDataStore("PDR_BestTrapMPH_v1")
		winsStore = DataStoreService:GetOrderedDataStore("PDR_CareerWins_v1")
		pvpEloStore = DataStoreService:GetOrderedDataStore("PDR_PvpELO_v1")
	end)
end

-- In-memory fallback / live server cache (works cleanly in local Studio without API access)
local localET: { [number]: { Name: string, Value: number } } = {}
local localMPH: { [number]: { Name: string, Value: number } } = {}
local localWins: { [number]: { Name: string, Value: number } } = {}
local localPvpELO: { [number]: { Name: string, Value: number } } = {}

local nameCache: { [number]: string } = {}
local lastFetchUnix = 0
local cachedBoards: any = nil

local function resolveUserName(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		nameCache[userId] = p.DisplayName ~= "" and p.DisplayName or p.Name
		return nameCache[userId]
	end
	local ok, n = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(n) == "string" and n ~= "" then
		nameCache[userId] = n
		return n
	end
	return "Racer #" .. tostring(userId)
end

function LeaderboardService.BroadcastFlex(title: string, detail: string, accentRGB: { number }?)
	local evt = ServerAnnouncement or (Remotes:FindFirstChild("ServerAnnouncement") :: RemoteEvent?)
	if evt then
		ServerAnnouncement = evt
		evt:FireAllClients({
			Title = title,
			Detail = detail,
			Accent = accentRGB or { 255, 205, 55 },
		})
	end
end

function LeaderboardService.SubmitRun(player: Player, bestQuarterET: number, bestTrapMPH: number, wins: number, isNewRecord: boolean)
	local uid = player.UserId
	local dName = if player.DisplayName ~= "" then player.DisplayName else player.Name
	nameCache[uid] = dName

	if bestQuarterET > 1.0 and bestQuarterET < 60.0 then
		local etMs = math.floor(bestQuarterET * 1000 + 0.5)
		local prev = localET[uid]
		if not prev or etMs < prev.Value then
			localET[uid] = { Name = dName, Value = etMs }
		end
		if etStore then
			task.spawn(function()
				pcall(function()
					etStore:UpdateAsync(tostring(uid), function(old)
						local oldNum = tonumber(old)
						if not oldNum or etMs < oldNum then
							return etMs
						end
						return nil
					end)
				end)
			end)
		end
		if isNewRecord and bestQuarterET <= 10.5 then
			LeaderboardService.BroadcastFlex(
				"NEW STRIP RECORD!",
				string.format("%s just ran a %.3fs 1/4 Mile!", dName, bestQuarterET),
				{ 72, 238, 155 }
			)
		end
	end

	if bestTrapMPH > 30 then
		local mphInt = math.floor(bestTrapMPH * 10 + 0.5)
		local prev = localMPH[uid]
		if not prev or mphInt > prev.Value then
			localMPH[uid] = { Name = dName, Value = mphInt }
		end
		if mphStore then
			task.spawn(function()
				pcall(function()
					mphStore:UpdateAsync(tostring(uid), function(old)
						local oldNum = tonumber(old)
						if not oldNum or mphInt > oldNum then
							return mphInt
						end
						return nil
					end)
				end)
			end)
		end
	end

	if wins > 0 then
		local wInt = math.floor(wins)
		localWins[uid] = { Name = dName, Value = wInt }
		if winsStore then
			task.spawn(function()
				pcall(function()
					winsStore:SetAsync(tostring(uid), wInt)
				end)
			end)
		end
	end
end

function LeaderboardService.SubmitPvpElo(player: Player, elo: number)
	local uid = player.UserId
	local dName = if player.DisplayName ~= "" then player.DisplayName else player.Name
	nameCache[uid] = dName
	local safeElo = math.max(100, math.floor(elo or 1000))
	localPvpELO[uid] = { Name = dName, Value = safeElo }
	if pvpEloStore then
		task.spawn(function()
			pcall(function()
				pvpEloStore:SetAsync(tostring(uid), safeElo)
			end)
		end)
	end
end

local function fetchStoreRows(store: OrderedDataStore?, ascending: boolean, fallbackMap: { [number]: { Name: string, Value: number } }): { any }
	local rows = {}
	local fetched = false
	if store then
		local ok, pages = pcall(function()
			return store:GetSortedAsync(ascending, 25)
		end)
		if ok and pages then
			local okPage, entries = pcall(function()
				return pages:GetCurrentPage()
			end)
			if okPage and type(entries) == "table" and #entries > 0 then
				fetched = true
				for rank, entry in ipairs(entries) do
					local uid = tonumber(entry.key) or 0
					table.insert(rows, {
						Rank = rank,
						UserId = uid,
						Name = resolveUserName(uid),
						Value = tonumber(entry.value) or 0,
					})
				end
			end
		end
	end

	if not fetched then
		-- Merge local server players + fallback map so Studio & fresh servers show live rankings immediately
		local list = {}
		for uid, rec in pairs(fallbackMap) do
			table.insert(list, { UserId = uid, Name = rec.Name, Value = rec.Value })
		end
		table.sort(list, function(a, b)
			if ascending then
				return a.Value < b.Value
			end
			return a.Value > b.Value
		end)
		for i = 1, math.min(25, #list) do
			table.insert(rows, {
				Rank = i,
				UserId = list[i].UserId,
				Name = list[i].Name,
				Value = list[i].Value,
			})
		end
	end

	return rows
end

function LeaderboardService.GetBoards(player: Player): any
	local now = os.time()
	if not cachedBoards or (now - lastFetchUnix) >= 45 then
		cachedBoards = {
			QuarterET = fetchStoreRows(etStore, true, localET),
			TrapMPH = fetchStoreRows(mphStore, false, localMPH),
			Wins = fetchStoreRows(winsStore, false, localWins),
			PvpELO = fetchStoreRows(pvpEloStore, false, localPvpELO),
			UpdatedAt = now,
		}
		lastFetchUnix = now
	end
	return {
		Success = true,
		Boards = cachedBoards,
		LocalUserId = player.UserId,
	}
end

return LeaderboardService
