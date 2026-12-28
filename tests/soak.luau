--!nocheck
-- Ten minutes with a full server, watching for leaks and slow frames.

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Bot = require("./harness/bot")
local Check = require("./harness/check")
local Instances = require("./harness/instances")
local Scheduler = require("./harness/scheduler")
local World = require("./harness/world")

local V = roblox.Vector3.new

local function settle(bot, index)
	local profile = bot:profile()
	profile.xp, profile.coins, profile.tutorialStep = 36100, 1e6, 9
	local biomes = { "Meadow", "Lagoon", "Desert", "Frost" }
	local config = bot.world:shared("GameConfig")
	local ids = {}
	for id in config.Species do
		table.insert(ids, id)
	end
	for slot = 1, 8 do
		local biome = biomes[(slot + index) % 4 + 1]
		local base = config.Biomes[biome].base
		profile.enclosures[tostring(slot)] = { biome = biome, level = 4, warmth = base.warmth, greenery = base.greenery, water = base.water }
		for place = 1, 3 do
			table.insert(profile.creatures, {
				id = `S{slot}{place}`, species = ids[(slot * 3 + place + index) % #ids + 1], growth = 0, comfortSum = 0,
				exposure = {}, morph = "", slot = slot, locked = false, breedReadyAt = 0,
			})
		end
	end
	bot.world:asServer(function()
		bot.world:module("Services/PlotService").publishAll(bot.player, profile)
	end)
	bot.world:module("Net/StateSync").markAll(bot.player)
end

local function measure()
	-- Luau offers no forced collection, so make garbage through several full cycles
	-- and keep the lowest reading, which is the memory really in use.
	local lowest = math.huge
	for _ = 1, 8 do
		local canary = setmetatable({ {} }, { __mode = "v" })
		while canary[1] do
			for _ = 1, 200 do
				local _ = table.create(64, 0)
			end
			lowest = math.min(lowest, gcinfo())
		end
	end
	return { instances = Instances.count, connections = Instances.liveConnections, kilobytes = lowest }
end

Check.test("no growth over 10 minutes with 6 full zoos", function()
	local world = World.new()
	world:run(1)
	local bots = {}
	for index = 1, 6 do
		bots[index] = Bot.new(world, `P{index}`, 300 + index)
	end
	world:run(5)
	for index, bot in bots do
		settle(bot, index)
	end
	local panels = { "Eggs", "Zoo", "Creatures", "Upgrades", "Breed", "Compete", "Book", "Shop", "Settings" }
	local spots = { V(-200, 0, 60), V(0, 0, 30), V(200, 0, -60), V(-60, 0, 30) }
	local minute = 0
	local function playMinute()
		minute += 1
		for beat = 1, 6 do
			for index, bot in bots do
				-- Bots teleport nowhere; they stroll, open menus, collect and compete.
				world.goals[bot.player] = spots[(minute + beat + index) % #spots + 1]
				local interface = bot.peer.require(world.clientScript.UI.Interface)
				Scheduler.runAs(bot.peer, function()
					interface.openPanel(panels[(minute * 6 + beat + index) % #panels + 1])
				end)
				bot:requestQuietly("EnterExhibition", { creature = "S11" })
				if beat == 6 then
					bot:requestQuietly("GoHome", {})
				end
			end
			world:run(10, 1 / 20)
			for _, bot in bots do
				bot.peer.binds.ZooBack("", roblox.Enum.UserInputState.Begin)
			end
		end
	end
	for _ = 1, 4 do
		playMinute() -- pools and caches fill up, babies become adults
	end
	local before = measure()
	for _ = 1, 10 do
		playMinute()
	end
	local after = measure()
	print(`      instances {before.instances} -> {after.instances}, connections {before.connections} -> {after.connections}, memory {math.floor(before.kilobytes)} -> {math.floor(after.kilobytes)} KB`)
	assert(after.instances < before.instances * 1.1, "instances grew")
	assert(after.connections < before.connections * 1.1, "connections grew")
	assert(after.kilobytes < before.kilobytes * 1.15, "memory grew")
	Check.clean(world)

	for _, bot in bots do
		bot:leave()
	end
	world:run(5)
	local plots = world.services.ReplicatedStorage.ZooWorld.Plots
	for _, plot in plots:GetChildren() do
		Check.equal(plot:GetAttribute("OwnerId"), 0, "plot is free again")
		Check.equal(#plot.Creatures:GetChildren(), 0, "no creatures left behind")
	end
end)

process.exit(if Check.finish() then 0 else 1)
