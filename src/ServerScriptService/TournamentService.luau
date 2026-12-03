--!strict
-- TournamentService.luau
-- Server-authoritative 8-Car Double-Elimination Bracket Tournament manager
-- (Dynamic 1-8 Seeding, Winners Bracket, Losers Bracket, Grand Finals + Bracket Reset,
--  Prize Pool payouts, Bonus Reward Crates, and Last-3 Finals Telemetry Replays).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local SchemaV4 = require(Modules:WaitForChild("Data"):WaitForChild("SchemaV4"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local TournamentService = {}

local activeBrackets: { [number]: any } = {}

local MAX_REPLAY_SAMPLES = 180

local function round2(v: number): number
	return math.floor(v * 100 + 0.5) / 100
end

local function round3(v: number): number
	return math.floor(v * 1000 + 0.5) / 1000
end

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
		SeedET = opp.TargetQuarterET or 12.0,
	}
end

local function makeHeat(id: string, side: string, label: string, a: any?, b: any?): any
	return {
		Id = id,
		Side = side,
		Label = label,
		A = a,
		B = b,
		Winner = nil,
		Loser = nil,
		A_ET = nil,
		B_ET = nil,
		IsPlayerHeat = (a ~= nil and a.IsPlayer == true) or (b ~= nil and b.IsPlayer == true),
	}
end

local function updateHeatPlayerFlag(heat: any)
	heat.IsPlayerHeat = (heat.A ~= nil and heat.A.IsPlayer == true) or (heat.B ~= nil and heat.B.IsPlayer == true)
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

	return picked
end

local function simAIHeat(a: any, b: any, track: any, distanceName: string): (any, any, number, number)
	local etA = CarPhysics.ComputeOpponentTargetET(a.TargetQuarterET or 12.0, distanceName, track) + (math.random() - 0.5) * 0.28
	local etB = CarPhysics.ComputeOpponentTargetET(b.TargetQuarterET or 12.0, distanceName, track) + (math.random() - 0.5) * 0.28
	etA = round3(math.max(2.0, etA))
	etB = round3(math.max(2.0, etB))
	if etA <= etB then
		return a, b, etA, etB
	else
		return b, a, etA, etB
	end
end

-- Returns an ordered list of all heat groups in topological progression order
local function getStageOrder(b: any): { { Key: string, Side: string, Label: string, Heats: { any } } }
	return {
		{ Key = "W1", Side = "WINNERS", Label = "WINNERS QF", Heats = b.Winners[1] },
		{ Key = "W2", Side = "WINNERS", Label = "WINNERS SF", Heats = b.Winners[2] },
		{ Key = "L1", Side = "LOSERS", Label = "LOSERS R1", Heats = b.Losers[1] },
		{ Key = "L2", Side = "LOSERS", Label = "LOSERS R2", Heats = b.Losers[2] },
		{ Key = "W3", Side = "WINNERS", Label = "WINNERS FINALS", Heats = b.Winners[3] },
		{ Key = "L3", Side = "LOSERS", Label = "LOSERS SF", Heats = b.Losers[3] },
		{ Key = "L4", Side = "LOSERS", Label = "LOSERS FINALS", Heats = b.Losers[4] },
		{ Key = "GF1", Side = "GRAND_FINALS", Label = "GRAND FINALS", Heats = { b.GrandFinals[1] } },
		{ Key = "GFReset", Side = "GRAND_FINALS", Label = "GRAND FINALS RESET", Heats = { b.GrandFinals[2] } },
	}
end

-- Propagates decided heat winners/losers into all downstream bracket slots
local function propagateBracket(b: any)
	local W1, W2, W3 = b.Winners[1], b.Winners[2], b.Winners[3]
	local L1, L2, L3, L4 = b.Losers[1], b.Losers[2], b.Losers[3], b.Losers[4]
	local GF1, GFReset = b.GrandFinals[1], b.GrandFinals[2]

	-- W1 -> W2 & L1
	if W1[1].Winner then W2[1].A = W1[1].Winner end
	if W1[2].Winner then W2[1].B = W1[2].Winner end
	if W1[3].Winner then W2[2].A = W1[3].Winner end
	if W1[4].Winner then W2[2].B = W1[4].Winner end

	if W1[1].Loser then L1[1].A = W1[1].Loser end
	if W1[2].Loser then L1[1].B = W1[2].Loser end
	if W1[3].Loser then L1[2].A = W1[3].Loser end
	if W1[4].Loser then L1[2].B = W1[4].Loser end

	-- W2 -> W3 & L2 (crossed to avoid immediate rematches)
	if W2[1].Winner then W3[1].A = W2[1].Winner end
	if W2[2].Winner then W3[1].B = W2[2].Winner end

	if L1[1].Winner then L2[1].A = L1[1].Winner end
	if W2[2].Loser then L2[1].B = W2[2].Loser end

	if L1[2].Winner then L2[2].A = L1[2].Winner end
	if W2[1].Loser then L2[2].B = W2[1].Loser end

	-- L2 -> L3
	if L2[1].Winner then L3[1].A = L2[1].Winner end
	if L2[2].Winner then L3[1].B = L2[2].Winner end

	-- L3 & W3 -> L4 & GF1
	if L3[1].Winner then L4[1].A = L3[1].Winner end
	if W3[1].Loser then L4[1].B = W3[1].Loser end

	if W3[1].Winner then GF1.A = W3[1].Winner end
	if L4[1].Winner then GF1.B = L4[1].Winner end

	-- GF1 -> Champion or Bracket Reset (GFReset)
	if GF1.Winner and GF1.A and GF1.B then
		-- GF1.A is the Winners Champion (0 losses entering GF1); GF1.B is the Losers Champion (1 loss)
		if GF1.Winner == GF1.A then
			b.Champion = GF1.A
			b.BracketReset = false
		else
			-- Losers Champion beat Winners Champion -> both now have 1 loss -> Bracket Reset!
			b.BracketReset = true
			GFReset.Active = true
			GFReset.A = GF1.A
			GFReset.B = GF1.B
			if GFReset.Winner then
				b.Champion = GFReset.Winner
			end
		end
	end

	-- Refresh IsPlayerHeat flags across every heat
	for _, stage in ipairs(getStageOrder(b)) do
		for _, h in ipairs(stage.Heats) do
			updateHeatPlayerFlag(h)
		end
	end
end

local function findNextReadyPlayerHeat(b: any): (any?, string?, string?, string?)
	for _, stage in ipairs(getStageOrder(b)) do
		if stage.Key == "GFReset" and not b.BracketReset then
			continue
		end
		for _, h in ipairs(stage.Heats) do
			if not h.Winner and h.IsPlayerHeat and h.A and h.B then
				return h, stage.Key, stage.Side, stage.Label
			end
		end
	end
	return nil, nil, nil, nil
end

local function refreshActivePlayerPointer(b: any)
	local heat, stageKey, side, label = findNextReadyPlayerHeat(b)
	if heat and stageKey and side and label then
		b.ActiveStageKey = stageKey
		b.ActiveBracketSide = side
		b.ActiveStageLabel = label
		local playerSide = if heat.A and heat.A.IsPlayer then heat.A else heat.B
		local oppSide = if heat.A and heat.A.IsPlayer then heat.B else heat.A
		b.ActivePlayerHeat = {
			HeatId = heat.Id,
			StageKey = stageKey,
			Side = side,
			Label = label,
			Player = playerSide,
			Opponent = oppSide,
		}
		-- Legacy numeric round indicator for any older consumers
		if stageKey == "W1" then
			b.CurrentRound = 1
		elseif stageKey == "W2" or stageKey == "L1" or stageKey == "L2" then
			b.CurrentRound = 2
		else
			b.CurrentRound = 3
		end
	else
		b.ActivePlayerHeat = nil
	end
end

-- Simulates AI-only ready heats until either the player has a ready heat or the whole bracket finishes
local function advanceAIUntilPlayerReady(b: any, track: any, simAllToFinish: boolean)
	for _ = 1, 20 do
		propagateBracket(b)
		if b.Champion then
			break
		end
		if not simAllToFinish then
			local readyPlayerHeat = findNextReadyPlayerHeat(b)
			if readyPlayerHeat then
				break
			end
		end

		local progressed = false
		for _, stage in ipairs(getStageOrder(b)) do
			if stage.Key == "GFReset" and not b.BracketReset then
				continue
			end
			for _, h in ipairs(stage.Heats) do
				if not h.Winner and h.A and h.B then
					if simAllToFinish or not h.IsPlayerHeat then
						local w, l, etA, etB = simAIHeat(h.A, h.B, track, b.DistanceName)
						h.Winner = w
						h.Loser = l
						h.A_ET = etA
						h.B_ET = etB
						progressed = true
					end
				end
			end
			if progressed then
				propagateBracket(b)
				if not simAllToFinish and findNextReadyPlayerHeat(b) then
					break
				end
			end
		end
		if not progressed then
			break
		end
	end
	propagateBracket(b)
	refreshActivePlayerPointer(b)
end

local function sanitizeReplaySamples(rawSamples: any): { any }
	local out: { any } = {}
	if type(rawSamples) ~= "table" then
		return out
	end
	local count = math.min(#rawSamples, MAX_REPLAY_SAMPLES)
	for i = 1, count do
		local s = rawSamples[i]
		if type(s) == "table" then
			local t = tonumber(s.t) or 0
			local pd = tonumber(s.pd) or 0
			local od = tonumber(s.od) or 0
			local pm = tonumber(s.pm) or 0
			local om = tonumber(s.om) or 0
			local pg = math.clamp(math.floor(tonumber(s.pg) or 1), 1, 6)
			local pn = if s.pn == 1 or s.pn == true then 1 else 0
			table.insert(out, {
				t = round2(math.clamp(t, 0, 60)),
				pd = round2(math.clamp(pd, 0, 6000)),
				od = round2(math.clamp(od, 0, 6000)),
				pm = math.floor(math.clamp(pm, 0, 500) + 0.5),
				om = math.floor(math.clamp(om, 0, 500) + 0.5),
				pg = pg,
				pn = pn,
			})
		end
	end
	return out
end

local function storeFinalsReplay(
	player: Player,
	profile: any,
	b: any,
	stageLabel: string,
	playerEntrant: any,
	oppEntrant: any,
	won: boolean,
	playerET: number,
	oppET: number,
	rawSamples: any
): any
	local samples = sanitizeReplaySamples(rawSamples)
	-- If client sent empty samples (e.g. instant foul), synthesize minimal 2-point summary
	if #samples == 0 then
		local distFt = GameConfig.TRACK.DISTANCES[b.DistanceName] or 1320
		samples = {
			{ t = 0, pd = 0, od = 0, pm = 0, om = 0, pg = 1, pn = 0 },
			{
				t = round2(math.clamp(math.min(playerET, oppET), 0.5, 25)),
				pd = if playerET < 90 then distFt else 10,
				od = distFt,
				pm = 120,
				om = 120,
				pg = 5,
				pn = 0,
			},
		}
	end

	local replayEntry = {
		Id = string.format("%s_%d", tostring(b.TournamentId), os.time()),
		TournamentId = b.TournamentId,
		TournamentName = b.Name,
		StageLabel = stageLabel,
		TrackId = b.TrackId,
		DistanceName = b.DistanceName,
		PlayerCarId = playerEntrant.CarId,
		PlayerName = playerEntrant.Name,
		PlayerSeed = playerEntrant.Seed or b.PlayerSeed or 1,
		OpponentCarId = oppEntrant.CarId,
		OpponentName = oppEntrant.Name,
		OpponentSeed = oppEntrant.Seed or 2,
		PlayerET = round3(playerET),
		OpponentET = round3(oppET),
		Won = won,
		SavedAt = os.time(),
		Samples = samples,
	}

	if type(profile.TournamentReplays) ~= "table" then
		profile.TournamentReplays = {}
	end
	table.insert(profile.TournamentReplays, 1, replayEntry)
	while #profile.TournamentReplays > SchemaV4.MAX_TOURNAMENT_REPLAYS do
		table.remove(profile.TournamentReplays)
	end
	ProfileService.MarkDirty(player)
	return replayEntry
end

function TournamentService.GetState(player: Player): any?
	local b = activeBrackets[player.UserId]
	if not b then
		return nil
	end
	return ProfileService.DeepCopy(b)
end

function TournamentService.GetReplays(player: Player): { any }
	local profile = ProfileService.GetProfile(player)
	if not profile or type(profile.TournamentReplays) ~= "table" then
		return {}
	end
	return ProfileService.DeepCopy(profile.TournamentReplays)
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

local function createBracketInternal(
	tourney: any,
	playerEntrant: any,
	opponents: { any }
): any
	-- Dynamic 1-8 Seeding: rank player + 7 AI entrants by SeedET ascending (fastest = Seed #1)
	local allEntrants: { any } = { playerEntrant }
	for _, opp in ipairs(opponents) do
		table.insert(allEntrants, makeEntrantFromOpponent(opp, 0))
	end

	table.sort(allEntrants, function(a, b)
		local etA = a.SeedET or a.TargetQuarterET or 12.0
		local etB = b.SeedET or b.TargetQuarterET or 12.0
		if math.abs(etA - etB) > 0.005 then
			return etA < etB
		end
		return (a.Rating or 0) > (b.Rating or 0)
	end)

	for i, e in ipairs(allEntrants) do
		e.Seed = i
	end

	local s1, s2, s3, s4, s5, s6, s7, s8 =
		allEntrants[1], allEntrants[2], allEntrants[3], allEntrants[4],
		allEntrants[5], allEntrants[6], allEntrants[7], allEntrants[8]

	local winners = {
		[1] = {
			makeHeat("W1_1", "WINNERS", "WINNERS QF 1", s1, s8),
			makeHeat("W1_2", "WINNERS", "WINNERS QF 2", s4, s5),
			makeHeat("W1_3", "WINNERS", "WINNERS QF 3", s2, s7),
			makeHeat("W1_4", "WINNERS", "WINNERS QF 4", s3, s6),
		},
		[2] = {
			makeHeat("W2_1", "WINNERS", "WINNERS SF 1", nil, nil),
			makeHeat("W2_2", "WINNERS", "WINNERS SF 2", nil, nil),
		},
		[3] = {
			makeHeat("W3_1", "WINNERS", "WINNERS FINALS", nil, nil),
		},
	}

	local losers = {
		[1] = {
			makeHeat("L1_1", "LOSERS", "LOSERS R1-A", nil, nil),
			makeHeat("L1_2", "LOSERS", "LOSERS R1-B", nil, nil),
		},
		[2] = {
			makeHeat("L2_1", "LOSERS", "LOSERS R2-A", nil, nil),
			makeHeat("L2_2", "LOSERS", "LOSERS R2-B", nil, nil),
		},
		[3] = {
			makeHeat("L3_1", "LOSERS", "LOSERS SEMIFINAL", nil, nil),
		},
		[4] = {
			makeHeat("L4_1", "LOSERS", "LOSERS FINALS", nil, nil),
		},
	}

	local grandFinals = {
		[1] = makeHeat("GF1", "GRAND_FINALS", "GRAND FINALS", nil, nil),
		[2] = makeHeat("GFReset", "GRAND_FINALS", "GRAND FINALS RESET", nil, nil),
	}
	grandFinals[2].Active = false

	local bracket = {
		Format = "DOUBLE_ELIM",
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
		PlayerSeed = playerEntrant.Seed,
		PlayerLosses = 0,
		BracketReset = false,
		CurrentRound = 1,
		ActiveBracketSide = "WINNERS",
		ActiveStageKey = "W1",
		ActiveStageLabel = "WINNERS QF",
		ActivePlayerHeat = nil,
		Status = "ACTIVE",
		Winners = winners,
		Losers = losers,
		GrandFinals = grandFinals,
		Rounds = winners, -- legacy alias
		Champion = nil,
		CrateReward = nil,
		LastFinalsReplayId = nil,
	}

	refreshActivePlayerPointer(bracket)
	return bracket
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
	local slot = profile.Cars[profile.SelectedCar]
	local estET = CarPhysics.EstimateTypicalQuarterET(stats)
	local seedET = if slot and type(slot.BestQuarterET) == "number" and slot.BestQuarterET < 90
		then math.min(slot.BestQuarterET, estET + 0.5)
		else estET

	local playerEntrant = {
		Seed = 1,
		IsPlayer = true,
		OpponentId = nil,
		Name = if player.DisplayName ~= "" then player.DisplayName else player.Name,
		Crew = "PLAYER",
		CarId = profile.SelectedCar,
		Rating = stats.Rating,
		TargetQuarterET = estET,
		SeedET = round3(seedET),
	}

	local field = buildOpponentField(tourney.LeagueId)
	local bracket = createBracketInternal(tourney, playerEntrant, field)
	activeBrackets[player.UserId] = bracket

	return {
		Success = true,
		Message = string.format("Entered %s as Seed #%d (Double-Elimination)!", tourney.Name, bracket.PlayerSeed),
		Tournament = ProfileService.DeepCopy(bracket),
		Profile = ProfileService.DeepCopy(profile),
	}
end

-- Returns (activeHeat, bracket, opponentEntrant)
function TournamentService.GetCurrentPlayerHeat(player: Player): (any?, any?, any?)
	local b = activeBrackets[player.UserId]
	if not b or b.Status ~= "ACTIVE" then
		return nil, nil, nil
	end
	local heat = findNextReadyPlayerHeat(b)
	if not heat then
		return nil, b, nil
	end
	local opp = if heat.A and heat.A.IsPlayer then heat.B else heat.A
	return heat, b, opp
end

-- Records the player's heat outcome, advances Double-Elimination bracket, stores Finals replay,
-- and awards Prize Pool + Bonus Crate on Championship victory!
function TournamentService.RecordHeatResult(
	player: Player,
	won: boolean,
	playerET: number,
	oppET: number,
	replaySamples: any?
): any?
	local b = activeBrackets[player.UserId]
	if not b or b.Status ~= "ACTIVE" then
		return nil
	end

	local playerHeat, stageKey, stageSide, stageLabel = findNextReadyPlayerHeat(b)
	if not playerHeat or not stageKey then
		return nil
	end

	local track = GameConfig.GetTrackById(b.TrackId)
	local profile = ProfileService.GetProfile(player)
	local playerIsA = (playerHeat.A ~= nil and playerHeat.A.IsPlayer == true)
	local playerEntrant = if playerIsA then playerHeat.A else playerHeat.B
	local oppEntrant = if playerIsA then playerHeat.B else playerHeat.A

	-- 1. Record player's heat
	local rPlayerET = round3(playerET)
	local rOppET = round3(oppET)
	if playerIsA then
		playerHeat.A_ET = rPlayerET
		playerHeat.B_ET = rOppET
	else
		playerHeat.A_ET = rOppET
		playerHeat.B_ET = rPlayerET
	end

	if won then
		playerHeat.Winner = playerEntrant
		playerHeat.Loser = oppEntrant
	else
		playerHeat.Winner = oppEntrant
		playerHeat.Loser = playerEntrant
		b.PlayerLosses = (b.PlayerLosses or 0) + 1
	end

	-- 2. Resolve any sibling AI heats in the exact same stage
	for _, stage in ipairs(getStageOrder(b)) do
		if stage.Key == stageKey then
			for _, h in ipairs(stage.Heats) do
				if h ~= playerHeat and not h.Winner and h.A and h.B then
					local w, l, etA, etB = simAIHeat(h.A, h.B, track, b.DistanceName)
					h.Winner = w
					h.Loser = l
					h.A_ET = etA
					h.B_ET = etB
				end
			end
			break
		end
	end

	-- 3. Save compact Finals replay when completing GF1 or GFReset
	local savedReplay: any = nil
	if stageSide == "GRAND_FINALS" then
		savedReplay = storeFinalsReplay(
			player,
			profile,
			b,
			stageLabel or "GRAND FINALS",
			playerEntrant,
			oppEntrant,
			won,
			rPlayerET,
			rOppET,
			replaySamples
		)
		b.LastFinalsReplayId = savedReplay.Id
	end

	-- 4. Propagate bracket & determine tournament outcome
	propagateBracket(b)

	local bonusPrize = 0
	local crateReward: any = nil
	local statusMessage = ""
	local resolvedLabel = stageLabel or "HEAT"

	if b.Champion ~= nil then
		if b.Champion.IsPlayer then
			-- CHAMPIONSHIP VICTORY!
			b.Status = "WON"
			b.ActivePlayerHeat = nil
			bonusPrize = b.PrizePool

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
		else
			-- Eliminated in Grand Finals
			b.Status = "ELIMINATED"
			b.ActivePlayerHeat = nil
			bonusPrize = 0
			statusMessage = string.format("RUNNER-UP IN %s!", resolvedLabel)
		end
	elseif b.PlayerLosses >= 2 then
		-- 2nd loss in Losers Bracket -> Eliminated! Sim remaining AI heats to crown Champion.
		b.Status = "ELIMINATED"
		bonusPrize = 0
		advanceAIUntilPlayerReady(b, track, true)
		statusMessage = string.format("ELIMINATED IN %s (2 LOSSES)", resolvedLabel)
	else
		-- Player is still alive! Advance prerequisite AI heats until player's next matchup is populated.
		advanceAIUntilPlayerReady(b, track, false)
		local nextLabel = b.ActiveStageLabel or "NEXT HEAT"
		if won then
			bonusPrize = b.HeatReward
			if stageKey == "GF1" and b.BracketReset then
				statusMessage = "BRACKET RESET! WIN ONE MORE HEAT FOR THE CUP!"
			else
				statusMessage = string.format("%s WIN! NEXT: %s", resolvedLabel, nextLabel)
			end
		else
			-- First loss: dropped to Losers Bracket (or forced GF Reset from Winners side!)
			bonusPrize = 0
			if stageKey == "GF1" and b.BracketReset then
				statusMessage = "BRACKET RESET! WINNER TAKES ALL IN FINAL HEAT!"
			else
				statusMessage = string.format("DROPPED TO LOSERS BRACKET! NEXT: %s", nextLabel)
			end
		end
	end

	return {
		RoundLabel = resolvedLabel,
		Status = b.Status,
		StatusMessage = statusMessage,
		TournamentPayout = bonusPrize,
		CrateReward = crateReward,
		SavedReplay = savedReplay,
		Tournament = ProfileService.DeepCopy(b),
		Bracket = ProfileService.DeepCopy(b),
	}
end

-- Studio/Dev self-test covering seeding, Winners sweep, Losers drop, and Grand Finals bracket reset
function TournamentService.SelfTestDoubleElim(): { Passed: boolean, Details: { string } }
	local details: { string } = {}
	local tourney = GameConfig.TOURNAMENTS[1]
	local track = GameConfig.GetTrackById(tourney.TrackId)
	local field = buildOpponentField(tourney.LeagueId)

	local function runSim(winPattern: { boolean }, label: string): (boolean, string)
		local pEnt = {
			Seed = 1,
			IsPlayer = true,
			OpponentId = nil,
			Name = "TestDriver",
			Crew = "PLAYER",
			CarId = "civic_eg",
			Rating = 250,
			TargetQuarterET = 12.2,
			SeedET = 12.2,
		}
		local b = createBracketInternal(tourney, pEnt, field)
		if b.PlayerSeed < 1 or b.PlayerSeed > 8 then
			return false, label .. ": invalid seed"
		end

		local step = 0
		while b.Status == "ACTIVE" and step < 12 do
			step += 1
			local heat, stageKey = findNextReadyPlayerHeat(b)
			if not heat or not stageKey then
				return false, label .. ": stalled with no ready player heat"
			end
			local win = winPattern[step]
			if win == nil then
				win = true
			end
			local pIsA = (heat.A and heat.A.IsPlayer)
			local pObj = if pIsA then heat.A else heat.B
			local oObj = if pIsA then heat.B else heat.A
			if win then
				heat.Winner = pObj
				heat.Loser = oObj
			else
				heat.Winner = oObj
				heat.Loser = pObj
				b.PlayerLosses += 1
			end
			for _, st in ipairs(getStageOrder(b)) do
				if st.Key == stageKey then
					for _, h in ipairs(st.Heats) do
						if h ~= heat and not h.Winner and h.A and h.B then
							local w, l, eA, eB = simAIHeat(h.A, h.B, track, b.DistanceName)
							h.Winner, h.Loser, h.A_ET, h.B_ET = w, l, eA, eB
						end
					end
					break
				end
			end
			propagateBracket(b)
			if b.Champion then
				b.Status = if b.Champion.IsPlayer then "WON" else "ELIMINATED"
			elseif b.PlayerLosses >= 2 then
				b.Status = "ELIMINATED"
				advanceAIUntilPlayerReady(b, track, true)
			else
				advanceAIUntilPlayerReady(b, track, false)
			end
		end

		return true, string.format("%s: Seed=#%d, Status=%s, Losses=%d, Reset=%s, Heats=%d",
			label, b.PlayerSeed, b.Status, b.PlayerLosses, tostring(b.BracketReset), step)
	end

	local ok1, d1 = runSim({ true, true, true, true }, "UndefeatedSweep")
	local ok2, d2 = runSim({ false, true, true, true, true, true, true }, "LosersRunWithReset")
	local ok3, d3 = runSim({ false, false }, "TwoLossElim")
	local ok4, d4 = runSim({ true, true, true, false, true }, "WinnersGFResetWin")
	table.insert(details, d1)
	table.insert(details, d2)
	table.insert(details, d3)
	table.insert(details, d4)
	return { Passed = ok1 and ok2 and ok3 and ok4, Details = details }
end

return TournamentService
