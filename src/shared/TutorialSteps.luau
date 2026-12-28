--!strict
-- The guided first session. The server checks isDone; the client shows text and points at target.

local Types = require(script.Parent.Types)

export type Step = {
	id: string,
	text: string,
	target: "StarterEgg" | "Incubator" | "Slot" | "Booth" | "Meadow" | "None",
	panel: string?, -- the menu tab that finishes the step
	isDone: (profile: Types.Profile) -> boolean,
}

local function hasCreature(profile: Types.Profile): boolean
	return #profile.creatures > 0
end

local function hasUpgrade(profile: Types.Profile): boolean
	for _, level in profile.upgrades do
		if level > 0 then
			return true
		end
	end
	return false
end

local function hasResident(profile: Types.Profile): boolean
	for _, creature in profile.creatures do
		if creature.slot > 0 then
			return true
		end
	end
	return false
end

local steps: { Step } = {
	{
		id = "FindEgg", text = "A gift egg is waiting! Follow the arrow and pick it up.", target = "StarterEgg",
		isDone = function(profile)
			return #profile.eggs > 0 or #profile.incubator > 0 or hasCreature(profile)
		end,
	},
	{
		id = "Incubate", text = "Take it to the incubator and warm it up.", target = "Incubator", panel = "Eggs",
		isDone = function(profile)
			return #profile.incubator > 0 or hasCreature(profile)
		end,
	},
	{
		id = "Hatch", text = "It is wiggling! Hatch it at the incubator.", target = "Incubator", panel = "Eggs",
		isDone = hasCreature,
	},
	{
		id = "Build", text = "Your creature needs a home. Build a Meadow enclosure.", target = "Slot", panel = "Zoo",
		isDone = function(profile)
			return next(profile.enclosures) ~= nil
		end,
	},
	{
		id = "Place", text = "Move your creature into its new home.", target = "Slot", panel = "Zoo",
		isDone = hasResident,
	},
	{
		id = "Collect", text = "Visitors are paying! Collect at the ticket booth.", target = "Booth",
		isDone = function(profile)
			return profile.lifetimeCoins > 0
		end,
	},
	{
		id = "Upgrade", text = "Open the Menu and buy your first zoo upgrade.", target = "None", panel = "Upgrades",
		isDone = hasUpgrade,
	},
	{
		id = "Explore", text = "Follow the arrow to the Meadow and find another egg.", target = "Meadow",
		isDone = function(profile)
			return #profile.eggs + #profile.incubator + #profile.creatures > 1
		end,
	},
}

return steps
