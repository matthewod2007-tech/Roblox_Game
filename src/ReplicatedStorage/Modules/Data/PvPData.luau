--!strict
-- Data/PvPData.luau
-- Shared Online PvP configuration: ELO ranks, wager tiers, Quick Play matchmaking windows,
-- provisional ELO protection (first 10 matches), Quick Rematch timers, and ELO rating math.

local PvPData = {}

PvPData.WAGER_PRESETS = { 0, 500, 1500, 5000, 15000, 50000 }

PvPData.DISTANCES = { "ANY", "1/8 Mile", "1/4 Mile", "1/2 Mile" }

PvPData.CONFIG = {
	InitialRatingWindow = 120,
	RatingExpandPerSec = 25,
	InitialEloWindow = 260,
	EloExpandPerSec = 45,
	BotOfferDelaySec = 8,
	BurnoutDurationSec = 6.0,
	TreeLeadInSec = 0.65,
	TreeGreenOffsetSec = 2.65, -- Matches RaceHUD / PixelCarClient 3-amber + green cadence
	PostFirstFinishTimeoutSec = 14.0,
	MaxMatchDurationSec = 45.0,
	ChallengeExpireSec = 30,
	RematchOfferSec = 15,
	TelemetryRateHz = 20,
	MinELO = 100,
	DefaultELO = 1000,
	KFactor = 32,
	ProvisionalMatchCount = 10,
	ProvisionalKFactor = 64,
	ProvisionalMaxLoss = 10,
	ProvisionalVeteranEloCap = 1300,
	ProvisionalGuardDurationSec = 12,
	FriendMaxEloMatchesPerHour = 5,
}

PvPData.RANKS = {
	{ Id = "rookie", Name = "STREET ROOKIE", MinELO = 0, Color = { 168, 182, 206 } },
	{ Id = "contender", Name = "ASPHALT CONTENDER", MinELO = 1000, Color = { 96, 212, 255 } },
	{ Id = "challenger", Name = "NITRO CHALLENGER", MinELO = 1150, Color = { 82, 242, 154 } },
	{ Id = "specialist", Name = "STRIP SPECIALIST", MinELO = 1300, Color = { 255, 212, 68 } },
	{ Id = "promod", Name = "PRO MOD ACE", MinELO = 1500, Color = { 255, 142, 58 } },
	{ Id = "apex", Name = "APEX LEGEND", MinELO = 1700, Color = { 236, 86, 218 } },
	{ Id = "king", Name = "DRAG KING", MinELO = 1900, Color = { 255, 72, 86 } },
}

function PvPData.IsValidWager(amount: number): boolean
	for _, w in ipairs(PvPData.WAGER_PRESETS) do
		if w == amount then
			return true
		end
	end
	return false
end

function PvPData.GetRankForELO(elo: number): { Id: string, Name: string, MinELO: number, NextELO: number?, Color: { number } }
	local safeElo = math.max(0, math.floor(elo or PvPData.CONFIG.DefaultELO))
	local current = PvPData.RANKS[1]
	local nextMin: number? = nil
	for i, r in ipairs(PvPData.RANKS) do
		if safeElo >= r.MinELO then
			current = r
			nextMin = if PvPData.RANKS[i + 1] then PvPData.RANKS[i + 1].MinELO else nil
		else
			break
		end
	end
	return {
		Id = current.Id,
		Name = current.Name,
		MinELO = current.MinELO,
		NextELO = nextMin,
		Color = current.Color,
	}
end

-- Returns (winnerDelta, loserDelta) where loserDelta is negative (or 0 on draw).
-- Provisional players (first 10 matches) use higher K-factor (K=64) and capped max ELO loss (-10).
function PvPData.ComputeEloDelta(
	winnerElo: number,
	loserElo: number,
	isDraw: boolean?,
	winnerProvisional: boolean?,
	loserProvisional: boolean?
): (number, number)
	local wElo = math.max(PvPData.CONFIG.MinELO, winnerElo or PvPData.CONFIG.DefaultELO)
	local lElo = math.max(PvPData.CONFIG.MinELO, loserElo or PvPData.CONFIG.DefaultELO)
	local expectedW = 1 / (1 + 10 ^ ((lElo - wElo) / 400))
	local expectedL = 1 - expectedW
	local kW = if winnerProvisional then PvPData.CONFIG.ProvisionalKFactor else PvPData.CONFIG.KFactor
	local kL = if loserProvisional then PvPData.CONFIG.ProvisionalKFactor else PvPData.CONFIG.KFactor

	if isDraw then
		local deltaW = math.floor(kW * (0.5 - expectedW) + 0.5)
		local deltaL = math.floor(kL * (0.5 - expectedL) + 0.5)
		if winnerProvisional and deltaW < -PvPData.CONFIG.ProvisionalMaxLoss then
			deltaW = -PvPData.CONFIG.ProvisionalMaxLoss
		end
		if loserProvisional and deltaL < -PvPData.CONFIG.ProvisionalMaxLoss then
			deltaL = -PvPData.CONFIG.ProvisionalMaxLoss
		end
		return deltaW, deltaL
	end

	local gain = math.max(8, math.floor(kW * (1 - expectedW) + 0.5))
	local rawLoss = math.max(6, math.floor(kL * expectedL + 0.5))
	local cappedLoss = if loserProvisional then math.min(rawLoss, PvPData.CONFIG.ProvisionalMaxLoss) else rawLoss
	return gain, -cappedLoss
end

-- Estimates queue wait time in seconds based on live server & queue population
function PvPData.EstimateWaitSec(onlineCount: number, queueCount: number, elapsedSec: number?): number
	if onlineCount <= 1 then
		return 0 -- Solo server -> Practice Rival immediately available
	end
	if queueCount >= 2 then
		return math.max(2, 6 - math.min(4, math.floor(elapsedSec or 0)))
	end
	local base = if onlineCount >= 8 then 10 elseif onlineCount >= 4 then 15 else 22
	return math.max(4, base - math.floor((elapsedSec or 0) * 0.5))
end

return PvPData
