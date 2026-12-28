--!nocheck
-- Content and maths: is every number in GameConfig reachable, sane and winnable?

local process = require("@lune/process")
local Check = require("./harness/check")
local World = require("./harness/world")

local world = World.new()
world:run(1)
local Config = world:shared("GameConfig")
local CreatureRules = world:shared("Rules/CreatureRules")
local EconomyRules = world:shared("Rules/EconomyRules")
local LevelRules = world:shared("Rules/LevelRules")
local BreedingRules = world:shared("Rules/BreedingRules")
local Calendar = world:shared("Rules/Calendar")
local Format = world:shared("Util/Format")
local Schema = world:shared("Net/Schema")
local Actions = world:shared("Net/Actions")
local ProfileSchema = world:module("Data/ProfileSchema")

Check.test("every species can reach perfect comfort in its own habitat", function()
	for id, species in Config.Species do
		for dial, ideal in species.ideal do
			local low, high = EconomyRules.dialRange(species.biome, dial)
			assert(ideal >= low and ideal <= high, `{id} {dial} {ideal} is outside {low} to {high}`)
		end
		local home = table.clone(species.ideal)
		home.biome = species.biome
		Check.equal(CreatureRules.comfort(id, home), 1, id)
	end
end)

Check.test("every species can be obtained", function()
	for id, species in Config.Species do
		if species.weight == 0 then
			local recipe = assert(BreedingRules.recipeFor(id), `{id} has no recipe`)
			assert(Config.Species[recipe.a] and Config.Species[recipe.b], "parents exist")
			Check.equal(BreedingRules.find(recipe.b, recipe.a), recipe, "parent order does not matter")
		else
			assert(EconomyRules.hatchChance(id) > 0, id)
		end
		assert(Config.Rarities[species.rarity], `{id} rarity`)
	end
end)

Check.test("every special look can be earned by someone", function()
	for name, biome in Config.Biomes do
		local possible = false
		for id, species in Config.Species do
			if species.biome ~= name then
				local creature = { species = id, growth = 1, comfortSum = 0.5, exposure = { [name] = 1 } }
				possible = possible or CreatureRules.morphFor(creature) == biome.morph
			end
		end
		assert(possible, biome.morph)
	end
	Check.equal(CreatureRules.morphFor({ species = "CloverBunny", growth = 1, comfortSum = 0.95, exposure = { Meadow = 1 } }), "Radiant")
	Check.equal(CreatureRules.morphFor({ species = "CloverBunny", growth = 1, comfortSum = 0.6, exposure = { Meadow = 1 } }), "")
end)

Check.test("levels always rise and XP maps back to its level", function()
	for level = 1, Config.Levels.max do
		Check.equal(LevelRules.levelFor(LevelRules.xpFor(level)), level, `level {level}`)
	end
	Check.equal(LevelRules.slotsAt(1), 2)
	Check.equal(LevelRules.slotsAt(Config.Levels.max), 8)
end)

Check.test("numbers and times read well", function()
	Check.equal(Format.number(999.9), "999")
	Check.equal(Format.number(1999), "1.9K")
	Check.equal(Format.number(123456), "123K")
	Check.equal(Format.number(5e15), "5000T")
	Check.equal(Format.time(61), "1:01")
	Check.equal(Format.time(7260), "2h 01m")
end)

Check.test("weeks turn on Monday and weekends boost growth", function()
	local monday = 1798416000 -- Monday 28 December 2026, 00:00 UTC
	assert(Calendar.week(monday) == Calendar.week(monday - 1) + 1, "the week turns at midnight")
	local growthMonday = Calendar.boosts(monday + 20 * 86400 + 86400)
	local growthSunday = Calendar.boosts(monday + 20 * 86400)
	Check.equal(growthSunday, 1.5, "Sunday growth")
	Check.equal(growthMonday, 1, "Monday growth")
end)

Check.test("schemas refuse everything unexpected", function()
	local nan = 0 / 0
	local bad = { nan, math.huge, -math.huge, 1.5, -1, 99, "1", true, {}, "" }
	for _, value in bad do
		assert(not Actions.BuildEnclosure({ slot = value, biome = "Meadow" }), `slot {value}`)
	end
	assert(not Actions.BuildEnclosure({ slot = 1, biome = "Meadow", extra = 1 }), "extra field")
	assert(not Actions.BuildEnclosure({ slot = 1 }), "missing field")
	assert(not Actions.BuildEnclosure(nil), "nil")
	assert(not Actions.Collect("x"), "text payload")
	assert(not Actions.RedeemCode({ code = string.rep("A", 5000) }), "long text")
	assert(not Actions.RedeemCode({ code = "\255\254" }), "broken text")
	assert(not Actions.SaveSettings({ musicVolume = nan }), "partial settings")
	assert(Schema.integer(1, 3)(2) and not Schema.integer(1, 3)(4))
end)

Check.test("migrations run in order and never load a newer save", function()
	local steps = {
		[1] = function(data)
			data.gold, data.coins = nil, data.gold
		end,
		[2] = function(data)
			data.coins *= 10
		end,
	}
	local save = { version = 1, gold = 7 }
	ProfileSchema.migrate(save, steps, 3)
	Check.equal(save.coins, 70)
	Check.equal(save.version, 3)
	assert(not pcall(ProfileSchema.migrate, { version = 9 }, steps, 3), "newer saves are refused")
end)

Check.test("damaged saves are repaired and unknown records are kept", function()
	local profile = ProfileSchema.load({
		version = 1, coins = 0 / 0, xp = "lots", upgrades = { VisitorCenter = 999 },
		creatures = { { id = "C1", species = "Unicorn" }, { id = "C2", species = "CloverBunny", growth = 5, slot = 3 } },
	})
	Check.equal(profile.coins, 0)
	Check.equal(profile.xp, 0)
	Check.equal(profile.upgrades.VisitorCenter, 25)
	Check.equal(#profile.creatures, 1)
	Check.equal(profile.creatures[1].growth, 1)
	Check.equal(profile.creatures[1].slot, 0)
	Check.equal(#profile.quarantine, 1, "the unknown creature is set aside, not deleted")
	assert(profile.settings.graphics == "Auto" and profile.equipped.outfit == "CasualOutfit")
end)

Check.test("paid cosmetics change nothing but looks", function()
	for id, cosmetic in Config.Cosmetics do
		for key in cosmetic do
			assert(table.find({ "order", "kind", "name", "ribbons", "gamePass", "product", "primary", "secondary", "prop" }, key), `{id}.{key}`)
		end
		if cosmetic.gamePass or cosmetic.product then
			assert(cosmetic.ribbons > 0, `{id} can also be earned`)
		end
	end
	for _, product in Config.Products do
		for key in product do
			assert(table.find({ "id", "name", "cosmetic", "parade" }, key), key)
		end
	end
end)

process.exit(if Check.finish() then 0 else 1)
