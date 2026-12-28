--!strict
-- Choose two adults, see the price, get a mystery egg.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local BreedingRules = require(Shared.Rules.BreedingRules)
local EconomyRules = require(Shared.Rules.EconomyRules)
local LevelRules = require(Shared.Rules.LevelRules)
local Format = require(Shared.Util.Format)
local Types = require(Shared.Types)
local Net = require(script.Parent.Parent.Parent.Core.Net)
local Store = require(script.Parent.Parent.Parent.Core.Store)
local Audio = require(script.Parent.Parent.Parent.Fx.Audio)
local Thumbnail = require(script.Parent.Parent.Thumbnail)
local UIKit = require(script.Parent.Parent.UIKit)
local Window = require(script.Parent.Parent.Window)
local Words = require(script.Parent.Parent.Words)

local function idOf(item: any): string
	return `{item.id}{item.morph}`
end

return {
	name = "Breed",
	icon = "💞",
	mount = function(parent, cleaner)
		local chosen: { string } = {}
		local summary = UIKit.card(parent, 0)
		summary.frame.LayoutOrder = 1
		local breed = UIKit.button(summary.actions, "", "good", function()
			local result = Net.request("Breed", { first = chosen[1], second = chosen[2] })
			if result.ok then
				Audio.play("good")
				table.clear(chosen)
			end
		end)
		UIKit.section(parent, "Adults", 2)
		local list = UIKit.group(parent, 3)
		UIKit.section(parent, "Hybrid clues", 4)
		local clues = UIKit.group(parent, 5)
		local render: () -> ()

		local sync = UIKit.keyed(list, function(creature: Types.CreatureView): UIKit.Row
			local card = UIKit.card(list, 72)
			Thumbnail.new(card.icon, creature.species, { morph = creature.morph })
			local button = UIKit.button(card.actions, "", "primary", function()
				local index = table.find(chosen, creature.id)
				if index then
					table.remove(chosen, index)
				else
					table.insert(chosen, creature.id)
					if #chosen > 2 then
						table.remove(chosen, 1)
					end
				end
				render()
			end)
			return {
				frame = card.frame,
				update = function(item: Types.CreatureView)
					local left = item.breedReadyAt - Workspace:GetServerTimeNow()
					card.title.Text = Words.name(item)
					card.detail.Text = Words.rarity(item.species) .. (if left > 0 then `  ·  resting {Format.time(left)}` else "")
					button.setText(if table.find(chosen, item.id) then "✔ Chosen" else "Choose")
					button.setEnabled(left <= 0)
				end,
			}
		end)

		local clueCards: { () -> () } = {}
		for order, recipe in GameConfig.Breeding.recipes do
			local card = UIKit.card(clues, 0)
			card.frame.LayoutOrder = order
			table.insert(clueCards, function()
				local found = Store.get().discovered[recipe.child] ~= nil
				card.title.Text = if found then GameConfig.Species[recipe.child].name else "???"
				card.detail.Text = if found
					then `{GameConfig.Species[recipe.a].name} + {GameConfig.Species[recipe.b].name}`
					else recipe.clue
			end)
		end

		function render()
			local state = Store.get()
			local adults = {}
			for _, creature in state.creatures do
				if creature.growth >= 1 then
					table.insert(adults, creature)
				end
			end
			for index = #chosen, 1, -1 do
				if not Store.creature(chosen[index]) then
					table.remove(chosen, index)
				end
			end
			sync(adults, idOf)
			for _, run in clueCards do
				run()
			end

			local unlocked = LevelRules.levelFor(state.xp) >= GameConfig.Levels.breedingLevel
			local first = if chosen[1] then Store.creature(chosen[1]) else nil
			local second = if chosen[2] then Store.creature(chosen[2]) else nil
			breed.setEnabled(false)
			breed.setText("Breed")
			summary.title.Text = "Choose two adults"
			if not unlocked then
				summary.detail.Text = `Breeding unlocks at zoo level {GameConfig.Levels.breedingLevel}.`
			elseif #adults < 2 then
				summary.detail.Text = "Raise two creatures to adulthood first. They grow while on show."
			elseif first and second then
				local cost = EconomyRules.breedCost(first.species, second.species)
				local recipe = BreedingRules.find(first.species, second.species)
				summary.title.Text = `{Words.name(first)} + {Words.name(second)}`
				summary.detail.Text = if recipe and state.discovered[recipe.child]
					then `{Format.percent(GameConfig.Breeding.hybridChance)} chance of a {GameConfig.Species[recipe.child].name}, guaranteed after {GameConfig.Breeding.guaranteedAfterFails} misses.`
					else "The egg takes after a parent, unless the pair is special."
				breed.setText(`Breed  🪙 {Format.number(cost)}`)
				breed.setEnabled(state.coins >= cost)
			else
				summary.detail.Text = "The right pair can surprise you with a hybrid."
			end
		end
		cleaner.add(Store.watch({ "creatures", "coins", "discovered", "xp" }, render))
		UIKit.every(cleaner, 1, render)
	end,
} :: Window.Panel
