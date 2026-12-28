--!strict
-- Pairs two adults for an egg. The right pair can produce a hybrid.

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local BreedingRules = require(Shared.Rules.BreedingRules)
local EconomyRules = require(Shared.Rules.EconomyRules)
local Types = require(Shared.Types)
local Router = require(script.Parent.Parent.Net.Router)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local EggService = require(script.Parent.EggService)
local Wallet = require(script.Parent.Wallet)
local ZooMath = require(script.Parent.ZooMath)

local BreedingService = {}

local config = GameConfig.Breeding
local random = Random.new()

-- Decides the egg. Matching pairs are guaranteed a hybrid after a few misses.
local function chooseChild(profile: Types.Profile, first: string, second: string): (string, boolean)
	local recipe = BreedingRules.find(first, second)
	if recipe then
		local fails = profile.breedFails[recipe.child] or 0
		if fails >= config.guaranteedAfterFails or random:NextNumber() < config.hybridChance then
			profile.breedFails[recipe.child] = nil
			return recipe.child, true
		end
		profile.breedFails[recipe.child] = fails + 1
	end
	return if random:NextNumber() < 0.5 then first else second, recipe ~= nil
end

local function breed(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	if ZooMath.level(profile) < GameConfig.Levels.breedingLevel then
		return false, `Breeding unlocks at zoo level {GameConfig.Levels.breedingLevel}.`
	end
	local first = ZooMath.creature(profile, payload.first)
	local second = ZooMath.creature(profile, payload.second)
	if not first or not second or first == second then
		return false, "Choose two different creatures."
	end
	if first.growth < 1 or second.growth < 1 then
		return false, "Both creatures must be adults."
	end
	local now = os.time()
	if now < first.breedReadyAt or now < second.breedReadyAt then
		return false, "One of them still needs a rest."
	end
	if not EggService.hasRoom(profile) then
		return false, "Your egg basket is full."
	end
	if not Wallet.spendCoins(player, profile, EconomyRules.breedCost(first.species, second.species), "Breeding") then
		return false, "Not enough coins yet."
	end
	first.breedReadyAt = now + config.cooldownSeconds
	second.breedReadyAt = now + config.cooldownSeconds
	local child, special = chooseChild(profile, first.species, second.species)
	EggService.give(player, profile, "Mystery", child)
	StateSync.mark(player, "creatures")
	Wallet.addXp(player, profile, GameConfig.Xp.breed)
	return true, if special then "These two are a special match! A mystery egg appeared." else "A mystery egg appeared!"
end

function BreedingService.start()
	Router.on("Breed", { atPlot = true }, breed)
end

return BreedingService
