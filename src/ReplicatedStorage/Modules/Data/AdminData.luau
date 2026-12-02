--!strict
-- Data/AdminData.luau
-- Server-authoritative Admin Account whitelist & Admin-Only exclusive car config.
-- Admins get all cars, parts, crates, passes, tracks, and tournaments free, plus the Admin-Only 911!

local AdminData = {}

-- Authorized Admin Roblox UserIds (never rely on usernames, which can change!)
AdminData.ADMIN_USER_IDS = {
	[2635555300] = true, -- @matthew_PRx
}

-- Optional: set GROUP_ID > 0 to also grant admin to high-ranking group members
AdminData.GROUP_ID = 0
AdminData.MIN_GROUP_RANK = 250

-- Admin-Only Exclusive Car ID (defined in CarsData.luau)
AdminData.ADMIN_CAR_ID = "porsche_911_admin"

function AdminData.IsAdminUserId(userId: number): boolean
	if AdminData.ADMIN_USER_IDS[userId] == true then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and game.CreatorId > 0 and userId == game.CreatorId then
		return true
	end
	return false
end

function AdminData.IsAdmin(player: Player?): boolean
	if not player then
		return false
	end
	if AdminData.IsAdminUserId(player.UserId) then
		return true
	end
	if AdminData.GROUP_ID > 0 then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(AdminData.GROUP_ID)
		end)
		if ok and tonumber(rank) and (tonumber(rank) :: number) >= AdminData.MIN_GROUP_RANK then
			return true
		end
	end
	return false
end

return AdminData
