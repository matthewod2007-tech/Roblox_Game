--!strict
-- StoryService.luau
-- Server-authoritative Story Mode ("Street to Apex") validator:
-- chapter/event prerequisites, 5 specialty challenge rules, Best-of-3 boss series state,
-- Reputation gain, Track unlocks, and one-time Pink-Slip Boss Car grants.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local StoryService = {}

-- Active Best-of-3 series state per player: { EventId, PlayerWins, BossWins, TargetWins, GameNum }
local activeSeries: { [number]: any } = {}
-- Active validated Story Event per player so SubmitRaceResult cannot spoof event IDs
local activeStoryEvent: { [number]: string } = {}

function StoryService.ClearPlayer(player: Player)
	activeSeries[player.UserId] = nil
	activeStoryEvent[player.UserId] = nil
end

function StoryService.GetSeriesState(player: Player): any?
	local s = activeSeries[player.UserId]
	if not s then
		return nil
	end
	return ProfileService.DeepCopy(s)
end

function StoryService.IsEventUnlocked(profile: any, event: any, chapter: any): (boolean, string?)
	local story = profile.Story or {}
	local curChap = tonumber(story.CurrentChapter) or 1
	if chapter.Index > curChap then
		return false, string.format("Beat Chapter %d Boss to unlock Chapter %d!", chapter.Index - 1, chapter.Index)
	end
	if event.PrereqEventId and not (story.CompletedEvents and story.CompletedEvents[event.PrereqEventId]) then
		local prereq = GameConfig.FindStoryEventById(event.PrereqEventId)
		local pName = if prereq then prereq.Name else event.PrereqEventId
		return false, "Clear '" .. pName .. "' first!"
	end
	return true, nil
end

function StoryService.StartEvent(player: Player, eventId: any)
	if type(eventId) ~= "string" then
		return { Success = false, Message = "Invalid story event." }
	end

	local ev, ch = GameConfig.FindStoryEventById(eventId)
	if not ev or not ch then
		return { Success = false, Message = "Story event not found." }
	end

	local profile = ProfileService.GetProfile(player)
	local unlocked, reason = StoryService.IsEventUnlocked(profile, ev, ch)
	if not unlocked then
		return { Success = false, Message = reason or "Event locked." }
	end

	-- Validate Sleeper Spec car rating cap before race launch!
	if ev.Type == "SLEEPER_SPEC" and ev.Challenge and ev.Challenge.MaxRating then
		local stats = CarPhysics.ComputeStats(profile)
		if stats.Rating > ev.Challenge.MaxRating then
			return {
				Success = false,
				Message = string.format(
					"Car Rating %d exceeds Sleeper cap (%d)! Switch car or unequip parts.",
					stats.Rating,
					ev.Challenge.MaxRating
				),
			}
		end
	end

	activeStoryEvent[player.UserId] = ev.Id

	local seriesSnapshot: any = nil
	if ev.Type == "BOSS_BO3" then
		local cur = activeSeries[player.UserId]
		if not cur or cur.EventId ~= ev.Id then
			cur = {
				EventId = ev.Id,
				PlayerWins = 0,
				BossWins = 0,
				TargetWins = 2,
				GameNum = 1,
			}
			activeSeries[player.UserId] = cur
		end
		seriesSnapshot = ProfileService.DeepCopy(cur)
	else
		activeSeries[player.UserId] = nil
	end

	return {
		Success = true,
		EventId = ev.Id,
		TrackId = ev.TrackId,
		DistanceName = ev.DistanceName,
		OpponentId = ev.OpponentId,
		Series = seriesSnapshot,
	}
end

function StoryService.GetActiveEvent(player: Player): (any?, any?)
	local evId = activeStoryEvent[player.UserId]
	if not evId then
		return nil, nil
	end
	return GameConfig.FindStoryEventById(evId)
end

-- Evaluates base race + specialty challenge rules, updates BO3 series, unlocks tracks/chapters, and grants Pink-Slip Boss Cars
function StoryService.RecordResult(
	player: Player,
	eventId: string,
	baseWon: boolean,
	playerET: number,
	reactionTime: number,
	sixtyFt: number,
	trapMPH: number,
	falseStart: boolean
): any?
	local ev, ch = GameConfig.FindStoryEventById(eventId)
	if not ev or not ch then
		return nil
	end

	local profile = ProfileService.GetProfile(player)
	local unlocked = StoryService.IsEventUnlocked(profile, ev, ch)
	if not unlocked then
		return nil
	end

	local stats = CarPhysics.ComputeStats(profile)
	local heatPassed = baseWon
	local failReason: string? = nil

	if falseStart then
		heatPassed = false
		failReason = "FALSE START!"
	elseif ev.Type == "REACTION_TRIAL" and ev.Challenge then
		local maxRT = ev.Challenge.MaxRT or 0.25
		if not baseWon then
			heatPassed = false
			failReason = "LOST RACE"
		elseif reactionTime > maxRT or reactionTime <= 0 then
			heatPassed = false
			failReason = string.format("R/T %.3fs > %.3fs LIMIT", reactionTime, maxRT)
		else
			heatPassed = true
		end
	elseif ev.Type == "DIAL_IN" and ev.Challenge then
		local minET = ev.Challenge.DialMinET or 10.0
		local maxET = ev.Challenge.DialMaxET or 14.0
		if playerET < minET then
			heatPassed = false
			failReason = string.format("BROKE OUT! %.2fs < %.2fs", playerET, minET)
		elseif playerET > maxET then
			heatPassed = false
			failReason = string.format("TOO SLOW! %.2fs > %.2fs", playerET, maxET)
		else
			heatPassed = true
		end
	elseif ev.Type == "WET_LAUNCH" and ev.Challenge then
		local max60 = ev.Challenge.MaxSixtyFt or 2.4
		if not baseWon then
			heatPassed = false
			failReason = "LOST RACE"
		elseif sixtyFt <= 0 or sixtyFt > max60 then
			heatPassed = false
			failReason = string.format("60FT %.3fs > %.2fs TARGET", sixtyFt, max60)
		else
			heatPassed = true
		end
	elseif ev.Type == "TOP_SPEED_TRAP" and ev.Challenge then
		local minMPH = ev.Challenge.MinTrapMPH or 150
		if not baseWon then
			heatPassed = false
			failReason = "LOST RACE"
		elseif trapMPH < minMPH then
			heatPassed = false
			failReason = string.format("TRAP %.1f < %d MPH TARGET", trapMPH, minMPH)
		else
			heatPassed = true
		end
	elseif ev.Type == "SLEEPER_SPEC" and ev.Challenge then
		local maxR = ev.Challenge.MaxRating or 300
		if not baseWon then
			heatPassed = false
			failReason = "LOST RACE"
		elseif stats.Rating > maxR then
			heatPassed = false
			failReason = string.format("RATING %d > %d CAP", stats.Rating, maxR)
		else
			heatPassed = true
		end
	end

	-- Handle Best-of-3 Chapter Boss Series tracking
	local eventCompletedNow = heatPassed
	local seriesInfo: any = nil
	local statusBanner = ""

	if ev.Type == "BOSS_BO3" then
		local cur = activeSeries[player.UserId]
		if not cur or cur.EventId ~= ev.Id then
			cur = { EventId = ev.Id, PlayerWins = 0, BossWins = 0, TargetWins = 2, GameNum = 1 }
			activeSeries[player.UserId] = cur
		end
		if heatPassed then
			cur.PlayerWins += 1
		else
			cur.BossWins += 1
		end
		cur.GameNum += 1

		if cur.PlayerWins >= cur.TargetWins then
			eventCompletedNow = true
			statusBanner = string.format("BOSS DEFEATED (%d-%d)!", cur.PlayerWins, cur.BossWins)
			seriesInfo = ProfileService.DeepCopy(cur)
			seriesInfo.SeriesOver = true
			seriesInfo.SeriesWon = true
			activeSeries[player.UserId] = nil
		elseif cur.BossWins >= cur.TargetWins then
			eventCompletedNow = false
			statusBanner = string.format("BOSS SERIES LOST (%d-%d)!", cur.PlayerWins, cur.BossWins)
			seriesInfo = ProfileService.DeepCopy(cur)
			seriesInfo.SeriesOver = true
			seriesInfo.SeriesWon = false
			activeSeries[player.UserId] = nil
		else
			eventCompletedNow = false
			statusBanner = string.format("BO3 SERIES: YOU %d - %d BOSS", cur.PlayerWins, cur.BossWins)
			seriesInfo = ProfileService.DeepCopy(cur)
			seriesInfo.SeriesOver = false
			seriesInfo.SeriesWon = false
		end
	else
		if heatPassed then
			statusBanner = "STORY EVENT CLEARED!"
		else
			statusBanner = failReason or "OBJECTIVE FAILED"
		end
	end

	-- Payouts, Reputation, Track Unlocks, Chapter Progression & One-Time Boss Pink-Slip Car Grant
	local story = profile.Story
	local alreadyCleared = story.CompletedEvents[ev.Id] == true
	local cashPayout = 0
	local repGain = 0
	local unlockedTrackName: string? = nil
	local awardedBossCarName: string? = nil
	local unlockedChapterNum: number? = nil

	if eventCompletedNow then
		story.CompletedEvents[ev.Id] = true
		if not alreadyCleared then
			cashPayout = ev.CashReward or 2000
			repGain = ev.RepReward or 50
			story.Reputation = (story.Reputation or 0) + repGain
		else
			-- Replay farming reward (45% cash)
			cashPayout = math.floor((ev.CashReward or 2000) * 0.45)
		end

		if ev.UnlockTrackId and not story.UnlockedTracks[ev.UnlockTrackId] then
			story.UnlockedTracks[ev.UnlockTrackId] = true
			local trk = GameConfig.GetTrackById(ev.UnlockTrackId)
			unlockedTrackName = trk.Name
		end

		if ev.UnlockChapter and ev.UnlockChapter > (story.CurrentChapter or 1) then
			story.CurrentChapter = ev.UnlockChapter
			unlockedChapterNum = ev.UnlockChapter
		end

		-- One-time Pink-Slip Boss Car grant with signature Boss cosmetics!
		if ev.RewardCarId and not story.ClaimedBossCars[ev.RewardCarId] then
			local bossCar = GameConfig.FindCarById(ev.RewardCarId)
			if bossCar then
				story.ClaimedBossCars[ev.RewardCarId] = true
				if not profile.GarageSlots[ev.RewardCarId] then
					local newSlot = GameConfig.CreateDefaultCarSlot(ev.RewardCarId, "gt_wing")
					if type(bossCar.BossCosmetics) == "table" then
						for ck, cv in pairs(bossCar.BossCosmetics) do
							newSlot.Cosmetics[ck] = ProfileService.DeepCopy(cv)
						end
					end
					profile.GarageSlots[ev.RewardCarId] = newSlot
					profile.OwnedCars[ev.RewardCarId] = true
				end
				awardedBossCarName = bossCar.Name
			end
		end
	else
		-- Partial payout for BO3 heat win or participation cash on retry
		if heatPassed then
			cashPayout = math.floor((ev.CashReward or 2000) * 0.25)
		else
			cashPayout = math.floor((ev.CashReward or 2000) * 0.15)
		end
	end

	return {
		EventId = ev.Id,
		EventName = ev.Name,
		HeatPassed = heatPassed,
		EventCompleted = eventCompletedNow,
		FirstClear = eventCompletedNow and (not alreadyCleared),
		StatusBanner = statusBanner,
		FailReason = failReason,
		CashPayout = cashPayout,
		RepGain = repGain,
		UnlockedTrackName = unlockedTrackName,
		UnlockedChapterNum = unlockedChapterNum,
		AwardedBossCarName = awardedBossCarName,
		Series = seriesInfo,
	}
end

return StoryService
