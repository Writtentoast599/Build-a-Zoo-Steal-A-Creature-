--!nocheck
-- A sensible player for two hours: is there always something to reach for?

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Bot = require("./harness/bot")
local Check = require("./harness/check")
local Scheduler = require("./harness/scheduler")
local World = require("./harness/world")

local V = roblox.Vector3.new

local world = World.new()
world:run(1)
local Config = world:shared("GameConfig")
local Economy = world:shared("Rules/EconomyRules")
local Levels = world:shared("Rules/LevelRules")
local Creatures = world:shared("Rules/CreatureRules")
local Breeding = world:shared("Rules/BreedingRules")
local Layout = world:shared("Rules/PlotLayout")
local bot = Bot.new(world, "Ada", 400, { client = false })
world:run(2)
local started = Scheduler.now()
local plot = bot.player:GetAttribute("Plot")
local log = {}

local function minutes()
	return (Scheduler.now() - started) / 60
end

local function note(name)
	if not log[name] then
		log[name] = minutes()
		print(string.format("      %5.1f min  %s", minutes(), name))
	end
end

-- Handles everything that can be done at home. Returns whether anything was bought.
local function manage(profile)
	local bought = false
	local function buy(action, payload)
		if bot:request(action, payload).ok then
			bought = true
		end
	end
	for _, egg in table.clone(profile.incubator) do
		bot:request("Hatch", { egg = egg.id })
	end
	for _, egg in table.clone(profile.eggs) do
		bot:request("Incubate", { egg = egg.id })
	end
	bot:walkTo(Layout.point(plot, Layout.Booth + V(0, 0, 4)))
	bot:request("Collect")

	local level = Levels.levelFor(profile.xp)
	local built = 0
	for _ in profile.enclosures do
		built += 1
	end
	if built < Levels.slotsAt(level) then
		local best
		for biome, definition in Config.Biomes do
			if level >= definition.unlockLevel and (not best or definition.order > Config.Biomes[best].order) then
				best = biome
			end
		end
		buy("BuildEnclosure", { slot = built + 1, biome = best })
	end
	-- The most valuable creatures go on show in the best free space.
	table.sort(profile.creatures, function(a, b)
		return Config.Rarities[Config.Species[a.species].rarity].income > Config.Rarities[Config.Species[b.species].rarity].income
	end)
	for slot, enclosure in profile.enclosures do
		local living = 0
		for _, creature in profile.creatures do
			if creature.slot == tonumber(slot) then
				living += 1
			end
		end
		for _, creature in profile.creatures do
			if living < Config.Enclosures.capacity[enclosure.level] and creature.slot == 0 and Creatures.comfort(creature.species, enclosure) > 0.5 then
				if bot:request("PlaceCreature", { creature = creature.id, slot = tonumber(slot) }).ok then
					living += 1
				end
			end
		end
		if profile.coins > Economy.enclosureUpgradeCost(enclosure.level) * 1.2 and enclosure.level < 5 then
			buy("UpgradeEnclosure", { slot = tonumber(slot) })
		end
	end
	local cheapest, cost
	for id, definition in Config.Upgrades do
		local own = profile.upgrades[id] or 0
		local price = Economy.upgradeCost(id, own)
		if own < definition.maxLevel and (not cost or price < cost) then
			cheapest, cost = id, price
		end
	end
	if cheapest and profile.coins >= cost then
		buy("BuyUpgrade", { upgrade = cheapest })
	end
	-- Try any pair that could make an undiscovered hybrid.
	for _, first in profile.creatures do
		for _, second in profile.creatures do
			local recipe = Breeding.find(first.species, second.species)
			if recipe and not profile.discovered[recipe.child] and first.growth >= 1 and second.growth >= 1 then
				bot:request("Breed", { first = first.id, second = second.id })
			end
		end
	end
	for index = #profile.creatures, 1, -1 do
		local creature = profile.creatures[index]
		if #profile.creatures > 30 and creature.slot == 0 then
			bot:request("ReleaseCreature", { creature = creature.id })
		end
	end
	if profile.creatures[1] then
		bot:request("EnterExhibition", { creature = profile.creatures[1].id })
	end
	return bought
end

local function forage(profile)
	local level = Levels.levelFor(profile.xp)
	local zones = {}
	for biome, definition in Config.Biomes do
		if level >= definition.unlockLevel then
			table.insert(zones, biome)
		end
	end
	local zone = zones[math.random(#zones)]
	while #profile.eggs < Economy.basketCapacity(profile.upgrades.Basket or 0) do
		local best, distance
		for _, record in world.services.ReplicatedStorage.ZooWorld.Eggs:GetChildren() do
			local position = record:GetAttribute("Position")
			local away = (position - bot:position()).Magnitude
			if record:GetAttribute("Biome") == zone and (not best or away < distance) then
				best, distance = record, away
			end
		end
		if not best then
			break
		end
		bot:walkTo(best:GetAttribute("Position"))
		bot:request("PickEgg", { egg = best.Name })
	end
	bot:request("GoHome")
	world:run(1)
end

Check.test("two hours of play never run dry", function()
	bot:walkTo(Layout.point(plot, Layout.StarterEgg))
	bot:request("PickEgg", { egg = bot.world.services.ReplicatedStorage.ZooWorld.Eggs:GetChildren()[37].Name })
	world:run(1)
	local lastPurchase, longestGap, gapAt = 0, 0, 0
	while minutes() < 120 do
		local profile = bot:profile()
		if manage(profile) then
			if minutes() - lastPurchase > longestGap then
				longestGap, gapAt = minutes() - lastPurchase, lastPurchase
			end
			lastPurchase = minutes()
		end
		local level = Levels.levelFor(profile.xp)
		note(`zoo level {level}`)
		for id in profile.discovered do
			note(`first {Config.Species[id].rarity}`)
		end
		local count = 0
		for _ in profile.discovered do
			count += 1
		end
		if count % 6 == 0 and count > 0 then
			note(`{count} species in the Book`)
		end
		if #profile.eggs == 0 then
			forage(profile)
		else
			world:run(15, 0.25)
		end
	end
	local profile = bot:profile()
	print(string.format("      after 2 hours: level %d, %d coins, %d ribbons, longest wait between purchases %.1f min, from minute %.0f", Levels.levelFor(profile.xp), profile.coins, profile.ribbons, longestGap, gapAt))
	for id in Config.Upgrades do
		print(`      {id} {profile.upgrades[id] or 0}`)
	end
	assert(log["zoo level 2"] < 10, "level 2 comes quickly")
	assert(log["zoo level 3"] < 20, "the Lagoon opens in the first sitting")
	assert(Levels.levelFor(profile.xp) < Config.Levels.max, "there is still somewhere to go")
	assert(longestGap < 15, "something to buy at least every 15 minutes")
	Check.clean(world)
end)

process.exit(if Check.finish() then 0 else 1)
