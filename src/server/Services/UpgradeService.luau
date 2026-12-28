--!strict
-- Permanent zoo upgrades bought with coins.

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local EconomyRules = require(Shared.Rules.EconomyRules)
local Router = require(script.Parent.Parent.Net.Router)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local Wallet = require(script.Parent.Wallet)
local ZooMath = require(script.Parent.ZooMath)

local UpgradeService = {}

function UpgradeService.start()
	Router.on("BuyUpgrade", { atPlot = true }, function(player, profile, payload)
		local definition = GameConfig.Upgrades[payload.upgrade]
		local level = ZooMath.upgrade(profile, payload.upgrade)
		if level >= definition.maxLevel then
			return false, `{definition.name} is already at its best.`
		end
		if not Wallet.spendCoins(player, profile, EconomyRules.upgradeCost(payload.upgrade, level), "Upgrade") then
			return false, "Not enough coins yet."
		end
		profile.upgrades[payload.upgrade] = level + 1
		StateSync.mark(player, "upgrades", "creatures", "incomeRate", "tillCap")
		Wallet.addXp(player, profile, GameConfig.Xp.upgrade * (level + 1))
		return true, `{definition.name} is now level {level + 1}!`
	end)
end

return UpgradeService
