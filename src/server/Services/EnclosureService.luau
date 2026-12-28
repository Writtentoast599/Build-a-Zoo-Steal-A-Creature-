--!strict
-- Building, tuning and filling enclosures.

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local EconomyRules = require(Shared.Rules.EconomyRules)
local LevelRules = require(Shared.Rules.LevelRules)
local Types = require(Shared.Types)
local Router = require(script.Parent.Parent.Net.Router)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local PlotService = require(script.Parent.PlotService)
local Wallet = require(script.Parent.Wallet)
local ZooMath = require(script.Parent.ZooMath)

local EnclosureService = {}

local config = GameConfig.Enclosures

local function countEnclosures(profile: Types.Profile): number
	local count = 0
	for _ in profile.enclosures do
		count += 1
	end
	return count
end

local function countResidents(profile: Types.Profile, slot: number): number
	local count = 0
	for _, creature in profile.creatures do
		if creature.slot == slot then
			count += 1
		end
	end
	return count
end

-- Republishes everyone living in an enclosure, because its comfort changed.
local function refreshResidents(player: Player, profile: Types.Profile, slot: number)
	for _, creature in profile.creatures do
		if creature.slot == slot then
			PlotService.publishCreature(player, profile, creature)
		end
	end
	StateSync.mark(player, "creatures", "incomeRate", "tillCap")
end

local function build(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	local slot: number, biome: string = payload.slot, payload.biome
	local level = ZooMath.level(profile)
	if ZooMath.enclosure(profile, slot) then
		return false, "There is already an enclosure here."
	end
	if slot > LevelRules.slotsAt(level) then
		return false, `This space opens at zoo level {GameConfig.Levels.slotUnlocks[slot]}.`
	end
	if level < GameConfig.Biomes[biome].unlockLevel then
		return false, `{biome} habitats unlock at zoo level {GameConfig.Biomes[biome].unlockLevel}.`
	end
	if not Wallet.spendCoins(player, profile, EconomyRules.enclosureCost(countEnclosures(profile), biome), "Enclosure") then
		return false, "Not enough coins yet."
	end
	local base = GameConfig.Biomes[biome].base
	profile.enclosures[tostring(slot)] = {
		biome = biome,
		level = 1,
		warmth = base.warmth,
		greenery = base.greenery,
		water = base.water,
	}
	StateSync.mark(player, "enclosures")
	Wallet.addXp(player, profile, GameConfig.Xp.build)
	PlotService.publishEnclosure(player, profile, slot)
	return true, `{biome} enclosure built!`
end

local function upgrade(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	local enclosure = ZooMath.enclosure(profile, payload.slot)
	if not enclosure then
		return false, "Build an enclosure here first."
	end
	if enclosure.level >= config.maxLevel then
		return false, "This enclosure is already at its best."
	end
	if not Wallet.spendCoins(player, profile, EconomyRules.enclosureUpgradeCost(enclosure.level), "EnclosureUpgrade") then
		return false, "Not enough coins yet."
	end
	enclosure.level += 1
	StateSync.mark(player, "enclosures")
	Wallet.addXp(player, profile, GameConfig.Xp.enclosureUpgrade * enclosure.level)
	PlotService.publishEnclosure(player, profile, payload.slot)
	refreshResidents(player, profile, payload.slot)
	return true, `Enclosure is now level {enclosure.level}.`
end

local function setDial(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	local enclosure = ZooMath.enclosure(profile, payload.slot)
	if not enclosure then
		return false, "Build an enclosure here first."
	end
	local minimum, maximum = EconomyRules.dialRange(enclosure.biome, payload.dial)
	if payload.value < minimum or payload.value > maximum then
		return false, `A {enclosure.biome} habitat cannot go that far.`
	end
	local dials = enclosure :: any
	local steps = math.abs(payload.value - dials[payload.dial])
	if steps == 0 then
		return false, "It is already set to that."
	end
	if not Wallet.spendCoins(player, profile, steps * config.dialCost, "Climate") then
		return false, "Not enough coins yet."
	end
	dials[payload.dial] = payload.value
	StateSync.mark(player, "enclosures")
	PlotService.publishEnclosure(player, profile, payload.slot)
	refreshResidents(player, profile, payload.slot)
	return true, "Climate updated."
end

local function place(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	local creature = ZooMath.creature(profile, payload.creature)
	if not creature then
		return false, "That creature is not in your zoo."
	end
	local slot: number = payload.slot
	if creature.slot == slot then
		return false, "It is already there."
	end
	if slot > 0 then
		local enclosure = ZooMath.enclosure(profile, slot)
		if not enclosure then
			return false, "Build an enclosure here first."
		end
		if countResidents(profile, slot) >= config.capacity[enclosure.level] then
			return false, "That enclosure is full. Upgrade it for more room."
		end
	end
	creature.slot = slot
	StateSync.mark(player, "creatures", "incomeRate", "tillCap")
	PlotService.publishCreature(player, profile, creature)
	PlotService.publishHeader(player, profile)
	local name = GameConfig.Species[creature.species].name
	return true, if slot > 0 then `{name} moved in!` else `{name} is resting in the barn.`
end

local function release(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	local creature, index = ZooMath.creature(profile, payload.creature)
	if not creature then
		return false, "That creature is not in your zoo."
	end
	if creature.locked then
		return false, "Unlock this creature before releasing it."
	end
	table.remove(profile.creatures, index)
	local species = GameConfig.Species[creature.species]
	Wallet.addCoins(player, profile, GameConfig.Rarities[species.rarity].release, "Release")
	StateSync.mark(player, "creatures", "incomeRate", "tillCap")
	PlotService.eraseCreature(player, creature.id)
	PlotService.publishHeader(player, profile)
	return true, `{species.name} waved goodbye from the sanctuary.`
end

local function lock(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	local creature = ZooMath.creature(profile, payload.creature)
	if not creature then
		return false, "That creature is not in your zoo."
	end
	creature.locked = payload.locked
	StateSync.mark(player, "creatures")
	PlotService.publishCreature(player, profile, creature)
	return true, if creature.locked then "Locked. Nobody can borrow it." else "Unlocked."
end

function EnclosureService.start()
	Router.on("BuildEnclosure", { atPlot = true }, build)
	Router.on("UpgradeEnclosure", { atPlot = true }, upgrade)
	Router.on("SetDial", { atPlot = true }, setDial)
	Router.on("PlaceCreature", { atPlot = true }, place)
	Router.on("ReleaseCreature", { atPlot = true }, release)
	Router.on("LockCreature", {}, lock)
end

return EnclosureService
