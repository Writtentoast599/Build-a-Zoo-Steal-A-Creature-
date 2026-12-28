--!strict
-- Zoo level is always derived from XP, so the two can never disagree.

local GameConfig = require(script.Parent.Parent.GameConfig)

local LevelRules = {}

local levels = GameConfig.Levels

function LevelRules.xpFor(level: number): number
	return math.floor(levels.xpBase * (math.max(1, level) - 1) ^ levels.xpPower)
end

function LevelRules.levelFor(xp: number): number
	for level = levels.max, 2, -1 do
		if xp >= LevelRules.xpFor(level) then
			return level
		end
	end
	return 1
end

function LevelRules.progress(xp: number): number
	local level = LevelRules.levelFor(xp)
	if level >= levels.max then
		return 1
	end
	local floor = LevelRules.xpFor(level)
	return (xp - floor) / (LevelRules.xpFor(level + 1) - floor)
end

function LevelRules.slotsAt(level: number): number
	local count = 0
	for _, unlock in levels.slotUnlocks do
		if level >= unlock then
			count += 1
		end
	end
	return count
end

return LevelRules
