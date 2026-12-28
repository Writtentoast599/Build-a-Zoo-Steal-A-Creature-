--!strict
-- The heartbeat of every zoo: growth and income, once per second, plus time spent away.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local CreatureRules = require(Shared.Rules.CreatureRules)
local PlotLayout = require(Shared.Rules.PlotLayout)
local Format = require(Shared.Util.Format)
local Types = require(Shared.Types)
local Characters = require(script.Parent.Parent.World.Characters)
local DataService = require(script.Parent.Parent.Data.DataService)
local Router = require(script.Parent.Parent.Net.Router)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local PlotService = require(script.Parent.PlotService)
local Wallet = require(script.Parent.Wallet)
local ZooMath = require(script.Parent.ZooMath)

local ZooSimService = {}

local config = GameConfig.Income
local syncedAt: { [Player]: number } = {}
local boothNotice: { [Player]: boolean } = {}

-- Grows one creature. Returns true when something visible changed.
local function grow(player: Player, profile: Types.Profile, creature: Types.Creature, seconds: number): boolean
	local gain = math.min(1 - creature.growth, ZooMath.growthPerSecond(profile, creature) * seconds)
	if gain <= 0 then
		return false
	end
	local enclosure = ZooMath.enclosure(profile, creature.slot) :: Types.Enclosure
	local stageBefore = CreatureRules.stage(creature.growth)
	creature.comfortSum = math.min(1, creature.comfortSum + ZooMath.comfort(profile, creature) * gain)
	creature.exposure[enclosure.biome] = (creature.exposure[enclosure.biome] or 0) + gain
	creature.growth += gain
	-- Floating point sums can stop a hair short of 1.
	if creature.growth > 0.999999 then
		creature.growth = 1
	end
	local stage = CreatureRules.stage(creature.growth)
	if stage == stageBefore then
		return false
	end
	if stage == "Adult" then
		creature.morph = CreatureRules.morphFor(creature)
		creature.exposure = {}
		profile.mastered[creature.species] = true
		StateSync.mark(player, "mastered")
		Wallet.addXp(player, profile, GameConfig.Xp.adult)
		local look = if creature.morph ~= "" then `{creature.morph} ` else ""
		StateSync.effect(player, "grown", `{look}{GameConfig.Species[creature.species].name} is all grown up!`, "good")
	end
	return true
end

local function step(player: Player, profile: Types.Profile, now: number)
	local changed = false
	for _, creature in profile.creatures do
		if creature.slot > 0 and creature.growth < 1 then
			local sizeBefore = PlotService.publishedSize(creature)
			local newStage = grow(player, profile, creature, config.tickSeconds)
			if newStage or PlotService.publishedSize(creature) ~= sizeBefore then
				PlotService.publishCreature(player, profile, creature)
			end
			changed = changed or newStage
		end
	end

	local rate = ZooMath.incomeRate(profile)
	local cap = ZooMath.tillCap(profile, rate)
	if rate > 0 and profile.till < cap then
		profile.till = math.min(cap, profile.till + rate * config.tickSeconds)
		StateSync.mark(player, "till")
		if profile.till >= cap and not boothNotice[player] then
			boothNotice[player] = true
			StateSync.effect(player, "notice", "Your ticket booth is full. Time to collect!", "info")
		end
	end

	if changed or now - (syncedAt[player] or 0) >= GameConfig.Net.growthSyncSeconds then
		syncedAt[player] = now
		StateSync.mark(player, "creatures", "incomeRate", "tillCap")
	end
end

-- Pays and grows for the time since the last save, at a reduced rate.
local function welcomeBack(player: Player, profile: Types.Profile)
	if profile.lastSeen <= 0 then
		return
	end
	local away = math.clamp(os.time() - profile.lastSeen, 0, config.offlineMaxSeconds)
	local earned = ZooMath.incomeRate(profile) * away * config.offlineRate
	for _, creature in profile.creatures do
		if creature.slot > 0 then
			grow(player, profile, creature, away * config.offlineRate)
		end
	end
	if earned >= 1 then
		profile.till = math.min(config.coinSanityCap, profile.till + earned)
		StateSync.effect(player, "notice", `Welcome back! Visitors left {Format.number(earned)} coins at the booth.`, "good")
	end
end

local function collect(player: Player, profile: Types.Profile): (boolean, string, any?)
	local plot = PlotService.plotOf(player)
	if not plot or not Characters.isNear(player, PlotLayout.point(plot, PlotLayout.Booth), GameConfig.Net.collectRange) then
		return false, "Stand by your ticket booth to collect."
	end
	local amount = math.floor(profile.till)
	if amount < 1 then
		return false, "No tickets sold yet. Give it a moment."
	end
	profile.till -= amount
	profile.lifetimeCoins += amount
	boothNotice[player] = nil
	Wallet.addCoins(player, profile, amount, "Visitors")
	StateSync.mark(player, "till")
	return true, `+{Format.number(amount)} coins`, { amount = amount }
end

function ZooSimService.start()
	DataService.loaded.connect(function(player, profile)
		welcomeBack(player, profile)
		PlotService.publishAll(player, profile)
	end)
	Players.PlayerRemoving:Connect(function(player)
		syncedAt[player] = nil
		boothNotice[player] = nil
	end)
	Router.on("Collect", { physical = true }, collect)
	task.spawn(function()
		while true do
			task.wait(config.tickSeconds)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local profile = DataService.get(player)
				if profile then
					step(player, profile, now)
				end
			end
		end
	end)
end

return ZooSimService
