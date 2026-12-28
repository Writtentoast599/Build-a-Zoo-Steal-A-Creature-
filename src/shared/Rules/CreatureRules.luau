--!strict
-- Pure maths for comfort, growth, looks, income and beauty.
-- The server uses it to decide and the client uses it to explain.

local GameConfig = require(script.Parent.Parent.GameConfig)
local Types = require(script.Parent.Parent.Types)

export type Stage = "Baby" | "Juvenile" | "Adult"

local CreatureRules = {}

local rules = GameConfig.Creatures

local function lerp(from: number, to: number, share: number): number
	return from + (to - from) * share
end

function CreatureRules.stage(growth: number): Stage
	if growth >= 1 then
		return "Adult"
	elseif growth >= rules.juvenileAt then
		return "Juvenile"
	end
	return "Baby"
end

-- 0 to 1: how well a climate suits a species.
function CreatureRules.comfort(speciesId: string, enclosure: Types.Enclosure): number
	local species = GameConfig.Species[speciesId]
	local distance = math.abs(species.ideal.warmth - enclosure.warmth)
		+ math.abs(species.ideal.greenery - enclosure.greenery)
		+ math.abs(species.ideal.water - enclosure.water)
	local comfort = 1 - distance / rules.comfortSpan
	if species.biome == enclosure.biome then
		comfort += rules.nativeBonus
	end
	return math.clamp(comfort, 0, 1)
end

-- Share of full growth gained each second.
function CreatureRules.growthPerSecond(speciesId: string, comfort: number, nurseryLevel: number, eventBoost: number): number
	local rarity = GameConfig.Rarities[GameConfig.Species[speciesId].rarity]
	local speed = lerp(rules.growthMin, rules.growthMax, comfort)
	local nursery = 1 + nurseryLevel * GameConfig.Upgrades.Nursery.perLevel
	return speed * nursery * eventBoost / rarity.growSeconds
end

-- 0 to 1: average comfort while growing.
function CreatureRules.size(creature: Types.Creature): number
	return if creature.growth > 0 then math.clamp(creature.comfortSum / creature.growth, 0, 1) else 0.5
end

function CreatureRules.visualScale(growth: number, size: number): number
	return rules.stageScale[CreatureRules.stage(growth)] * lerp(rules.sizeMin, rules.sizeMax, size)
end

-- The look a creature settles into on the day it becomes an adult.
function CreatureRules.morphFor(creature: Types.Creature): string
	local native = GameConfig.Species[creature.species].biome
	local total = 0
	for _, amount in creature.exposure do
		total += amount
	end
	if total > 0 then
		for biome, amount in creature.exposure do
			if biome ~= native and amount / total >= rules.morphShare then
				return GameConfig.Biomes[biome].morph
			end
		end
	end
	return if CreatureRules.size(creature) >= rules.radiantComfort then "Radiant" else ""
end

function CreatureRules.morphColor(morph: string): Color3?
	if morph == "Radiant" then
		return GameConfig.RadiantColor
	end
	for _, biome in GameConfig.Biomes do
		if biome.morph == morph then
			return biome.morphColor
		end
	end
	return nil
end

-- Coins per second for one creature on show.
function CreatureRules.income(
	speciesId: string,
	growth: number,
	size: number,
	comfort: number,
	enclosureLevel: number,
	visitorCenterLevel: number,
	eventBoost: number
): number
	local rarity = GameConfig.Rarities[GameConfig.Species[speciesId].rarity]
	return rarity.income
		* rules.stageIncome[CreatureRules.stage(growth)]
		* lerp(rules.incomeComfortMin, rules.incomeComfortMax, comfort)
		* (1 + rules.sizeIncome * size)
		* (1 + GameConfig.Enclosures.incomePerLevel * (enclosureLevel - 1))
		* (1 + GameConfig.Upgrades.VisitorCenter.perLevel * visitorCenterLevel)
		* eventBoost
end

-- Exhibition score before the judges' luck.
function CreatureRules.beauty(
	speciesId: string,
	growth: number,
	size: number,
	comfort: number,
	morph: string,
	theme: { biome: string, trait: string, bonus: number }
): number
	local exhibition = GameConfig.Exhibition
	local species = GameConfig.Species[speciesId]
	local score = GameConfig.Rarities[species.rarity].beauty
		* exhibition.stageBeauty[CreatureRules.stage(growth)]
		* (1 + exhibition.sizeWeight * size + exhibition.comfortWeight * comfort)
	if morph ~= "" then
		score *= rules.morphBeauty
	end
	if theme.biome == species.biome then
		score *= theme.bonus
	elseif theme.trait == "size" then
		score *= lerp(1, theme.bonus, size)
	elseif theme.trait == "comfort" then
		score *= lerp(1, theme.bonus, comfort)
	elseif theme.trait == "morph" and morph ~= "" then
		score *= theme.bonus
	end
	return score
end

return CreatureRules
