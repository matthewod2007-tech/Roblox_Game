--!strict
-- Data/StoryData.luau
-- Campaign chapters and event definitions (populated in Phase 4).

local StoryData = {}

StoryData.CHAPTERS = {}

function StoryData.FindChapterById(chapterId: string): any?
	for _, ch in ipairs(StoryData.CHAPTERS) do
		if ch.Id == chapterId then
			return ch
		end
	end
	return nil
end

function StoryData.FindEventById(eventId: string): (any?, any?)
	for _, ch in ipairs(StoryData.CHAPTERS) do
		if ch.Events then
			for _, ev in ipairs(ch.Events) do
				if ev.Id == eventId then
					return ev, ch
				end
			end
		end
	end
	return nil, nil
end

return StoryData
