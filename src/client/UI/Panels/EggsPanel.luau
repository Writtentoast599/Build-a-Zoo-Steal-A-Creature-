--!strict
-- The incubator and the egg basket.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local EconomyRules = require(Shared.Rules.EconomyRules)
local Format = require(Shared.Util.Format)
local Types = require(Shared.Types)
local Net = require(script.Parent.Parent.Parent.Core.Net)
local Store = require(script.Parent.Parent.Parent.Core.Store)
local Reveal = require(script.Parent.Parent.Reveal)
local UIKit = require(script.Parent.Parent.UIKit)
local Window = require(script.Parent.Parent.Window)

local function eggName(kind: string): string
	return if kind == "Mystery" then "Mystery egg" else `{kind} egg`
end

local function hatch(id: string)
	local result = Net.request("Hatch", { egg = id })
	if result.ok and result.data then
		Window.hide()
		Reveal.play(result.data.species, result.data.isNew)
	end
end

local function warmingRow(parent: Instance): (egg: Types.IncubatingView) -> UIKit.Row
	return function(egg)
		local card = UIKit.card(parent, 52)
		UIKit.symbol(card.icon, "🥚", 40)
		card.title.Text = eggName(egg.kind)
		local bar = UIKit.bar(card.body, UIKit.Colors.gold)
		local button = UIKit.button(card.actions, "Hatch!", "good", function()
			hatch(egg.id)
		end)
		return {
			frame = card.frame,
			update = function(item: Types.IncubatingView)
				local left = item.readyAt - Workspace:GetServerTimeNow()
				local ready = left <= 0
				card.detail.Text = if ready then "It is wiggling!" else `Ready in {Format.time(left)}`
				bar.set(1 - left / math.max(1, item.readyAt - item.startedAt))
				button.setEnabled(ready)
			end,
		}
	end
end

local function basketRow(parent: Instance): (egg: Types.EggView) -> UIKit.Row
	return function(egg)
		local card = UIKit.card(parent, 52)
		UIKit.symbol(card.icon, "🥚", 40)
		card.title.Text = eggName(egg.kind)
		local button = UIKit.button(card.actions, "Warm it up", "primary", function()
			Net.request("Incubate", { egg = egg.id })
		end)
		return {
			frame = card.frame,
			update = function(item: Types.EggView)
				local state = Store.get()
				local seconds = EconomyRules.hatchSeconds(item.kind, state.upgrades.Incubator or 0)
				card.detail.Text = `Hatches in about {Format.time(seconds)}`
				button.setEnabled(#state.incubator < GameConfig.Eggs.incubatorSlots)
			end,
		}
	end
end

local function idOf(item: any): string
	return item.id
end

return {
	name = "Eggs",
	icon = "🥚",
	mount = function(parent, cleaner)
		local warmingTitle = UIKit.section(parent, "", 1)
		local warming = UIKit.group(parent, 2)
		local basketTitle = UIKit.section(parent, "", 3)
		local basket = UIKit.group(parent, 4)
		local hint = UIKit.text(parent, "Eggs wait in the wild zones past the plaza. Step close to one and pick it up.", 16, { LayoutOrder = 5 })
		local syncWarming = UIKit.keyed(warming, warmingRow(warming))
		local syncBasket = UIKit.keyed(basket, basketRow(basket))

		local function render()
			local state = Store.get()
			warmingTitle.Text = `Incubator  {#state.incubator}/{GameConfig.Eggs.incubatorSlots}`
			basketTitle.Text = `Basket  {#state.eggs}/{EconomyRules.basketCapacity(state.upgrades.Basket or 0)}`
			hint.Visible = #state.eggs == 0
			syncWarming(state.incubator, idOf)
			syncBasket(state.eggs, idOf)
		end
		cleaner.add(Store.watch({ "eggs", "incubator", "upgrades" }, render))
		UIKit.every(cleaner, 0.5, render)
	end,
} :: Window.Panel
