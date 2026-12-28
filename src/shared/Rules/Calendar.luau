--!strict
-- Weekly themes and live events, derived only from the clock so all servers agree.

local GameConfig = require(script.Parent.Parent.GameConfig)

export type Theme = {
	id: string,
	name: string,
	hint: string,
	biome: string,
	trait: string,
	bonus: number,
}

local Calendar = {}

local DAY = 86400
local WEEK = 7 * DAY
-- 1 January 1970 was a Thursday; this shifts week boundaries to Monday 00:00 UTC.
local MONDAY_OFFSET = 3 * DAY

function Calendar.week(now: number): number
	return (now + MONDAY_OFFSET) // WEEK
end

function Calendar.secondsLeftInWeek(now: number): number
	return WEEK - (now + MONDAY_OFFSET) % WEEK
end

function Calendar.theme(now: number): Theme
	local themes = GameConfig.Exhibition.themes
	return themes[Calendar.week(now) % #themes + 1]
end

-- Combined growth and income boosts plus the banner text for active events.
function Calendar.boosts(now: number): (number, number, string)
	local weekday = (now // DAY + 4) % 7 + 1 -- 1 is Sunday
	local growth, income = 1, 1
	local banner = ""
	for _, event in GameConfig.Events do
		if table.find(event.weekdays, weekday) or (now >= event.starts and now < event.ends) then
			growth *= event.growth
			income *= event.income
			banner ..= (if banner == "" then "" else "  +  ") .. `{event.name}: {event.text}`
		end
	end
	return growth, income, banner
end

return Calendar
