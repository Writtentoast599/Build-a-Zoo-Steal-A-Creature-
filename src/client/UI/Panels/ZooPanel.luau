--!strict
-- One enclosure at a time: build it, tune its climate and choose who lives there.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local EconomyRules = require(Shared.Rules.EconomyRules)
local LevelRules = require(Shared.Rules.LevelRules)
local Cleaner = require(Shared.Util.Cleaner)
local Format = require(Shared.Util.Format)
local Types = require(Shared.Types)
local Net = require(script.Parent.Parent.Parent.Core.Net)
local Store = require(script.Parent.Parent.Parent.Core.Store)
local Audio = require(script.Parent.Parent.Parent.Fx.Audio)
local Thumbnail = require(script.Parent.Parent.Thumbnail)
local UIKit = require(script.Parent.Parent.UIKit)
local Window = require(script.Parent.Parent.Window)
local Words = require(script.Parent.Parent.Words)

local ZooPanel = {}

local DIALS = {
	{ key = "warmth", name = "🔥 Warmth" },
	{ key = "greenery", name = "🌿 Greenery" },
	{ key = "water", name = "💧 Water" },
}

local selected = 1

local function idOf(item: any): string
	return item.id
end

local function residents(slot: number): { Types.CreatureView }
	local list = {}
	for _, creature in Store.get().creatures do
		if creature.slot == slot then
			table.insert(list, creature)
		end
	end
	return list
end

local function sortedBiomes(): { string }
	local names = {}
	for name in GameConfig.Biomes do
		table.insert(names, name)
	end
	table.sort(names, function(a: string, b: string)
		return GameConfig.Biomes[a].order < GameConfig.Biomes[b].order
	end)
	return names
end

local function countEnclosures(): number
	local count = 0
	for _ in Store.get().enclosures do
		count += 1
	end
	return count
end

local function buildChoices(parent: Frame, cleaner: Cleaner.Cleaner)
	UIKit.section(parent, "Choose a habitat", 1)
	local refreshers: { () -> () } = {}
	for order, biome in sortedBiomes() do
		local definition = GameConfig.Biomes[biome]
		local card = UIKit.card(parent, 52)
		card.frame.LayoutOrder = order + 1
		card.icon.BackgroundTransparency = 0
		card.icon.BackgroundColor3 = definition.ground
		UIKit.corner(card.icon, 12)
		card.title.Text = biome
		local button = UIKit.button(card.actions, "", "good", function()
			if Net.request("BuildEnclosure", { slot = selected, biome = biome }).ok then
				Audio.play("build")
			end
		end)
		table.insert(refreshers, function()
			local state = Store.get()
			local cost = EconomyRules.enclosureCost(countEnclosures(), biome)
			local unlocked = LevelRules.levelFor(state.xp) >= definition.unlockLevel
			card.detail.Text = if unlocked
				then `Starts at warmth {definition.base.warmth}, greenery {definition.base.greenery}, water {definition.base.water}. Foreign creatures raised here grow up {definition.morph}.`
				else `Unlocks at zoo level {definition.unlockLevel}.`
			button.setText(`Build  🪙 {Format.number(cost)}`)
			button.setEnabled(unlocked and state.coins >= cost)
		end)
	end
	local function refresh()
		for _, run in refreshers do
			run()
		end
	end
	cleaner.add(Store.watch({ "coins", "xp", "enclosures" }, refresh))
	refresh()
end

local function buildDial(parent: Instance, dial: { key: string, name: string }, order: number): () -> ()
	local card = UIKit.card(parent, 0)
	card.frame.LayoutOrder = order
	local bar = UIKit.bar(card.body, UIKit.Colors.primary)
	local function change(step: number): () -> ()
		return function()
			local enclosure = Store.get().enclosures[tostring(selected)] :: any
			if enclosure then
				local result = Net.request("SetDial", { slot = selected, dial = dial.key, value = enclosure[dial.key] + step })
				if result.ok then
					Audio.play(if dial.key == "water" then "water" else "click")
				end
			end
		end
	end
	local less = UIKit.button(card.actions, "−  Less", "quiet", change(-1))
	local more = UIKit.button(card.actions, "+  More", "primary", change(1))
	return function()
		local enclosure = Store.get().enclosures[tostring(selected)] :: any
		if enclosure then
			local value: number = enclosure[dial.key]
			local minimum, maximum = EconomyRules.dialRange(enclosure.biome, dial.key)
			card.title.Text = `{dial.name}  {value}`
			card.detail.Text = `{enclosure.biome} habitats allow {minimum} to {maximum}. Each step costs 🪙 {GameConfig.Enclosures.dialCost}.`
			bar.set(value / 10)
			less.setEnabled(value > minimum)
			more.setEnabled(value < maximum)
		end
	end
end

local function residentRow(creature: Types.CreatureView): UIKit.Row
	local card = UIKit.card(nil :: any, 72)
	Thumbnail.new(card.icon, creature.species, { morph = creature.morph })
	local bar = UIKit.bar(card.body, UIKit.Colors.good)
	UIKit.button(card.actions, "To the barn", "quiet", function()
		Net.request("PlaceCreature", { creature = creature.id, slot = 0 })
	end)
	return {
		frame = card.frame,
		update = function(item: Types.CreatureView)
			local state = Store.get()
			local enclosure = state.enclosures[tostring(item.slot)]
			card.title.Text = `{Words.name(item)}  ·  {Words.mood(item.comfort)}`
			card.detail.Text = `{Words.growth(item)}  ·  🪙 {Format.rate(item.rate)}`
				.. (if enclosure then `\n{Words.wants(item.species, enclosure, state.mastered[item.species] == true)}` else "")
			bar.set(item.comfort)
		end,
	}
end

local function movingRow(creature: Types.CreatureView): UIKit.Row
	local card = UIKit.card(nil :: any, 72)
	Thumbnail.new(card.icon, creature.species, { morph = creature.morph })
	UIKit.button(card.actions, "Move in", "good", function()
		Net.request("PlaceCreature", { creature = creature.id, slot = selected })
	end)
	return {
		frame = card.frame,
		update = function(item: Types.CreatureView)
			card.title.Text = Words.name(item)
			card.detail.Text = `{Words.rarity(item.species)}  ·  {Words.growth(item)}  ·  from the {GameConfig.Species[item.species].biome}`
		end,
	}
end

local function buildManage(parent: Frame, cleaner: Cleaner.Cleaner)
	local header = UIKit.card(parent, 0)
	header.frame.LayoutOrder = 1
	local upgrade = UIKit.button(header.actions, "", "good", function()
		if Net.request("UpgradeEnclosure", { slot = selected }).ok then
			Audio.play("build")
		end
	end)
	local residentTitle = UIKit.section(parent, "", 2)
	local residentList = UIKit.group(parent, 3)
	local barnTitle = UIKit.section(parent, "Waiting in the barn", 4)
	local barnList = UIKit.group(parent, 5)
	UIKit.section(parent, "Climate", 6)
	local refreshers: { () -> () } = {}
	for order, dial in DIALS do
		table.insert(refreshers, buildDial(parent, dial, order + 6))
	end
	local syncResidents = UIKit.keyed(residentList, residentRow)
	local syncBarn = UIKit.keyed(barnList, movingRow)

	local function refresh()
		local state = Store.get()
		local enclosure = state.enclosures[tostring(selected)]
		if not enclosure then
			return
		end
		local config = GameConfig.Enclosures
		local maxed = enclosure.level >= config.maxLevel
		local cost = EconomyRules.enclosureUpgradeCost(enclosure.level)
		local room = config.capacity[enclosure.level]
		local living = residents(selected)
		header.title.Text = `{enclosure.biome} enclosure, level {enclosure.level}`
		header.detail.Text = if maxed
			then "This enclosure is as grand as it gets."
			else `Next level: +{Format.percent(config.incomePerLevel)} income, room for {config.capacity[enclosure.level + 1]}.`
		upgrade.setText(if maxed then "Best level" else `Upgrade  🪙 {Format.number(cost)}`)
		upgrade.setEnabled(not maxed and state.coins >= cost)
		residentTitle.Text = `Residents  {#living}/{room}`
		syncResidents(living, idOf)
		local waiting = if #living < room then residents(0) else {}
		barnTitle.Visible = #waiting > 0
		syncBarn(waiting, idOf)
		for _, run in refreshers do
			run()
		end
	end
	cleaner.add(Store.watch({ "coins", "creatures", "enclosures", "mastered" }, refresh))
	refresh()
end

-- Opens the panel on a particular enclosure.
function ZooPanel.select(slot: number)
	selected = slot
end

ZooPanel.panel = {
	name = "Zoo",
	icon = "🏡",
	mount = function(parent, cleaner)
		local picker = UIKit.row(parent, 6, 1)
		local body = UIKit.group(parent, 2)
		local bodyCleaner = Cleaner.new()
		cleaner.add(bodyCleaner.clean)
		local shown = ""
		local buttons: { UIKit.Button } = {}

		local function render()
			local state = Store.get()
			local open = LevelRules.slotsAt(LevelRules.levelFor(state.xp))
			for slot, button in buttons do
				local enclosure = state.enclosures[tostring(slot)]
				local mark = if slot > open then "🔒" elseif enclosure then enclosure.biome else "+"
				button.setText(if slot == selected then `▸ {slot} {mark}` else `{slot} {mark}`)
				button.setEnabled(slot <= open)
			end
			-- The body is rebuilt only when it changes kind, not on every update.
			local built = state.enclosures[tostring(selected)] ~= nil
			local wanted = `{selected}{built}`
			if wanted ~= shown then
				shown = wanted
				bodyCleaner.clean()
				local holder = bodyCleaner.add(UIKit.group(body, 1))
				if built then
					buildManage(holder, bodyCleaner)
				else
					buildChoices(holder, bodyCleaner)
				end
			end
		end

		for slot = 1, #GameConfig.Levels.slotUnlocks do
			buttons[slot] = UIKit.button(picker, tostring(slot), "quiet", function()
				selected = slot
				render()
			end)
			buttons[slot].frame.LayoutOrder = slot
		end
		cleaner.add(Store.watch({ "enclosures", "xp" }, render))
		render()
	end,
} :: Window.Panel

return ZooPanel
