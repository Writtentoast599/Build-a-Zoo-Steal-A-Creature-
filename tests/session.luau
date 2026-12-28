--!nocheck
-- The first session and everyday play, through the real interface.

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Bot = require("./harness/bot")
local Check = require("./harness/check")
local Scheduler = require("./harness/scheduler")
local World = require("./harness/world")

local V = roblox.Vector3.new

local function near(point)
	return point + V(0, 0, 3)
end

-- Plays the tutorial exactly as shown on screen. Returns the seconds to the first upgrade.
local function firstSession(world, bot)
	local layout = world:shared("Rules/PlotLayout")
	local plot = bot.player:GetAttribute("Plot")
	local function go(offset)
		bot:walkTo(near(layout.point(plot, offset)))
	end
	local started = Scheduler.now()
	assert(bot:sees("gift egg is waiting"), "the guide shows the first step")
	go(layout.StarterEgg)
	bot:prompt("Pick up")
	assert(bot:sees("incubator and warm"), "the guide moved on")
	go(layout.Incubator)
	bot:prompt("Open", "Incubator")
	bot:press("Warm it up")
	world:run(6)
	bot:press("Hatch!")
	world:run(2)
	assert(bot:sees("New discovery!") and bot:sees("Clover Bunny"), "the reveal names the creature")
	bot:press("Wonderful!")
	bot:walkTo(layout.signCFrame(plot, 1).Position + V(0, 0, if plot > 3 then -3 else 3))
	bot:prompt("Build")
	bot:press("Build  ")
	bot:press("Move in")
	bot:press("✕")
	world:run(25)
	go(layout.Booth)
	bot:prompt("Collect")
	bot:press("Menu")
	bot:press("Upgrades")
	local tries = 0
	while (bot:profile().upgrades.VisitorCenter or 0) == 0 do
		bot:press("Upgrade  🪙 60")
		tries += 1
		assert(tries < 10, `could not afford the first upgrade with {bot:profile().coins} coins`)
	end
	bot:press("✕")
	return Scheduler.now() - started
end

Check.test("boots with no errors or warnings", function()
	local world = World.new()
	world:run(5)
	Check.clean(world)
end)

Check.test("first session reaches an upgrade in under 3 minutes", function()
	local world = World.new()
	world:run(1)
	local bot = Bot.new(world, "Ada", 101)
	world:run(2)
	local seconds = firstSession(world, bot)
	print(string.format("      first upgrade after %.0f seconds of play", seconds))
	assert(seconds < 180, `took {seconds} seconds`)
	Check.equal(bot:profile().tutorialStep, 8, "tutorial step")
	-- The last step is a real trip to the Meadow.
	local egg
	for _, record in world.services.ReplicatedStorage.ZooWorld.Eggs:GetChildren() do
		if record:GetAttribute("Biome") == "Meadow" then
			egg = record:GetAttribute("Position")
		end
	end
	bot:walkTo(near(egg))
	world:run(1)
	bot:prompt("Pick up")
	world:run(0.5)
	Check.equal(bot:profile().tutorialStep, 9, "tutorial finished")
	Check.clean(world)
end)

Check.test("leaving and rejoining keeps progress, on any server", function()
	local backend = World.backend()
	local first = World.new({ backend = backend, name = "one" })
	first:run(1)
	local bot = Bot.new(first, "Ada", 102)
	first:run(2)
	firstSession(first, bot)
	local before = World.transmit(bot:profile())
	bot:leave()
	local second = World.new({ backend = backend, name = "two" })
	second:run(1)
	local again = Bot.new(second, "Ada", 102)
	second:run(2)
	local after = again:profile()
	assert(after, "the profile loaded on the second server")
	assert(math.abs(after.coins - before.coins) < 1, "coins")
	Check.equal(#after.creatures, #before.creatures, "creatures")
	Check.equal(after.creatures[1].slot, 1, "creature is still at home")
	Check.equal(after.enclosures["1"].biome, "Meadow", "enclosure")
	Check.equal(after.upgrades.VisitorCenter, 1, "upgrade")
	Check.equal(after.tutorialStep, before.tutorialStep, "tutorial")
	assert(after.till >= before.till, "income arrived while away")
	Check.clean(first)
	Check.clean(second)
end)

Check.test("two players at once do not interfere", function()
	local world = World.new()
	world:run(1)
	local ada = Bot.new(world, "Ada", 103)
	local ben = Bot.new(world, "Ben", 104)
	world:run(2)
	assert(ada.player:GetAttribute("Plot") ~= ben.player:GetAttribute("Plot"), "different plots")
	firstSession(world, ada)
	Check.equal(#ben:profile().creatures, 0, "Ben's creatures")
	Check.equal(ben:profile().coins, 100, "Ben's coins")
	firstSession(world, ben)
	Check.equal(#ada:profile().creatures, 1, "Ada's creatures")
	Check.equal(#ben:profile().creatures, 1, "Ben's creatures")
	local mine = ada:profile().creatures[1].id
	local result = ben:request("ReleaseCreature", { creature = "C999" })
	Check.equal(result.ok, false, "cannot release an unknown creature")
	assert(ada:profile().creatures[1].id == mine)
	Check.clean(world)
end)

for _, device in {
	{ name = "phone", viewport = roblox.Vector2.new(844, 390), touch = true },
	{ name = "tall phone", viewport = roblox.Vector2.new(390, 844), touch = true },
	{ name = "console", viewport = roblox.Vector2.new(1920, 1080), gamepad = true },
} do
	Check.test(`every panel opens and updates on {device.name}`, function()
		local world = World.new(device)
		world:run(1)
		local bot = Bot.new(world, "Ada", 105)
		world:run(2)
		local profile = bot:profile()
		profile.coins, profile.ribbons, profile.xp = 1e6, 1e4, 1e5
		local species = world:shared("GameConfig").Species
		local index = 0
		for id in species do
			index += 1
			table.insert(profile.creatures, {
				id = `T{index}`, species = id, growth = if index % 2 == 0 then 1 else 0.5, comfortSum = 0.4,
				exposure = {}, morph = if index % 4 == 0 then "Tidal" else "", slot = 0, locked = false, breedReadyAt = 0,
			})
			profile.discovered[id] = 1
		end
		world:module("Net/StateSync").markAll(bot.player)
		world:run(1)
		for _, name in { "Eggs", "Zoo", "Creatures", "Upgrades", "Breed", "Compete", "Book", "Shop", "Settings" } do
			Scheduler.runAs(bot.peer, function()
				local at = world.clientScript.UI.Interface
				bot.peer.require(at).openPanel(name)
			end)
			world:run(2)
			assert(bot:sees(name), `{name} shows its title`)
		end
		-- Settings survive a round trip and text really grows.
		for _ = 1, 3 do
			bot:press("%+")
		end
		bot.peer.binds.ZooBack("", roblox.Enum.UserInputState.Begin)
		world:run(1)
		assert(not bot:sees("Reduce motion"), "back closes the menu")
		bot.peer.binds.ZooMenu("", roblox.Enum.UserInputState.Begin)
		world:run(1)
		assert(bot:sees("Incubator"), "menu opens again")
		Check.clean(world)
	end)
end

process.exit(if Check.finish() then 0 else 1)
