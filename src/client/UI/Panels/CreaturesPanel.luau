--!strict
-- Every creature the player owns.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Format = require(Shared.Util.Format)
local Types = require(Shared.Types)
local Net = require(script.Parent.Parent.Parent.Core.Net)
local Store = require(script.Parent.Parent.Parent.Core.Store)
local Thumbnail = require(script.Parent.Parent.Thumbnail)
local UIKit = require(script.Parent.Parent.UIKit)
local Window = require(script.Parent.Parent.Window)
local Words = require(script.Parent.Parent.Words)

local CONFIRM_SECONDS = 3

local function idOf(item: any): string
	-- A new look needs a new portrait, so the look is part of the key.
	return `{item.id}{item.morph}`
end

local function creatureRow(creature: Types.CreatureView): UIKit.Row
	local card = UIKit.card(nil :: any, 72)
	Thumbnail.new(card.icon, creature.species, { morph = creature.morph })
	local locked = creature.locked
	local lock = UIKit.button(card.actions, "", "quiet", function()
		Net.request("LockCreature", { creature = creature.id, locked = not locked })
	end)
	local confirming = false
	local payout = GameConfig.Rarities[GameConfig.Species[creature.species].rarity].release
	local release: UIKit.Button
	local function setRelease()
		release.setText(if confirming then "Tap again to say goodbye" else `Release  🪙 {payout}`)
	end
	-- Releasing cannot be undone, so it takes two presses.
	release = UIKit.button(card.actions, "", "danger", function()
		if confirming then
			Net.request("ReleaseCreature", { creature = creature.id })
			return
		end
		confirming = true
		setRelease()
		task.delay(CONFIRM_SECONDS, function()
			confirming = false
			setRelease()
		end)
	end)
	setRelease()
	return {
		frame = card.frame,
		update = function(item: Types.CreatureView)
			locked = item.locked
			local place = if item.slot > 0 then `Enclosure {item.slot}  ·  🪙 {Format.rate(item.rate)}` else "Resting in the barn"
			card.title.Text = Words.name(item)
			card.detail.Text = `{Words.rarity(item.species)}  ·  {Words.growth(item)}\n{place}`
			lock.setText(if locked then "🔒 Locked" else "🔓 Unlocked")
			release.setEnabled(not locked)
		end,
	}
end

return {
	name = "Creatures",
	icon = "🐾",
	mount = function(parent, cleaner)
		local count = UIKit.section(parent, "", 1)
		UIKit.text(parent, "Locked creatures cannot be released or borrowed.", 16, { LayoutOrder = 2 })
		local list = UIKit.group(parent, 3)
		local sync = UIKit.keyed(list, creatureRow)
		local function render()
			local creatures = Store.get().creatures
			count.Text = `{#creatures}/{GameConfig.Creatures.barnCapacity} creatures`
			sync(creatures, idOf)
		end
		cleaner.add(Store.watch({ "creatures" }, render))
		render()
	end,
} :: Window.Panel
