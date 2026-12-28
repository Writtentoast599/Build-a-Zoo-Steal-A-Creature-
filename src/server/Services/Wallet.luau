--!strict
-- The only code that changes coins, ribbons or XP.

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local LevelRules = require(Shared.Rules.LevelRules)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local Telemetry = require(script.Parent.Telemetry)

local Wallet = {}

Wallet.levelUp = Signal.new() :: Signal.Signal<Player, Types.Profile, number>

local caps = GameConfig.Income

function Wallet.addCoins(player: Player, profile: Types.Profile, amount: number, reason: string)
	local whole = math.floor(amount)
	if whole <= 0 or whole ~= whole then
		return
	end
	profile.coins = math.min(caps.coinSanityCap, profile.coins + whole)
	StateSync.mark(player, "coins")
	Telemetry.economy(player, true, "Coins", whole, profile.coins, reason)
end

function Wallet.addRibbons(player: Player, profile: Types.Profile, amount: number, reason: string)
	local whole = math.floor(amount)
	if whole <= 0 then
		return
	end
	profile.ribbons = math.min(caps.ribbonSanityCap, profile.ribbons + whole)
	StateSync.mark(player, "ribbons")
	Telemetry.economy(player, true, "Ribbons", whole, profile.ribbons, reason)
end

function Wallet.spendCoins(player: Player, profile: Types.Profile, cost: number, reason: string): boolean
	if not (cost >= 0) or profile.coins < cost then
		return false
	end
	profile.coins -= cost
	StateSync.mark(player, "coins")
	Telemetry.economy(player, false, "Coins", cost, profile.coins, reason)
	return true
end

function Wallet.spendRibbons(player: Player, profile: Types.Profile, cost: number, reason: string): boolean
	if not (cost >= 0) or profile.ribbons < cost then
		return false
	end
	profile.ribbons -= cost
	StateSync.mark(player, "ribbons")
	Telemetry.economy(player, false, "Ribbons", cost, profile.ribbons, reason)
	return true
end

function Wallet.addXp(player: Player, profile: Types.Profile, amount: number)
	local before = LevelRules.levelFor(profile.xp)
	profile.xp += amount
	local after = LevelRules.levelFor(profile.xp)
	StateSync.mark(player, "xp")
	for level = before + 1, after do
		Wallet.addCoins(player, profile, GameConfig.Levels.levelUpCoins * level, "LevelUp")
		Wallet.levelUp.fire(player, profile, level)
	end
	if after > before then
		StateSync.effect(player, "levelUp", `Zoo level {after}!`, "good", { level = after })
	end
end

return Wallet
