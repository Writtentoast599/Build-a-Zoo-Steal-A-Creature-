--!nocheck
-- Script cost of a full server: six full zoos, one client watching. Engine cost is not included.

local Bot = require("./harness/bot")
local Instances = require("./harness/instances")
local Scheduler = require("./harness/scheduler")
local World = require("./harness/world")

local world = World.new()
world:run(1)
local ids = {}
for id in world:shared("GameConfig").Species do
	table.insert(ids, id)
end
local bots = {}
for index = 1, 6 do
	local bot = Bot.new(world, `P{index}`, 500 + index, { client = index == 1 })
	world:run(1)
	local profile = bot:profile()
	profile.xp, profile.tutorialStep = 36100, 9
	for slot = 1, 8 do
		profile.enclosures[tostring(slot)] = { biome = "Meadow", level = 4, warmth = 5, greenery = 6, water = 3 }
		for place = 1, 3 do
			table.insert(profile.creatures, {
				id = `S{slot}{place}`, species = ids[(slot * 3 + place) % #ids + 1], growth = 0, comfortSum = 0,
				exposure = {}, morph = "", slot = slot, locked = false, breedReadyAt = 0,
			})
		end
	end
	world:asServer(function()
		world:module("Services/PlotService").publishAll(bot.player, profile)
	end)
	world:module("Net/StateSync").markAll(bot.player)
	bots[index] = bot
end
world:run(40)

local peer = bots[1].peer
local function time(label, count, run)
	local started = os.clock()
	for _ = 1, count do
		run()
	end
	print(string.format("%-34s %8.1f microseconds", label, (os.clock() - started) / count * 1e6))
end

local ZooMath = world:module("Services/ZooMath")
local Calendar = world:shared("Rules/Calendar")
local profile = bots[1]:profile()
time("Calendar.boosts", 2000, function()
	Calendar.boosts(1798500000)
end)
time("one zoo: incomeRate", 500, function()
	ZooMath.incomeRate(profile)
end)
time("server: 1 second, 6 zoos", 60, function()
	Scheduler.advance(1)
end)
for _, name in { "CreatureRenderer", "EggRenderer", "VisitorRenderer", "ShowcaseRenderer", "EnclosureRenderer" } do
	local renderer = peer.require(world.clientScript.World:FindFirstChild(name))
	if renderer.update then
		local movers = peer.require(world.clientScript.World.Movers)
		time(`client frame: {name}`, 500, function()
			if name == "EggRenderer" or name == "ShowcaseRenderer" then
				renderer.update(1)
			else
				renderer.update(1 / 60, 1)
			end
			movers.flush()
		end)
	end
	if renderer.cull then
		time(`client twice a second: {name}`, 200, renderer.cull)
	end
end
time("client frame: everything", 500, function()
	peer.renderStepped:Fire(1 / 60)
end)
local parts = 0
for _, item in peer.services.Workspace:GetDescendants() do
	if item:IsA("BasePart") then
		parts += 1
	end
end
print(`parts drawn by one client: {parts}, instances alive in total: {Instances.count}`)
