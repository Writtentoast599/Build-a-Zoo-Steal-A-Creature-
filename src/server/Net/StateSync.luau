--!strict
-- Sends each player the parts of their own state that changed, a few times a second.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.GameConfig)
local Types = require(Shared.Types)
local DataService = require(script.Parent.Parent.Data.DataService)
local ZooMath = require(script.Parent.Parent.Services.ZooMath)

type Builder = (profile: Types.Profile, player: Player) -> any

local StateSync = {}

local dirty: { [Player]: { [string]: boolean } } = {}
local ready: { [Player]: boolean } = {}
local stateRemote: RemoteEvent
local effectRemote: RemoteEvent

local function eggViews(eggs: { Types.Egg }): { Types.EggView }
	local views: { Types.EggView } = {}
	for _, egg in eggs do
		table.insert(views, { id = egg.id, kind = egg.kind })
	end
	return views
end

local function incubatingViews(eggs: { Types.IncubatingEgg }): { Types.IncubatingView }
	local views: { Types.IncubatingView } = {}
	for _, egg in eggs do
		table.insert(views, { id = egg.id, kind = egg.kind, startedAt = egg.startedAt, readyAt = egg.readyAt })
	end
	return views
end

local BUILDERS: { [string]: Builder } = {
	eggs = function(profile)
		return eggViews(profile.eggs)
	end,
	incubator = function(profile)
		return incubatingViews(profile.incubator)
	end,
	creatures = function(profile)
		local views = table.create(#profile.creatures)
		for _, creature in profile.creatures do
			table.insert(views, ZooMath.view(profile, creature))
		end
		return views
	end,
	tillCap = function(profile)
		return ZooMath.tillCap(profile)
	end,
	incomeRate = function(profile)
		return ZooMath.incomeRate(profile)
	end,
	plot = function(_, player)
		return player:GetAttribute("Plot") or 0
	end,
}

-- Copied straight from the profile. Anything not listed is never sent.
local PLAIN = {
	"coins", "ribbons", "xp", "till", "enclosures", "upgrades", "discovered", "mastered",
	"owned", "equipped", "settings", "tutorialStep", "borrowOpen", "weekly",
}

for _, key in PLAIN do
	BUILDERS[key] = function(profile)
		return (profile :: any)[key]
	end
end

function StateSync.mark(player: Player, ...: string)
	local keys = dirty[player]
	if not keys then
		keys = {}
		dirty[player] = keys
	end
	for index = 1, select("#", ...) do
		keys[(select(index, ...))] = true
	end
end

function StateSync.markAll(player: Player)
	ready[player] = true
	for key in BUILDERS do
		StateSync.mark(player, key)
	end
end

function StateSync.effect(player: Player, kind: string, text: string?, tone: string?, data: any?)
	effectRemote:FireClient(player, { kind = kind, text = text, tone = tone, data = data })
end

local function flush(player: Player, keys: { [string]: boolean })
	local profile = DataService.get(player)
	if not profile or not ready[player] then
		return
	end
	local patch = {}
	for key in keys do
		patch[key] = BUILDERS[key](profile, player)
	end
	table.clear(keys)
	stateRemote:FireClient(player, patch)
end

function StateSync.start()
	stateRemote = Instance.new("RemoteEvent")
	stateRemote.Name = "State"
	stateRemote.Parent = ReplicatedStorage
	effectRemote = Instance.new("RemoteEvent")
	effectRemote.Name = "Effect"
	effectRemote.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		dirty[player] = nil
		ready[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(GameConfig.Net.stateFlushSeconds)
			for player, keys in dirty do
				if next(keys) then
					flush(player, keys)
				end
			end
		end
	end)
end

return StateSync
