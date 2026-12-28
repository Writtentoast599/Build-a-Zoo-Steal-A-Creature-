--!strict
-- The client's copy of its own state. Read-only for everyone but the network.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Types = require(Shared.Types)

local Store = {}

local settings = GameConfig.Settings

local state: Types.ClientState = {
	coins = 0,
	ribbons = 0,
	xp = 0,
	till = 0,
	tillCap = 0,
	incomeRate = 0,
	eggs = {},
	incubator = {},
	creatures = {},
	enclosures = {},
	upgrades = {},
	discovered = {},
	mastered = {},
	owned = {},
	equipped = {},
	settings = {
		musicVolume = settings.musicVolume.default,
		sfxVolume = settings.sfxVolume.default,
		sensitivity = settings.sensitivity.default,
		textScale = settings.textScale.default,
		graphics = settings.graphics[1],
		reduceMotion = false,
	},
	tutorialStep = 0, -- 0 until the first sync
	borrowOpen = false,
	weekly = { week = 0, points = 0, claimed = 0 },
	plot = 0,
}

type Watcher = { keys: { [string]: boolean }, run: () -> () }
local watchers: { Watcher } = {}

function Store.get(): Types.ClientState
	return state
end

-- Runs once per update when any listed key changed. Returns a function that stops it.
function Store.watch(keys: { string }, run: () -> ()): () -> ()
	local set: { [string]: boolean } = {}
	for _, key in keys do
		set[key] = true
	end
	local watcher = { keys = set, run = run }
	watchers = table.clone(watchers)
	table.insert(watchers, watcher)
	return function()
		local index = table.find(watchers, watcher)
		if index then
			watchers = table.clone(watchers)
			table.remove(watchers, index)
		end
	end
end

function Store.apply(patch: { [string]: any })
	for key, value in patch do
		(state :: any)[key] = value
	end
	for _, watcher in watchers do
		for key in patch do
			if watcher.keys[key] then
				task.spawn(watcher.run)
				break
			end
		end
	end
end

function Store.creature(id: string): Types.CreatureView?
	for _, creature in state.creatures do
		if creature.id == id then
			return creature
		end
	end
	return nil
end

return Store
