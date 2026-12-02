--!strict
-- TournamentService.luau
-- Server-authoritative 8-Car Bracket Tournament manager (Quarterfinals -> Semifinals -> Finals),
-- entry fee deduction, AI-vs-AI heat simulation, Prize Pool payouts, and Bonus Reward Crates.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local TournamentService = {}

local activeBrackets: { [number]: any } = {}

local function makeEntrantFromOpponent(opp: any, seed: number): any
	return {
		Seed = seed,
		IsPlayer = false,
		OpponentId = opp.Id,
		Name = opp.Name,
		Crew = opp.Crew or "",
		CarId = opp.CarId,
		Rating = opp.Rating or 150,
		TargetQuarterET = opp.TargetQuarterET or 12.0,
	}
end

-- Selects 7 distinct AI opponents for an 8-car bracket centered around the tournament's league
local function buildOpponentField(leagueId: string): { any }
	local leagueOpps = GameConfig.GetOpponentsByLeague(leagueId)
	local picked: { any } = {}
	local usedIds: { [string]: boolean } = {}

	for _, opp in ipairs(leagueOpps) do
		table.insert(picked, opp)
		usedIds[opp.Id] = true
	end

	-- Find average rating of league to pull 2 closest wildcard entrants from neighboring leagues
	local avgRating = 200
	if #picked > 0 then
		local sum = 0
		for _, o in ipairs(picked) do
			sum += (o.Rating or 200)
		end
		avgRating = sum / #picked
	end

	local wildcards = {}
	for _, opp in ipairs(GameConfig.OPPONENTS) do
		if not usedIds[opp.Id] then
			table.insert(wildcards, opp)
		end
	end
	table.sort(wildcards, function(a, b)
		return math.abs((a.Rating or 200) - avgRating) < math.abs((b.Rating or 200) - avgRating)
	end)

	for _, w in ipairs(wildcards) do
		if #picked >= 7 then
			break
		end
		table.insert(picked, w)
		usedIds[w.Id] = true
	end

	-- Sort ascending by difficulty (lowest rating = easiest QF seed 8, highest = Finals boss seed 2!)
	table.sort(picked, function(a, b)
		return (a.Rating or 150) < (b.Rating or 150)
	end)

	return picked
end

local function simAIHeat(a: any, b: any, track: any, distanceName: string): (any, number, number)
	local etA = CarPhysics.ComputeOpponentTargetET(a.TargetQuarterET or 12.0, distanceName, track) + (math.random() - 0.5) * 0.28
	local etB = CarPhysics.ComputeOpponentTargetET(b.TargetQuarterET or 12.0, distanceName, track) + (math.random() - 0.5) * 0.28
	etA = math.floor(math.max(2.0, etA) * 1000 + 0.5) / 1000
	etB = math.floor(math.max(2.0, etB) * 1000 + 0.5) / 1000
	if etA <= etB then
		return a, etA, etB
	else
		return b, etA, etB
	end
end

function TournamentService.GetState(player: Player): any?
	local b = activeBrackets[player.UserId]
	if not b then
		return nil
	end
	return ProfileService.DeepCopy(b)
end

function TournamentService.ClearPlayer(player: Player)
	activeBrackets[player.UserId] = nil
end

function TournamentService.AbandonTournament(player: Player)
	activeBrackets[player.UserId] = nil
	return {
		Success = true,
		Message = "Left tournament bracket.",
		Tournament = nil,
	}
end

function TournamentService.StartTournament(player: Player, tournamentId: any)
	if type(tournamentId) ~= "string" then
		return { Success = false, Message = "Invalid tournament." }
	end

	local tourney = GameConfig.FindTournamentById(tournamentId)
	if not tourney then
		return { Success = false, Message = "Tournament not found." }
	end

	local existing = activeBrackets[player.UserId]
	if existing and existing.Status == "ACTIVE" then
		return {
			Success = false,
			Message = "Finish or abandon your active bracket first!",
			Tournament = ProfileService.DeepCopy(existing),
		}
	end

	local profile = ProfileService.GetProfile(player)
	local isAdmin = GameConfig.ADMIN.IsAdmin(player)
	local entryFee = if isAdmin then 0 else tourney.EntryFee
	if profile.Cash < entryFee then
		return { Success = false, Message = string.format("Need $%d entry fee!", entryFee) }
	end

	profile.Cash -= entryFee
	ProfileService.MarkDirty(player)
	ProfileService.UpdateLeaderstats(player, profile)
	ProfileService.SaveProfile(player)

	local stats = CarPhysics.ComputeStats(profile)
	local playerEntrant = {
		Seed = 1,
		IsPlayer = true,
		OpponentId = nil,
		Name = player.DisplayName,
		Crew = "PLAYER",
		CarId = profile.SelectedCar,
		Rating = stats.Rating,
		TargetQuarterET = CarPhysics.EstimateTypicalQuarterET(stats),
	}

	-- picked[1] is easiest (Seed 8), picked[7] is hardest (Seed 2)
	local field = buildOpponentField(tourney.LeagueId)
	local seed8 = makeEntrantFromOpponent(field[1], 8)
	local seed7 = makeEntrantFromOpponent(field[2], 7)
	local seed6 = makeEntrantFromOpponent(field[3], 6)
	local seed5 = makeEntrantFromOpponent(field[4], 5)
	local seed4 = makeEntrantFromOpponent(field[5], 4)
	local seed3 = makeEntrantFromOpponent(field[6], 3)
	local seed2 = makeEntrantFromOpponent(field[7], 2)

	local bracket = {
		TournamentId = tourney.Id,
		Name = tourney.Name,
		LeagueId = tourney.LeagueId,
		TrackId = tourney.TrackId,
		DistanceName = tourney.DistanceName,
		EntryFee = tourney.EntryFee,
		HeatReward = tourney.HeatReward,
		PrizePool = tourney.PrizePool,
		CrateName = tourney.CrateName,
		CrateCashRange = tourney.CrateCashRange,
		CurrentRound = 1, -- 1 = Quarterfinals, 2 = Semifinals, 3 = Finals
		Status = "ACTIVE",
		Rounds = {
			[1] = {
				{ A = playerEntrant, B = seed8, Winner = nil, A_ET = nil, B_ET = nil, IsPlayerHeat = true },
				{ A = seed4, B = seed5, Winner = nil, A_ET = nil, B_ET = nil, IsPlayerHeat = false },
				{ A = seed2, B = seed7, Winner = nil, A_ET = nil, B_ET = nil, IsPlayerHeat = false },
				{ A = seed3, B = seed6, Winner = nil, A_ET = nil, B_ET = nil, IsPlayerHeat = false },
			},
			[2] = {
				{ A = nil, B = nil, Winner = nil, A_ET = nil, B_ET = nil, IsPlayerHeat = true },
				{ A = nil, B = nil, Winner = nil, A_ET = nil, B_ET = nil, IsPlayerHeat = false },
			},
			[3] = {
				{ A = nil, B = nil, Winner = nil, A_ET = nil, B_ET = nil, IsPlayerHeat = true },
			},
		},
		Champion = nil,
		CrateReward = nil,
	}

	activeBrackets[player.UserId] = bracket

	return {
		Success = true,
		Message = "Entered " .. tourney.Name .. "!",
		Tournament = ProfileService.DeepCopy(bracket),
		Profile = ProfileService.DeepCopy(profile),
	}
end

function TournamentService.GetCurrentPlayerHeat(player: Player): (any?, any?)
	local b = activeBrackets[player.UserId]
	if not b or b.Status ~= "ACTIVE" then
		return nil, nil
	end
	local roundList = b.Rounds[b.CurrentRound]
	if not roundList then
		return nil, b
	end
	for _, heat in ipairs(roundList) do
		if heat.IsPlayerHeat then
			return heat, b
		end
	end
	return nil, b
end

-- Records the player's heat outcome, advances the bracket, rolls prize pool + bonus crate on Finals victory!
function TournamentService.RecordHeatResult(
	player: Player,
	won: boolean,
	playerET: number,
	oppET: number
): any?
	local b = activeBrackets[player.UserId]
	if not b or b.Status ~= "ACTIVE" then
		return nil
	end

	local roundIdx = b.CurrentRound
	local roundList = b.Rounds[roundIdx]
	local track = GameConfig.GetTrackById(b.TrackId)
	local profile = ProfileService.GetProfile(player)

	-- 1. Resolve every heat in the current round
	for _, heat in ipairs(roundList) do
		if heat.IsPlayerHeat then
			heat.A_ET = math.floor(playerET * 1000 + 0.5) / 1000
			heat.B_ET = math.floor(oppET * 1000 + 0.5) / 1000
			heat.Winner = if won then heat.A else heat.B
		else
			if heat.A and heat.B then
				local w, etA, etB = simAIHeat(heat.A, heat.B, track, b.DistanceName)
				heat.A_ET = etA
				heat.B_ET = etB
				heat.Winner = w
			end
		end
	end

	-- 2. Populate next round slots
	if roundIdx == 1 then
		b.Rounds[2][1].A = b.Rounds[1][1].Winner
		b.Rounds[2][1].B = b.Rounds[1][2].Winner
		b.Rounds[2][2].A = b.Rounds[1][3].Winner
		b.Rounds[2][2].B = b.Rounds[1][4].Winner
	elseif roundIdx == 2 then
		b.Rounds[3][1].A = b.Rounds[2][1].Winner
		b.Rounds[3][1].B = b.Rounds[2][2].Winner
	end

	local roundNames = { "QUARTERFINALS", "SEMIFINALS", "FINALS" }
	local roundLabel = roundNames[roundIdx] or "HEAT"

	-- 3. Handle victory vs elimination
	local bonusPrize = 0
	local crateReward: any = nil
	local statusMessage = ""

	if won then
		if roundIdx < 3 then
			b.CurrentRound = roundIdx + 1
			bonusPrize = b.HeatReward
			local nextLabel = roundNames[b.CurrentRound] or "NEXT ROUND"
			statusMessage = string.format("%s WIN! ADVANCING TO %s!", roundLabel, nextLabel)
		else
			-- CHAMPIONSHIP VICTORY!
			b.Status = "WON"
			b.CurrentRound = 4
			b.Champion = b.Rounds[3][1].Winner
			bonusPrize = b.PrizePool

			-- Roll Bonus Reward Crate!
			local cMin = (b.CrateCashRange and b.CrateCashRange[1]) or 2500
			local cMax = (b.CrateCashRange and b.CrateCashRange[2]) or 6000
			local isJackpot = math.random() < 0.18
			local rawCrate = math.random(cMin, cMax)
			if isJackpot then
				rawCrate = math.floor(rawCrate * 1.5)
			end
			local crateCash = math.floor(rawCrate / 250 + 0.5) * 250
			crateReward = {
				CrateName = b.CrateName or "Champion Crate",
				BonusCash = crateCash,
				IsJackpot = isJackpot,
				Label = string.format(
					"%s%s (+$%d)",
					if isJackpot then "JACKPOT " else "",
					b.CrateName or "Champion Crate",
					crateCash
				),
			}
			b.CrateReward = crateReward
			bonusPrize += crateCash
			profile.Stats.TournamentsWon = (profile.Stats.TournamentsWon or 0) + 1
			if profile.Monetization then
				profile.Monetization.CrateKeys = (profile.Monetization.CrateKeys or 0) + 1
				crateReward.BonusKey = 1
				crateReward.Label = crateReward.Label .. " + 1x KEY!"
			end
			statusMessage = string.format("TOURNAMENT CHAMPION! WON %s!", b.Name)
		end
	else
		b.Status = "ELIMINATED"
		bonusPrize = math.floor(b.HeatReward * 0.30)
		statusMessage = string.format("ELIMINATED IN %s", roundLabel)

		-- Finish simulating remaining AI rounds so player sees the final bracket champion
		for r = roundIdx + 1, 3 do
			local rHeats = b.Rounds[r]
			for _, h in ipairs(rHeats) do
				if h.A and h.B and not h.Winner then
					local w, etA, etB = simAIHeat(h.A, h.B, track, b.DistanceName)
					h.A_ET = etA
					h.B_ET = etB
					h.Winner = w
				end
			end
			if r == 2 then
				b.Rounds[3][1].A = b.Rounds[2][1].Winner
				b.Rounds[3][1].B = b.Rounds[2][2].Winner
			end
		end
		b.Champion = b.Rounds[3][1].Winner
	end

	return {
		RoundLabel = roundLabel,
		Status = b.Status,
		StatusMessage = statusMessage,
		TournamentPayout = bonusPrize,
		CrateReward = crateReward,
		Tournament = ProfileService.DeepCopy(b),
	}
end

return TournamentService
