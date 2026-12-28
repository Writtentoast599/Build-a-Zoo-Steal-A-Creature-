--!strict
-- Wild eggs: spawning, picking up, incubating and hatching.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local EconomyRules = require(Shared.Rules.EconomyRules)
local PlotLayout = require(Shared.Rules.PlotLayout)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)
local Characters = require(script.Parent.Parent.World.Characters)
local DataService = require(script.Parent.Parent.Data.DataService)
local Router = require(script.Parent.Parent.Net.Router)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local ZooWorld = require(script.Parent.Parent.World.ZooWorld)
local PlotService = require(script.Parent.PlotService)
local Wallet = require(script.Parent.Wallet)
local ZooMath = require(script.Parent.ZooMath)

type WildEgg = { biome: string, position: Vector3, ownerId: number }

local EggService = {}

-- species id, and whether it is the player's first
EggService.hatched = Signal.new() :: Signal.Signal<Player, string, boolean>

local config = GameConfig.Eggs
local random = Random.new()
local wild: { [string]: WildEgg } = {}
local counts: { [string]: number } = {}
local nextWildId = 1

local function spawnEgg(biome: string, position: Vector3, ownerId: number)
	local id = `W{nextWildId}`
	nextWildId += 1
	wild[id] = { biome = biome, position = position, ownerId = ownerId }
	if ownerId == 0 then
		counts[biome] += 1
	end
	ZooWorld.write(ZooWorld.Eggs, id, { Biome = biome, Position = position, OwnerId = ownerId })
end

local function removeEgg(id: string)
	local egg = wild[id]
	wild[id] = nil
	if egg.ownerId == 0 then
		counts[egg.biome] -= 1
	end
	ZooWorld.erase(ZooWorld.Eggs, id)
end

local function isClear(position: Vector3): boolean
	for _, egg in wild do
		if (egg.position - position).Magnitude < config.minSpacing then
			return false
		end
	end
	return true
end

local function spawnInZone(biome: string)
	local center = GameConfig.Biomes[biome].zoneCenter
	local reach = GameConfig.World.zoneSize / 2 - 8
	for _ = 1, 8 do
		local position = center + Vector3.new(random:NextNumber(-reach, reach), 1.6, random:NextNumber(-reach, reach))
		if isClear(position) then
			spawnEgg(biome, position, 0)
			return
		end
	end
end

local function rollSpecies(biome: string): string
	local total = 0
	for _, species in GameConfig.Species do
		if species.biome == biome then
			total += species.weight
		end
	end
	local roll = random:NextNumber(0, total)
	local chosen = ""
	for id, species in GameConfig.Species do
		if species.biome == biome and species.weight > 0 then
			chosen = id
			roll -= species.weight
			if roll <= 0 then
				break
			end
		end
	end
	return chosen
end

function EggService.hasRoom(profile: Types.Profile): boolean
	return #profile.eggs < EconomyRules.basketCapacity(ZooMath.upgrade(profile, "Basket"))
end

function EggService.give(player: Player, profile: Types.Profile, kind: string, species: string)
	table.insert(profile.eggs, { id = DataService.nextId(profile, "E"), kind = kind, species = species })
	StateSync.mark(player, "eggs")
end

local function isFirstHatch(profile: Types.Profile): boolean
	return next(profile.discovered) == nil and #profile.incubator == 0
end

local function pickEgg(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	local egg = wild[payload.egg]
	if not egg then
		return false, "Someone already found that egg."
	end
	if egg.ownerId ~= 0 and egg.ownerId ~= player.UserId then
		return false, "That gift egg belongs to a new zookeeper."
	end
	if not Characters.isNear(player, egg.position, config.pickupRange) then
		return false, "Get a little closer to the egg."
	end
	local biome = GameConfig.Biomes[egg.biome]
	if ZooMath.level(profile) < biome.unlockLevel then
		return false, `{egg.biome} eggs unlock at zoo level {biome.unlockLevel}.`
	end
	if not EggService.hasRoom(profile) then
		return false, "Your egg basket is full. Hatch some eggs or upgrade it."
	end
	local species = if egg.ownerId ~= 0 then GameConfig.Start.starterEggSpecies else rollSpecies(egg.biome)
	removeEgg(payload.egg)
	EggService.give(player, profile, egg.biome, species)
	return true, `You found a {egg.biome} egg!`
end

local function incubate(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	if #profile.incubator >= config.incubatorSlots then
		return false, "The incubator is full."
	end
	for index, egg in profile.eggs do
		if egg.id == payload.egg then
			local seconds = if isFirstHatch(profile)
				then GameConfig.Start.starterHatchSeconds
				else EconomyRules.hatchSeconds(egg.kind, ZooMath.upgrade(profile, "Incubator"))
			table.remove(profile.eggs, index)
			table.insert(profile.incubator, {
				id = egg.id,
				kind = egg.kind,
				species = egg.species,
				startedAt = os.time(),
				readyAt = os.time() + math.ceil(seconds),
			})
			StateSync.mark(player, "eggs", "incubator")
			return true, "Warming up nicely."
		end
	end
	return false, "That egg is not in your basket."
end

local function discover(player: Player, profile: Types.Profile, speciesId: string): boolean
	local before = profile.discovered[speciesId] or 0
	profile.discovered[speciesId] = before + 1
	StateSync.mark(player, "discovered")
	if before > 0 then
		return false
	end
	local rarity = GameConfig.Rarities[GameConfig.Species[speciesId].rarity]
	Wallet.addCoins(player, profile, rarity.discoverCoins, "Discovery")
	Wallet.addXp(player, profile, rarity.discoverXp)
	return true
end

local function hatch(player: Player, profile: Types.Profile, payload: any): (boolean, string, any?)
	for index, egg in profile.incubator do
		if egg.id == payload.egg then
			if os.time() < egg.readyAt then
				return false, "Not quite ready yet."
			end
			if #profile.creatures >= GameConfig.Creatures.barnCapacity then
				return false, "Your barn is full. Release a creature first."
			end
			table.remove(profile.incubator, index)
			local creature: Types.Creature = {
				id = DataService.nextId(profile, "C"),
				species = egg.species,
				growth = 0,
				comfortSum = 0,
				exposure = {},
				morph = "",
				slot = 0,
				locked = false,
				breedReadyAt = 0,
			}
			table.insert(profile.creatures, creature)
			StateSync.mark(player, "incubator", "creatures")
			Wallet.addXp(player, profile, GameConfig.Xp.hatch)
			local isNew = discover(player, profile, egg.species)
			EggService.hatched.fire(player, egg.species, isNew)
			local name = GameConfig.Species[egg.species].name
			return true, `{name} hatched!`, { species = egg.species, isNew = isNew, creature = creature.id }
		end
	end
	return false, "That egg is not in the incubator."
end

local function giveStarterEgg(player: Player, profile: Types.Profile)
	local plot = PlotService.plotOf(player)
	if plot and isFirstHatch(profile) and #profile.eggs == 0 then
		spawnEgg("Meadow", PlotLayout.point(plot, PlotLayout.StarterEgg + Vector3.new(0, 1.6, 0)), player.UserId)
	end
end

local function removeGiftEggs(player: Player)
	for id, egg in table.clone(wild) do
		if egg.ownerId == player.UserId then
			removeEgg(id)
		end
	end
end

function EggService.start()
	DataService.loaded.connect(giveStarterEgg)
	Players.PlayerRemoving:Connect(removeGiftEggs)
	Router.on("PickEgg", { physical = true }, pickEgg)
	Router.on("Incubate", { atPlot = true }, incubate)
	Router.on("Hatch", { atPlot = true }, hatch)

	for biome in GameConfig.Biomes do
		counts[biome] = 0
		for _ = 1, config.perZone do
			spawnInZone(biome)
		end
	end
	task.spawn(function()
		while true do
			task.wait(config.respawnSeconds)
			for biome, count in counts do
				if count < config.perZone then
					spawnInZone(biome)
				end
			end
		end
	end)
end

return EggService
