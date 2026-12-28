--!strict
-- Every price and capacity, computed the same way on both sides.

local GameConfig = require(script.Parent.Parent.GameConfig)

local EconomyRules = {}

function EconomyRules.enclosureCost(alreadyBuilt: number, biome: string): number
	local config = GameConfig.Enclosures
	return math.floor(config.baseCost * config.costGrowth ^ alreadyBuilt * GameConfig.Biomes[biome].costMultiplier)
end

function EconomyRules.enclosureUpgradeCost(level: number): number
	local config = GameConfig.Enclosures
	return math.floor(config.upgradeCost * config.upgradeGrowth ^ (level - 1))
end

function EconomyRules.upgradeCost(upgrade: string, level: number): number
	local definition = GameConfig.Upgrades[upgrade]
	return math.floor(definition.baseCost * definition.costGrowth ^ level)
end

function EconomyRules.basketCapacity(basketLevel: number): number
	return GameConfig.Eggs.baseCapacity + basketLevel * GameConfig.Upgrades.Basket.perLevel
end

function EconomyRules.hatchSeconds(kind: string, incubatorLevel: number): number
	local biome = GameConfig.Biomes[kind]
	local base = if biome then biome.hatchSeconds else GameConfig.Breeding.hatchSeconds
	return base * (1 - GameConfig.Upgrades.Incubator.perLevel * incubatorLevel)
end

function EconomyRules.tillSeconds(tillLevel: number): number
	return GameConfig.Income.tillSeconds + tillLevel * GameConfig.Upgrades.Till.perLevel
end

function EconomyRules.breedCost(firstSpecies: string, secondSpecies: string): number
	local first = GameConfig.Rarities[GameConfig.Species[firstSpecies].rarity].order
	local second = GameConfig.Rarities[GameConfig.Species[secondSpecies].rarity].order
	return GameConfig.Breeding.costPerTier * math.max(first, second)
end

function EconomyRules.dialRange(biome: string, dial: string): (number, number)
	local base = (GameConfig.Biomes[biome].base :: any)[dial] :: number
	local reach = GameConfig.Enclosures.dialReach
	return math.max(0, base - reach), math.min(10, base + reach)
end

-- Share of hatches that give each species of a wild egg, for the odds display.
function EconomyRules.hatchChance(speciesId: string): number
	local species = GameConfig.Species[speciesId]
	local total = 0
	for _, other in GameConfig.Species do
		if other.biome == species.biome then
			total += other.weight
		end
	end
	return if total > 0 then species.weight / total else 0
end

return EconomyRules
