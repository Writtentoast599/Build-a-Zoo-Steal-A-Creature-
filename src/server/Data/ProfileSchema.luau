--!strict
-- The save format: defaults, migrations and repair.

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local Types = require(Shared.Types)

type Migration = (data: any) -> ()

local ProfileSchema = {}

ProfileSchema.Version = 1

--[[
	MIGRATIONS[n] upgrades a save in place from version n to n + 1.
	When the format changes: raise Version by one and add one function here.
	Version 1 is the launch format, so the list starts empty.
]]
local MIGRATIONS: { [number]: Migration } = {}

function ProfileSchema.defaultSettings(): Types.Settings
	local settings = GameConfig.Settings
	return {
		musicVolume = settings.musicVolume.default,
		sfxVolume = settings.sfxVolume.default,
		sensitivity = settings.sensitivity.default,
		textScale = settings.textScale.default,
		graphics = settings.graphics[1],
		reduceMotion = false,
	}
end

function ProfileSchema.new(): Types.Profile
	return {
		version = ProfileSchema.Version,
		coins = GameConfig.Start.coins,
		ribbons = GameConfig.Start.ribbons,
		xp = 0,
		till = 0,
		eggs = {},
		incubator = {},
		creatures = {},
		enclosures = {},
		upgrades = {},
		discovered = {},
		mastered = {},
		breedFails = {},
		owned = {},
		equipped = table.clone(GameConfig.DefaultCosmetics),
		settings = ProfileSchema.defaultSettings(),
		codes = {},
		receipts = {},
		tutorialStep = 1,
		borrowOpen = false,
		weekly = { week = 0, points = 0, claimed = 0 },
		lifetimeCoins = 0,
		nextId = 1,
		lastSeen = 0,
		quarantine = {},
	}
end

function ProfileSchema.clone(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = ProfileSchema.clone(item)
	end
	return copy
end

-- Raises an error when the save is newer than this server, so it is never overwritten.
function ProfileSchema.migrate(data: any, migrations: { [number]: Migration }, target: number)
	local version = if type(data.version) == "number" then data.version else 1
	if version > target then
		error(`save version {version} is newer than this server ({target})`)
	end
	while version < target do
		local step = migrations[version]
		if not step then
			error(`no migration from version {version}`)
		end
		step(data)
		version += 1
		data.version = version
	end
	data.version = target
end

local function finite(value: any, fallback: number, minimum: number, maximum: number): number
	if type(value) ~= "number" or value ~= value then
		return fallback
	end
	return math.clamp(value, minimum, maximum)
end

-- Adds missing fields and replaces fields of the wrong type.
local function fill(target: any, defaults: any)
	for key, default in defaults do
		if type(target[key]) ~= type(default) then
			target[key] = ProfileSchema.clone(default)
		elseif type(default) == "table" and next(default) ~= nil and type((next(default))) == "string" then
			fill(target[key], default)
		end
	end
end

-- Moves records this build does not understand aside instead of deleting them.
local function keepKnown(list: { any }, quarantine: { any }, kind: string): { any }
	local kept = {}
	for _, item in list do
		if type(item) == "table" and type(item.id) == "string" and GameConfig.Species[item.species] then
			table.insert(kept, item)
		else
			table.insert(quarantine, { kind = kind, item = item })
		end
	end
	return kept
end

function ProfileSchema.repair(data: any): Types.Profile
	fill(data, ProfileSchema.new())
	local income = GameConfig.Income
	data.coins = finite(data.coins, 0, 0, income.coinSanityCap)
	data.ribbons = finite(data.ribbons, 0, 0, income.ribbonSanityCap)
	data.till = finite(data.till, 0, 0, income.coinSanityCap)
	data.xp = finite(data.xp, 0, 0, income.coinSanityCap)
	data.lifetimeCoins = finite(data.lifetimeCoins, 0, 0, income.coinSanityCap)

	data.eggs = keepKnown(data.eggs, data.quarantine, "egg")
	data.incubator = keepKnown(data.incubator, data.quarantine, "incubating")
	data.creatures = keepKnown(data.creatures, data.quarantine, "creature")

	for key, enclosure in data.enclosures do
		if type(enclosure) ~= "table" or not GameConfig.Biomes[enclosure.biome] then
			table.insert(data.quarantine, { kind = "enclosure", key = key, item = enclosure })
			data.enclosures[key] = nil
		end
	end
	for _, creature in data.creatures do
		creature.growth = finite(creature.growth, 0, 0, 1)
		creature.comfortSum = finite(creature.comfortSum, 0, 0, 1)
		creature.breedReadyAt = finite(creature.breedReadyAt, 0, 0, math.huge)
		creature.exposure = if type(creature.exposure) == "table" then creature.exposure else {}
		creature.morph = if type(creature.morph) == "string" then creature.morph else ""
		creature.locked = creature.locked == true
		if type(creature.slot) ~= "number" or not data.enclosures[tostring(creature.slot)] then
			creature.slot = 0
		end
	end
	for name, level in data.upgrades do
		local definition = GameConfig.Upgrades[name]
		if definition then
			data.upgrades[name] = math.floor(finite(level, 0, 0, definition.maxLevel))
		end
	end
	for kind, cosmetic in GameConfig.DefaultCosmetics do
		local equipped = GameConfig.Cosmetics[data.equipped[kind]]
		if not equipped or equipped.kind ~= kind then
			data.equipped[kind] = cosmetic
		end
	end
	return data
end

function ProfileSchema.load(raw: any?): Types.Profile
	if raw == nil then
		return ProfileSchema.new()
	end
	local data = ProfileSchema.clone(raw)
	ProfileSchema.migrate(data, MIGRATIONS, ProfileSchema.Version)
	return ProfileSchema.repair(data)
end

return ProfileSchema
