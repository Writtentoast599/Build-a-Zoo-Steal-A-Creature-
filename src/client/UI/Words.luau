--!strict
-- Shared phrases about creatures, so every panel says the same thing the same way.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local CreatureRules = require(Shared.Rules.CreatureRules)
local Format = require(Shared.Util.Format)
local Types = require(Shared.Types)

local Words = {}

local DIALS = {
	{ key = "warmth", more = "warmer", less = "cooler" },
	{ key = "greenery", more = "more greenery", less = "less greenery" },
	{ key = "water", more = "more water", less = "less water" },
}

function Words.rarity(speciesId: string): string
	local rarity = GameConfig.Species[speciesId].rarity
	return `{GameConfig.Rarities[rarity].symbol} {rarity}`
end

function Words.name(creature: Types.CreatureView): string
	local name = GameConfig.Species[creature.species].name
	return if creature.morph ~= "" then `{creature.morph} {name}` else name
end

function Words.mood(comfort: number): string
	if comfort >= 0.9 then
		return "😍 Blissful"
	elseif comfort >= 0.7 then
		return "😊 Happy"
	elseif comfort >= 0.45 then
		return "🙂 Okay"
	end
	return "😟 Uneasy"
end

function Words.growth(creature: Types.CreatureView): string
	local stage = CreatureRules.stage(creature.growth)
	if stage == "Adult" then
		return `Adult, size {Format.percent(creature.size)}`
	end
	return `{stage}, {Format.percent(creature.growth)} grown`
end

-- Directions are always shown. Exact numbers are earned by raising one to adulthood.
function Words.wants(speciesId: string, enclosure: Types.Enclosure, mastered: boolean): string
	local ideal = GameConfig.Species[speciesId].ideal
	if mastered then
		return `Ideal: warmth {ideal.warmth}, greenery {ideal.greenery}, water {ideal.water}`
	end
	local wishes = {}
	for _, dial in DIALS do
		local gap = (ideal :: any)[dial.key] - (enclosure :: any)[dial.key]
		if gap > 0 then
			table.insert(wishes, dial.more)
		elseif gap < 0 then
			table.insert(wishes, dial.less)
		end
	end
	return if #wishes > 0 then `Would like it {table.concat(wishes, ", ")}` else "Loves it exactly like this"
end

return Words
