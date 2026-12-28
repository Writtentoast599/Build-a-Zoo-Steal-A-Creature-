--!strict
-- Every request a client may make, with the exact shape of its payload.
-- The server refuses anything that is not listed here.

local GameConfig = require(script.Parent.Parent.GameConfig)
local Schema = require(script.Parent.Schema)

local id = Schema.text(GameConfig.Net.maxIdLength)
local slot = Schema.integer(1, #GameConfig.Levels.slotUnlocks)
local settings = GameConfig.Settings

local Actions: { [string]: Schema.Check } = {
	Ready = Schema.shape({}),
	GoHome = Schema.shape({}),

	-- Eggs
	PickEgg = Schema.shape({ egg = id }),
	Incubate = Schema.shape({ egg = id }),
	Hatch = Schema.shape({ egg = id }),

	-- Enclosures and creatures
	BuildEnclosure = Schema.shape({ slot = slot, biome = Schema.keyOf(GameConfig.Biomes) }),
	UpgradeEnclosure = Schema.shape({ slot = slot }),
	SetDial = Schema.shape({
		slot = slot,
		dial = Schema.oneOf({ "warmth", "greenery", "water" }),
		value = Schema.integer(0, 10),
	}),
	PlaceCreature = Schema.shape({ creature = id, slot = Schema.integer(0, #GameConfig.Levels.slotUnlocks) }),
	ReleaseCreature = Schema.shape({ creature = id }),
	LockCreature = Schema.shape({ creature = id, locked = Schema.boolean }),
	Breed = Schema.shape({ first = id, second = id }),

	-- Economy
	Collect = Schema.shape({}),
	BuyUpgrade = Schema.shape({ upgrade = Schema.keyOf(GameConfig.Upgrades) }),
	RedeemCode = Schema.shape({ code = Schema.text(24) }),

	-- Competition
	EnterExhibition = Schema.shape({ creature = id }),
	BorrowToggle = Schema.shape({ open = Schema.boolean }),
	BorrowStart = Schema.shape({ owner = Schema.integer(-1e15, 1e15), creature = id }),
	Reclaim = Schema.shape({ borrower = Schema.integer(-1e15, 1e15) }),
	PracticeStart = Schema.shape({}),

	-- Cosmetics
	BuyCosmetic = Schema.shape({ cosmetic = Schema.keyOf(GameConfig.Cosmetics) }),
	EquipCosmetic = Schema.shape({ cosmetic = Schema.keyOf(GameConfig.Cosmetics) }),
	StartParade = Schema.shape({}),

	SaveSettings = Schema.shape({
		musicVolume = Schema.number(settings.musicVolume.min, settings.musicVolume.max),
		sfxVolume = Schema.number(settings.sfxVolume.min, settings.sfxVolume.max),
		sensitivity = Schema.number(settings.sensitivity.min, settings.sensitivity.max),
		textScale = Schema.number(settings.textScale.min, settings.textScale.max),
		graphics = Schema.oneOf(settings.graphics),
		reduceMotion = Schema.boolean,
	}),
}

return Actions
