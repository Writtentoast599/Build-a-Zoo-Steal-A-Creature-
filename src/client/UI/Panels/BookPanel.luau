--!strict
-- The creature encyclopedia.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local BreedingRules = require(Shared.Rules.BreedingRules)
local EconomyRules = require(Shared.Rules.EconomyRules)
local Store = require(script.Parent.Parent.Parent.Core.Store)
local Thumbnail = require(script.Parent.Parent.Thumbnail)
local UIKit = require(script.Parent.Parent.UIKit)
local Window = require(script.Parent.Parent.Window)
local Words = require(script.Parent.Parent.Words)

local function sortedSpecies(): { string }
	local ids = {}
	for id in GameConfig.Species do
		table.insert(ids, id)
	end
	local function rank(id: string): number
		local species = GameConfig.Species[id]
		local hybrid = if species.weight == 0 then 1000 else 0
		return hybrid + GameConfig.Biomes[species.biome].order * 10 + GameConfig.Rarities[species.rarity].order
	end
	table.sort(ids, function(a: string, b: string)
		return rank(a) < rank(b)
	end)
	return ids
end

local function howToFind(id: string): string
	local species = GameConfig.Species[id]
	local recipe = BreedingRules.recipeFor(id)
	if recipe then
		return `Breeding only. Clue: {recipe.clue}`
	end
	local chance = math.floor(EconomyRules.hatchChance(id) * 1000 + 0.5) / 10
	return `{chance}% of {species.biome} eggs`
end

return {
	name = "Book",
	icon = "📖",
	mount = function(parent, cleaner)
		local progress = UIKit.section(parent, "", 1)
		local bar = UIKit.bar(parent, UIKit.Colors.gold)
		bar.frame.LayoutOrder = 2
		local list = UIKit.group(parent, 3)
		local ids = sortedSpecies()
		local sync = UIKit.keyed(list, function(item: { id: string, found: boolean }): UIKit.Row
			local id = item.id
			local species = GameConfig.Species[id]
			local card = UIKit.card(list, 84)
			Thumbnail.new(card.icon, id, { hidden = not item.found })
			card.title.Text = if item.found then species.name else "???"
			return {
				frame = card.frame,
				update = function()
					local state = Store.get()
					local lines = { `{Words.rarity(id)}  ·  {howToFind(id)}` }
					if item.found then
						table.insert(lines, species.fact)
						local ideal = species.ideal
						table.insert(lines, if state.mastered[id]
							then `Ideal: warmth {ideal.warmth}, greenery {ideal.greenery}, water {ideal.water}`
							else "Raise one to adulthood to learn its ideal climate.")
						table.insert(lines, `Hatched {state.discovered[id]}`)
					end
					card.detail.Text = table.concat(lines, "\n")
				end,
			}
		end)
		local function render()
			local discovered = Store.get().discovered
			local items = {}
			local found = 0
			for _, id in ids do
				local known = discovered[id] ~= nil
				found += if known then 1 else 0
				table.insert(items, { id = id, found = known })
			end
			progress.Text = `{found} of {#ids} discovered`
			bar.set(found / #ids)
			sync(items, function(item: any)
				return `{item.id}{item.found}`
			end)
		end
		cleaner.add(Store.watch({ "discovered", "mastered" }, render))
		render()
	end,
} :: Window.Panel
