--!strict
-- Permanent zoo upgrades.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local EconomyRules = require(Shared.Rules.EconomyRules)
local Format = require(Shared.Util.Format)
local Net = require(script.Parent.Parent.Parent.Core.Net)
local Store = require(script.Parent.Parent.Parent.Core.Store)
local Audio = require(script.Parent.Parent.Parent.Fx.Audio)
local UIKit = require(script.Parent.Parent.UIKit)
local Window = require(script.Parent.Parent.Window)

return {
	name = "Upgrades",
	icon = "🔧",
	mount = function(parent, cleaner)
		local refreshers: { () -> () } = {}
		for id, definition in GameConfig.Upgrades do
			local card = UIKit.card(parent, 0)
			card.frame.LayoutOrder = definition.order
			local bar = UIKit.bar(card.body, UIKit.Colors.gold)
			local button = UIKit.button(card.actions, "", "good", function()
				if Net.request("BuyUpgrade", { upgrade = id }).ok then
					Audio.play("good")
				end
			end)
			table.insert(refreshers, function()
				local state = Store.get()
				local level = state.upgrades[id] or 0
				local maxed = level >= definition.maxLevel
				local cost = EconomyRules.upgradeCost(id, level)
				card.title.Text = `{definition.name}  {level}/{definition.maxLevel}`
				card.detail.Text = definition.description
				bar.set(level / definition.maxLevel)
				button.setText(if maxed then "Best level" else `Upgrade  🪙 {Format.number(cost)}`)
				button.setEnabled(not maxed and state.coins >= cost)
			end)
		end
		local function render()
			for _, run in refreshers do
				run()
			end
		end
		cleaner.add(Store.watch({ "coins", "upgrades" }, render))
		render()
	end,
} :: Window.Panel
