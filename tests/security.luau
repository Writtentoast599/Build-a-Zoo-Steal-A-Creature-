--!nocheck
-- What an exploiter, a bad network and a failing data store can and cannot do.

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Bot = require("./harness/bot")
local Check = require("./harness/check")
local Scheduler = require("./harness/scheduler")
local World = require("./harness/world")

local V = roblox.Vector3.new

local function start(options)
	local world = World.new(options)
	world:run(1)
	return world
end

local function adult(id, species)
	return {
		id = id, species = species or "CloverBunny", growth = 1, comfortSum = 0.8, exposure = {},
		morph = "", slot = 0, locked = false, breedReadyAt = 0,
	}
end

local function meadow()
	return { biome = "Meadow", level = 1, warmth = 5, greenery = 6, water = 3 }
end

-- Puts a player at level 10 with an adult on show in slot 1.
local function prepare(bot)
	local profile = bot:profile()
	profile.xp, profile.tutorialStep = 8100, 9
	profile.discovered.CloverBunny = 1
	profile.enclosures["1"] = meadow()
	local creature = adult("C500")
	creature.slot = 1
	table.insert(profile.creatures, creature)
	bot.world:asServer(function()
		bot.world:module("Services/PlotService").publishAll(bot.player, profile)
	end)
	bot.world:module("Net/StateSync").markAll(bot.player)
	bot.world:run(1)
	return profile
end

Check.test("spamming every remote at 50x speed changes nothing", function()
	local world = start()
	local bot = Bot.new(world, "Eve", 201)
	world:run(3)
	local actions = world:shared("Net/Actions")
	local names = {}
	for name in actions do
		table.insert(names, name)
	end
	local junk = {
		nil, "text", 5, {}, { slot = 1 }, { slot = 1, biome = "Meadow", price = -1 }, { egg = "W1" }, { creature = "C1", slot = 0 },
		{ creature = "C1", locked = "yes" }, { first = "C1", second = "C1" }, { upgrade = "VisitorCenter", level = 10 },
		{ slot = 1, dial = "warmth", value = 1e9 }, { owner = 1, creature = "C1" }, { code = "FREECOINS" }, { cosmetic = "RoyalStyle" },
	}
	local before = World.transmit(bot:profile())
	-- 250 requests a second for 10 seconds; the budget is 15 a second.
	for _ = 1, 100 do
		for index = 1, 25 do
			bot:requestQuietly(names[math.random(#names)], junk[index % 15 + 1])
		end
		world:run(0.1)
	end
	bot:requestQuietly("NotAThing", {})
	bot:requestQuietly({ "table" }, {})
	world:run(1)
	assert(world.requests > 2000, "the spam arrived")
	local after = bot:profile()
	for _, key in { "coins", "ribbons", "xp", "till", "lifetimeCoins" } do
		Check.equal(after[key], before[key], key)
	end
	Check.equal(#after.creatures + #after.eggs + #after.incubator, 0, "belongings")
	Check.equal(next(after.owned), nil, "cosmetics")
	Check.equal(next(after.upgrades), nil, "upgrades")
	Check.clean(world)
end)

Check.test("valid requests at 50x speed are still paid for exactly once", function()
	local world = start()
	local bot = Bot.new(world, "Eve", 202)
	world:run(3)
	bot:profile().coins = 200
	for _ = 1, 200 do
		bot:requestQuietly("BuyUpgrade", { upgrade = "VisitorCenter" })
		bot:requestQuietly("BuildEnclosure", { slot = 1, biome = "Meadow" })
		bot:requestQuietly("RedeemCode", { code = "welcomezoo" })
	end
	world:run(3)
	local profile = bot:profile()
	local rules = world:shared("Rules/EconomyRules")
	local spent = 0
	for level = 0, (profile.upgrades.VisitorCenter or 0) - 1 do
		spent += rules.upgradeCost("VisitorCenter", level)
	end
	if profile.enclosures["1"] then
		spent += rules.enclosureCost(0, "Meadow")
	end
	Check.equal(profile.coins, 200 + 100 - spent, "coins after one code and real purchases")
	Check.equal(profile.ribbons, 5, "ribbons from one code")
	Check.clean(world)
end)

Check.test("distance, level and ownership are checked", function()
	local world = start()
	local bot = Bot.new(world, "Eve", 203)
	world:run(3)
	local far
	for _, egg in world.services.ReplicatedStorage.ZooWorld.Eggs:GetChildren() do
		if egg:GetAttribute("Biome") == "Frost" then
			far = egg
		end
	end
	for _, egg in world.services.ReplicatedStorage.ZooWorld.Eggs:GetChildren() do
		if egg:GetAttribute("Biome") == "Meadow" and egg:GetAttribute("OwnerId") == 0 then
			Check.equal(bot:request("PickEgg", { egg = egg.Name }).ok, false, "egg out of reach")
			break
		end
	end
	bot:walkTo(far:GetAttribute("Position"))
	local result = bot:request("PickEgg", { egg = far.Name })
	Check.equal(result.message, "Frost eggs unlock at zoo level 8.")
	Check.equal(bot:request("BuildEnclosure", { slot = 1, biome = "Meadow" }).message, "Go back to your zoo to do that.")
	Check.equal(bot:request("Collect").ok, false, "collecting from afar")
	bot:request("GoHome")
	world:run(1)
	Check.equal(bot:request("BuildEnclosure", { slot = 8, biome = "Meadow" }).ok, false, "locked slot")
	Check.equal(bot:request("BuildEnclosure", { slot = 1, biome = "Frost" }).ok, false, "locked habitat")
	Check.equal(bot:request("BuildEnclosure", { slot = 1, biome = "Meadow" }).ok, true, "a fair request works")
	Check.equal(bot:request("EquipCosmetic", { cosmetic = "RoyalStyle" }).ok, false, "unowned cosmetic")
	Check.equal(bot:request("BorrowToggle", { open = true }).ok, false, "borrowing before its level")
	Check.clean(world)
end)

Check.test("clients never learn what is inside an egg", function()
	local world = start()
	local bot = Bot.new(world, "Eve", 204)
	world:run(3)
	table.insert(bot:profile().eggs, { id = "E9", kind = "Mystery", species = "GardenTitan" })
	world:module("Net/StateSync").markAll(bot.player)
	world:run(1)
	local store = bot.peer.require(world.clientScript.Core.Store)
	Check.equal(store.get().eggs[1].kind, "Mystery")
	Check.equal(store.get().eggs[1].species, nil, "species")
	Check.equal(store.get().receipts, nil, "receipts")
end)

Check.test("teleporting pauses interactions and ends a borrow", function()
	local world = start()
	local bot = Bot.new(world, "Eve", 205)
	world:run(3)
	prepare(bot)
	local egg = world.services.ReplicatedStorage.ZooWorld.Eggs:GetChildren()[1]
	bot:teleport(egg:GetAttribute("Position"))
	world:run(0.6)
	Check.equal(bot:request("PickEgg", { egg = egg.Name }).ok, false, "egg grabbed by teleport")
	world:run(4)
	bot:teleport(world:shared("GameConfig").World.miniZooCenter + V(8, 3, 0))
	world:run(4)
	Check.equal(bot:request("PracticeStart").ok, true, "practice starts")
	bot:teleport(world:shared("Rules/PlotLayout").point(bot.player:GetAttribute("Plot"), V(0, 3, 0)))
	world:run(1)
	Check.equal(bot.player:GetAttribute("CarrySpecies"), nil, "the borrow ended")
	Check.equal(bot:profile().ribbons, 0, "ribbons")
	Check.clean(world)
end)

Check.test("walking, jumping home and respawning never look like cheating", function()
	local world = start()
	local bot = Bot.new(world, "Ada", 206)
	world:run(3)
	local jumps = 0
	world:module("Net/MovementGuard").jumped.connect(function()
		jumps += 1
	end)
	bot:walkTo(V(-200, 0, 50))
	bot:request("GoHome")
	world:run(2)
	bot.player.Character.Humanoid.Health = 0
	bot.player.Character.Humanoid.Died:Fire()
	world:run(6)
	assert(bot.player.Character.Humanoid.Health > 0, "respawned")
	bot:walkTo(V(100, 0, 0))
	Check.equal(jumps, 0, "false alarms")
end)

Check.test("a save is owned by one server at a time", function()
	local backend = World.backend()
	local one = start({ backend = backend, name = "one" })
	local bot = Bot.new(one, "Ada", 207)
	one:run(3)
	bot:profile().coins = 777
	local two = start({ backend = backend, name = "two" })
	local twin = Bot.new(two, "Ada", 207)
	two:run(3)
	Check.equal(twin:profile(), nil, "the second server waits")
	bot:leave()
	two:run(8)
	Check.equal(twin:profile().coins, 777, "coins after a clean hand-over")
	Check.clean(two)
end)

Check.test("a crashed server's lock expires, and the old server cannot overwrite", function()
	local backend = World.backend()
	local one = start({ backend = backend, name = "one" })
	local bot = Bot.new(one, "Ada", 208)
	one:run(3)
	bot:profile().coins = 500
	one:asServer(function()
		one:module("Data/DataService").saveNow(bot.player)
	end)
	one:run(1)
	-- The server freezes: age its lock instead of running it.
	backend.stores.ZooProfiles_v1.Player_208.lock.at -= 1000
	local two = start({ backend = backend, name = "two" })
	local twin = Bot.new(two, "Ada", 208)
	two:run(3)
	Check.equal(twin:profile().coins, 500, "loaded after the crash")
	twin:profile().coins = 900
	two:asServer(function()
		two:module("Data/DataService").saveNow(twin.player)
	end)
	two:run(1)
	bot:profile().coins = 1
	bot:leave()
	Check.equal(backend.stores.ZooProfiles_v1.Player_208.data.coins, 900, "the newer save wins")
end)

Check.test("failing data stores are retried and never reset a zoo", function()
	local backend = World.backend()
	local world = start({ backend = backend })
	local bot = Bot.new(world, "Ada", 209)
	world:run(3)
	bot:profile().coins = 4321
	backend.failures = 3
	bot:leave()
	world:run(20)
	Check.equal(backend.stores.ZooProfiles_v1.Player_209.data.coins, 4321, "saved on a retry")
	backend.failures = 1000
	local again = Bot.new(world, "Ada", 209)
	world:run(400)
	Check.equal(again:profile(), nil, "no zoo is opened without its save")
	assert(string.find(again.player:GetAttribute("Kicked"), "Nothing is lost"), "a kind message")
	backend.failures = 0
	Check.equal(backend.stores.ZooProfiles_v1.Player_209.data.coins, 4321, "the save is untouched")
end)

Check.test("shutdown saves everyone", function()
	local backend = World.backend()
	local world = start({ backend = backend })
	local bots = {}
	for index = 1, 6 do
		bots[index] = Bot.new(world, `P{index}`, 210 + index)
	end
	world:run(4)
	for index, bot in bots do
		bot:profile().coins = 1000 + index
	end
	backend.failures = 4
	world:close()
	world:run(25)
	for index = 1, 6 do
		local record = backend.stores.ZooProfiles_v1[`Player_{210 + index}`]
		Check.equal(record.data.coins, 1000 + index, `player {index}`)
		Check.equal(record.lock, nil, "the lock is released")
	end
end)

Check.test("receipts pay once, and only when saved", function()
	local backend = World.backend()
	local world = start({ backend = backend })
	local config = world:shared("GameConfig")
	config.Products.StarlightDisplay.id = 555
	config.Products.ConfettiParade.id = 556
	local bot = Bot.new(world, "Ada", 220)
	world:run(3)
	local process_ = world.services.MarketplaceService.ProcessReceipt
	local receipt = { PlayerId = 220, ProductId = 556, PurchaseId = "R1", CurrencySpent = 25 }
	local answer
	local function send()
		answer = nil
		Scheduler.runAs(world.server, function()
			answer = process_(receipt)
		end)
	end
	backend.failures = 5
	send()
	world:run(40)
	Check.equal(answer.Name, "NotProcessedYet", "while saving fails")
	local parade = world.services.ReplicatedStorage.ZooWorld:GetAttribute("ParadeUntil")
	send()
	world:run(2)
	Check.equal(answer.Name, "PurchaseGranted", "once saved")
	Check.equal(world.services.ReplicatedStorage.ZooWorld:GetAttribute("ParadeUntil"), parade, "one parade")
	receipt = { PlayerId = 220, ProductId = 555, PurchaseId = "R2", CurrencySpent = 25 }
	send()
	world:run(1)
	Check.equal(bot:profile().owned.StarlightDisplay, true, "cosmetic")
	assert(table.find(backend.stores.ZooProfiles_v1.Player_220.data.receipts, "R2"), "the receipt is on disk")
	receipt = { PlayerId = 999, ProductId = 555, PurchaseId = "R3", CurrencySpent = 25 }
	send()
	Check.equal(answer.Name, "NotProcessedYet", "absent buyer")
	receipt = { PlayerId = 220, ProductId = 0, PurchaseId = "R4", CurrencySpent = 25 }
	send()
	Check.equal(answer.Name, "NotProcessedYet", "unknown product")
end)

Check.test("a forged game pass event grants nothing", function()
	local world = start()
	world:shared("GameConfig").GamePasses.ArchitecturePack.id = 777
	local bot = Bot.new(world, "Eve", 221)
	world:run(3)
	world.services.MarketplaceService.PromptGamePassPurchaseFinished:Fire(bot.player, 777, true)
	world:run(20)
	Check.equal(bot:profile().owned.RoyalStyle, nil, "forged purchase")
	world.passes["221:777"] = true
	world.services.MarketplaceService.PromptGamePassPurchaseFinished:Fire(bot.player, 777, true)
	world:run(2)
	Check.equal(bot:profile().owned.RoyalStyle, true, "real purchase")
end)

Check.test("Studio without data store access still plays", function()
	local world = start({ studio = true, backend = { stores = {}, failures = 1e9, writes = 0 } })
	local bot = Bot.new(world, "Ada", 222)
	world:run(3)
	assert(bot:profile(), "profile")
	Check.clean(world)
end)

-- Shared by the competition tests below.
local function duo()
	local world = start()
	local ada, ben = Bot.new(world, "Ada", 230), Bot.new(world, "Ben", 231)
	world:run(3)
	prepare(ada)
	prepare(ben)
	return world, ada, ben, world:shared("Rules/PlotLayout")
end

Check.test("borrowing needs both switches, an adult and no lock", function()
	local world, ada, ben, layout = duo()
	local sign = layout.signCFrame(ada.player:GetAttribute("Plot"), 1).Position
	ben:walkTo(sign)
	local ask = { owner = 230, creature = "C500" }
	Check.equal(ben:request("BorrowStart", ask).ok, false, "both closed")
	ben:request("BorrowToggle", { open = true })
	Check.equal(ben:request("BorrowStart", ask).message, "This zoo is not part of borrowing challenges.")
	ada:request("BorrowToggle", { open = true })
	ada:request("LockCreature", { creature = "C500", locked = true })
	world:run(2)
	assert(string.find(ben:request("BorrowStart", ask).message, "locked"), "locked")
	ada:request("LockCreature", { creature = "C500", locked = false })
	world:run(2)
	assert(ben:findPrompt("Borrow", "Clover Bunny"), "the prompt is offered")
	Check.equal(ben:request("BorrowStart", ask).ok, true, "allowed")
	Check.equal(ben.player.Character.Humanoid.WalkSpeed, 15, "slowed while carrying")
	Check.equal(ben:request("GoHome").ok, false, "no teleporting home")

	local coins, ribbons = ada:profile().coins, ben:profile().ribbons
	ben:walkTo(layout.point(ben.player:GetAttribute("Plot"), layout.Gate))
	world:run(1)
	Check.equal(ben:profile().ribbons, ribbons + 4, "the borrower's prize")
	assert(ada:profile().coins >= coins + 50 * 9, "the owner is thanked")
	Check.equal(#ada:profile().creatures, 1, "the owner keeps the creature")
	Check.equal(#ben:profile().creatures, 1, "the borrower's own creatures are unchanged")
	local plot = world.services.ReplicatedStorage.ZooWorld.Plots:FindFirstChild(`Plot{ben.player:GetAttribute("Plot")}`)
	Check.equal(plot:GetAttribute("GuestSpecies"), "CloverBunny", "guest on show")
	world:run(185)
	Check.equal(plot:GetAttribute("GuestSpecies"), nil, "guest went home")
	Check.clean(world)
end)

Check.test("the keeper can reclaim, and leaving mid-borrow is harmless", function()
	local world, ada, ben, layout = duo()
	ada:request("BorrowToggle", { open = true })
	ben:request("BorrowToggle", { open = true })
	ben:walkTo(layout.signCFrame(ada.player:GetAttribute("Plot"), 1).Position)
	Check.equal(ben:request("BorrowStart", { owner = 230, creature = "C500" }).ok, true)
	Check.equal(ada:request("Reclaim", { borrower = 231 }).ok, false, "too far to reclaim")
	ada:walkTo(ben:position())
	ada:prompt("Reclaim")
	Check.equal(ben.player:GetAttribute("CarrySpecies"), nil, "reclaimed")
	Check.equal(ada:profile().ribbons, 2, "the keeper's prize")
	assert(string.find(ben:request("BorrowStart", { owner = 230, creature = "C500" }).message, "Rest"), "cooldown")
	world:run(245)
	Check.equal(ben:request("BorrowStart", { owner = 230, creature = "C500" }).ok, true, "after the cooldown")
	ada:leave()
	Check.equal(ben.player:GetAttribute("CarrySpecies"), nil, "ended when the keeper left")
	Check.equal(#world.backend.stores.ZooProfiles_v1.Player_230.data.creatures, 1, "saved with its creature")
	Check.clean(world)
end)

Check.test("the warden patrols, chases and catches; a clean run wins", function()
	local world, ada, ben, layout = duo()
	local center = world:shared("GameConfig").World.miniZooCenter
	local warden = world.services.ReplicatedStorage.ZooWorld.Warden
	ada:walkTo(V(90, 0, -210), 60)
	ada:walkTo(center + V(3, 0, 0), 60)
	ada:prompt("Borrow", "Practice")
	local seen = {}
	for _ = 1, 100 do
		world:run(0.2)
		seen[warden:GetAttribute("State")] = true
	end
	assert(seen.Alert and seen.Chase and seen.Return, "all states were visited")
	Check.equal(ada.player:GetAttribute("CarrySpecies"), nil, "standing still gets you caught")
	world:run(20)
	Check.equal(warden:GetAttribute("State"), "Patrol", "back on patrol")

	-- Ben waits for the warden to be on the far side, then runs.
	ben:walkTo(center + V(3, 0, 8), 60)
	local exit = center + V(55, 0, 6)
	while (warden:GetAttribute("Position") - (center + V(-20, 0, -8))).Magnitude > 9 do
		world:run(0.2)
	end
	local ribbons = ben:profile().ribbons
	ben:prompt("Borrow", "Practice")
	ben:walkTo(exit)
	ben:walkTo(V(55, 0, -50))
	ben:walkTo(layout.point(ben.player:GetAttribute("Plot"), layout.Gate))
	world:run(1)
	Check.equal(ben:profile().ribbons, ribbons + 2, "practice prize")
	Check.clean(world)
end)

Check.test("exhibitions rank, pay once and keep weekly score", function()
	local world, ada = duo()
	Check.equal(ada:request("EnterExhibition", { creature = "nope" }).ok, false, "unknown creature")
	Check.equal(ada:request("EnterExhibition", { creature = "C500" }).ok, true)
	world:run(136)
	local ribbons = ada:profile().ribbons
	assert(ribbons >= 2 and ribbons <= 6, `prize {ribbons}`)
	assert(ada:profile().weekly.points >= 3, "weekly points")
	assert(#world.services.ReplicatedStorage.ZooWorld.Exhibition:GetChildren() == 4, "four places are filled")
	world:run(15)
	Check.equal(ada:profile().ribbons, ribbons, "paid once")
	Check.equal(ada:request("EnterExhibition", { creature = "C500" }).ok, true, "the next round opens")
	Check.clean(world)
end)

Check.test("breeding finds hybrids and never misses three times", function()
	local world, ada = duo()
	local profile = ada:profile()
	profile.coins = 1e6
	table.insert(profile.creatures, adult("G1", "DuneGecko"))
	local attempts, worst = 0, 0
	for _ = 1, 40 do
		attempts += 1
		profile.eggs = {}
		for _, creature in profile.creatures do
			creature.breedReadyAt = 0
		end
		world:run(1)
		Check.equal(ada:request("Breed", { first = "C500", second = "G1" }).ok, true)
		if profile.eggs[1].species == "MarigoldJackalope" then
			worst = math.max(worst, attempts)
			attempts = 0
		end
	end
	assert(worst >= 1 and worst <= 3, `longest wait {worst}`)
	Check.equal(ada:request("Breed", { first = "C500", second = "C500" }).ok, false, "with itself")
	world:run(1)
	Check.equal(ada:request("Breed", { first = "C500", second = "G1" }).message, "One of them still needs a rest.")
	Check.clean(world)
end)

process.exit(if Check.finish() then 0 else 1)
