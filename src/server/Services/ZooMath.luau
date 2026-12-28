--!strict
-- Reads a profile and answers questions about it. Never changes anything.

local Shared = game:GetService("ReplicatedStorage").Shared
local Calendar = require(Shared.Rules.Calendar)
local CreatureRules = require(Shared.Rules.CreatureRules)
local EconomyRules = require(Shared.Rules.EconomyRules)
local LevelRules = require(Shared.Rules.LevelRules)
local Types = require(Shared.Types)

local ZooMath = {}

local boostTime = -1
local growthBoost, incomeBoost = 1, 1

-- Live event boosts, worked out once per second instead of once per creature.
local function refreshBoosts()
	local now = os.time()
	if now ~= boostTime then
		boostTime = now
		growthBoost, incomeBoost = Calendar.boosts(now)
	end
end

function ZooMath.level(profile: Types.Profile): number
	return LevelRules.levelFor(profile.xp)
end

function ZooMath.upgrade(profile: Types.Profile, name: string): number
	return profile.upgrades[name] or 0
end

function ZooMath.creature(profile: Types.Profile, id: string): (Types.Creature?, number)
	for index, creature in profile.creatures do
		if creature.id == id then
			return creature, index
		end
	end
	return nil, 0
end

function ZooMath.enclosure(profile: Types.Profile, slot: number): Types.Enclosure?
	return profile.enclosures[tostring(slot)]
end

function ZooMath.comfort(profile: Types.Profile, creature: Types.Creature): number
	local enclosure = ZooMath.enclosure(profile, creature.slot)
	return if enclosure then CreatureRules.comfort(creature.species, enclosure) else 0
end

-- Coins per second from one creature. Resting creatures earn nothing.
function ZooMath.creatureIncome(profile: Types.Profile, creature: Types.Creature): number
	local enclosure = ZooMath.enclosure(profile, creature.slot)
	if not enclosure then
		return 0
	end
	refreshBoosts()
	return CreatureRules.income(
		creature.species,
		creature.growth,
		CreatureRules.size(creature),
		CreatureRules.comfort(creature.species, enclosure),
		enclosure.level,
		ZooMath.upgrade(profile, "VisitorCenter"),
		incomeBoost
	)
end

function ZooMath.incomeRate(profile: Types.Profile): number
	local total = 0
	for _, creature in profile.creatures do
		total += ZooMath.creatureIncome(profile, creature)
	end
	return total
end

-- Pass the income rate when it is already known.
function ZooMath.tillCap(profile: Types.Profile, rate: number?): number
	return (rate or ZooMath.incomeRate(profile)) * EconomyRules.tillSeconds(ZooMath.upgrade(profile, "Till"))
end

function ZooMath.growthPerSecond(profile: Types.Profile, creature: Types.Creature): number
	if creature.growth >= 1 or not ZooMath.enclosure(profile, creature.slot) then
		return 0
	end
	refreshBoosts()
	return CreatureRules.growthPerSecond(
		creature.species,
		ZooMath.comfort(profile, creature),
		ZooMath.upgrade(profile, "Nursery"),
		growthBoost
	)
end

function ZooMath.view(profile: Types.Profile, creature: Types.Creature): Types.CreatureView
	return {
		id = creature.id,
		species = creature.species,
		growth = creature.growth,
		size = CreatureRules.size(creature),
		comfort = ZooMath.comfort(profile, creature),
		morph = creature.morph,
		slot = creature.slot,
		locked = creature.locked,
		breedReadyAt = creature.breedReadyAt,
		rate = ZooMath.creatureIncome(profile, creature),
		growthPerSecond = ZooMath.growthPerSecond(profile, creature),
	}
end

return ZooMath
