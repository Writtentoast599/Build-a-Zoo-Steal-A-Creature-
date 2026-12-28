--!strict
--[[
	GameConfig: the ONE place for every number that tunes the game.

	Units: seconds, studs and coins unless a comment says otherwise.
	To add a creature, habitat, upgrade, cosmetic, code or event, add one entry
	to the matching table here. No other file needs to change.
]]

export type Biome = "Meadow" | "Lagoon" | "Desert" | "Frost"

export type Climate = { warmth: number, greenery: number, water: number }

export type RarityDef = {
	order: number, -- sort order and breeding tier, 1 is the most common
	symbol: string, -- shown beside the colour so rarity never relies on colour alone
	color: Color3,
	income: number, -- coins per second before multipliers
	growSeconds: number, -- time to adulthood at 100% growth speed
	release: number, -- coins paid when released to the sanctuary
	discoverCoins: number, -- one-time reward for the first hatch
	discoverXp: number,
	beauty: number, -- base exhibition score
}

export type Look = {
	body: Color3,
	belly: Color3,
	accent: Color3,
	shape: "Round" | "Long" | "Tall", -- body proportions
	ears: "Long" | "Pointy" | "Round" | "None",
	tail: "Puff" | "Long" | "Fin" | "None",
	extra: "None" | "Spikes" | "Mane" | "Antlers" | "Shell" | "Horn",
}

export type SpeciesDef = {
	name: string,
	biome: Biome,
	rarity: string,
	weight: number, -- hatch weight inside its biome egg; 0 means breeding only
	ideal: Climate, -- the climate that gives 100% comfort
	look: Look,
	fact: string,
}

export type BiomeDef = {
	order: number,
	unlockLevel: number,
	costMultiplier: number, -- multiplies enclosure cost
	base: Climate, -- starting dials; each dial can move by dialReach
	hatchSeconds: number,
	morph: string, -- look gained by foreign creatures raised here
	morphColor: Color3,
	ground: Color3,
	prop: Color3,
	zoneCenter: Vector3,
}

export type UpgradeDef = {
	order: number,
	name: string,
	description: string,
	baseCost: number,
	costGrowth: number,
	maxLevel: number,
	perLevel: number,
}

export type CosmeticKind = "architecture" | "decoration" | "outfit" | "display"

export type CosmeticDef = {
	order: number,
	kind: CosmeticKind,
	name: string,
	ribbons: number, -- ribbon price; 0 means everyone owns it
	gamePass: string?, -- key in GamePasses that also unlocks it
	product: string?, -- key in Products that also unlocks it
	primary: Color3,
	secondary: Color3,
	prop: "None" | "Lantern" | "Flower" | "Banner" | "Crystal",
}

local function climate(warmth: number, greenery: number, water: number): Climate
	return { warmth = warmth, greenery = greenery, water = water }
end

local rgb = Color3.fromRGB

local GameConfig = {}

GameConfig.Version = "1.0.0"

---------------------------------------------------------------------------
-- World
---------------------------------------------------------------------------
GameConfig.World = {
	maxPlayers = 6, -- one plot each; also set this in the Roblox dashboard
	plotSize = 84,
	plotSpacing = 110, -- distance between plot centres along a row
	plotRowOffset = 100, -- distance of each plot row from the plaza centre
	plazaSize = Vector3.new(330, 1, 100),
	zoneSize = 100, -- side length of each wild zone
	enclosureSize = 16,
	walkSpeed = 20,
	miniZooCenter = Vector3.new(0, 0, -215), -- Professor Pip's practice zoo
	miniZooRadius = 22,
}

---------------------------------------------------------------------------
-- Starting state
---------------------------------------------------------------------------
GameConfig.Start = {
	coins = 100, -- covers the first enclosure with change for the first upgrade
	ribbons = 0,
	starterEggSpecies = "CloverBunny", -- the tutorial egg is fixed so the first minute never varies
	starterHatchSeconds = 5,
}

---------------------------------------------------------------------------
-- Levels
---------------------------------------------------------------------------
GameConfig.Levels = {
	max = 20,
	xpBase = 100, -- total XP for level n is xpBase * (n - 1) ^ xpPower
	xpPower = 1.9,
	-- slotUnlocks[i] is the zoo level that opens enclosure slot i
	slotUnlocks = { 1, 1, 2, 4, 6, 8, 11, 14 },
	breedingLevel = 2,
	borrowLevel = 3,
	levelUpCoins = 40, -- multiplied by the new level
}

GameConfig.Xp = {
	hatch = 10,
	build = 15,
	upgrade = 6, -- multiplied by the level reached, so late upgrades keep teaching
	enclosureUpgrade = 12, -- multiplied by the level reached
	adult = 15,
	breed = 12,
	exhibition = 12,
	borrow = 15,
}

---------------------------------------------------------------------------
-- Rarities. Colours come from the Okabe-Ito colour-blind safe palette.
---------------------------------------------------------------------------
GameConfig.Rarities = {
	Common = {
		order = 1, symbol = "●", color = rgb(170, 178, 189), income = 1, growSeconds = 120,
		release = 15, discoverCoins = 25, discoverXp = 25, beauty = 20,
	},
	Uncommon = {
		order = 2, symbol = "▲", color = rgb(86, 180, 233), income = 2.2, growSeconds = 240,
		release = 40, discoverCoins = 75, discoverXp = 45, beauty = 32,
	},
	Rare = {
		order = 3, symbol = "◆", color = rgb(230, 159, 0), income = 5, growSeconds = 420,
		release = 110, discoverCoins = 200, discoverXp = 80, beauty = 48,
	},
	Epic = {
		order = 4, symbol = "★", color = rgb(204, 121, 167), income = 9, growSeconds = 600,
		release = 220, discoverCoins = 500, discoverXp = 140, beauty = 64,
	},
	Legendary = {
		order = 5, symbol = "✦", color = rgb(240, 228, 66), income = 18, growSeconds = 900,
		release = 450, discoverCoins = 1500, discoverXp = 260, beauty = 85,
	},
} :: { [string]: RarityDef }

---------------------------------------------------------------------------
-- Habitats and their wild zones
---------------------------------------------------------------------------
GameConfig.Biomes = {
	Meadow = {
		order = 1, unlockLevel = 1, costMultiplier = 1, base = climate(5, 6, 3), hatchSeconds = 20,
		morph = "Verdant", morphColor = rgb(94, 201, 120), ground = rgb(126, 200, 104), prop = rgb(70, 150, 80),
		zoneCenter = Vector3.new(-225, 0, 60),
	},
	Lagoon = {
		order = 2, unlockLevel = 3, costMultiplier = 1.5, base = climate(6, 5, 7), hatchSeconds = 35,
		morph = "Tidal", morphColor = rgb(70, 190, 220), ground = rgb(112, 200, 205), prop = rgb(240, 140, 130),
		zoneCenter = Vector3.new(-225, 0, -60),
	},
	Desert = {
		order = 3, unlockLevel = 5, costMultiplier = 2.2, base = climate(7, 3, 3), hatchSeconds = 50,
		morph = "Sunkissed", morphColor = rgb(250, 190, 80), ground = rgb(235, 205, 140), prop = rgb(90, 160, 110),
		zoneCenter = Vector3.new(225, 0, 60),
	},
	Frost = {
		order = 4, unlockLevel = 8, costMultiplier = 3, base = climate(3, 3, 5), hatchSeconds = 70,
		morph = "Frosted", morphColor = rgb(200, 232, 255), ground = rgb(232, 242, 250), prop = rgb(150, 200, 235),
		zoneCenter = Vector3.new(225, 0, -60),
	},
} :: { [string]: BiomeDef }

GameConfig.RadiantColor = rgb(255, 236, 160)

---------------------------------------------------------------------------
-- Creatures. Wild species have weight > 0; hybrids have weight 0.
---------------------------------------------------------------------------
GameConfig.Species = {
	CloverBunny = {
		name = "Clover Bunny", biome = "Meadow", rarity = "Common", weight = 70, ideal = climate(5, 7, 3),
		look = { body = rgb(250, 244, 232), belly = rgb(255, 255, 255), accent = rgb(130, 200, 120), shape = "Round", ears = "Long", tail = "Puff", extra = "None" },
		fact = "Naps in clover and wakes up lucky.",
	},
	BrambleFox = {
		name = "Bramble Fox", biome = "Meadow", rarity = "Uncommon", weight = 24, ideal = climate(4, 8, 2),
		look = { body = rgb(226, 122, 63), belly = rgb(255, 240, 220), accent = rgb(110, 70, 50), shape = "Long", ears = "Pointy", tail = "Long", extra = "None" },
		fact = "Collects berries and forgets where it hid them.",
	},
	BlossomDeer = {
		name = "Blossom Deer", biome = "Meadow", rarity = "Rare", weight = 6, ideal = climate(6, 8, 4),
		look = { body = rgb(214, 160, 120), belly = rgb(255, 235, 220), accent = rgb(255, 170, 200), shape = "Tall", ears = "Round", tail = "Puff", extra = "Antlers" },
		fact = "Its antlers flower on the first warm day.",
	},
	BubbleFrog = {
		name = "Bubble Frog", biome = "Lagoon", rarity = "Common", weight = 70, ideal = climate(6, 6, 8),
		look = { body = rgb(100, 200, 140), belly = rgb(230, 255, 220), accent = rgb(60, 140, 200), shape = "Round", ears = "None", tail = "None", extra = "None" },
		fact = "Sings in bubbles. Each one is a different note.",
	},
	ShellOtter = {
		name = "Shell Otter", biome = "Lagoon", rarity = "Uncommon", weight = 24, ideal = climate(5, 4, 9),
		look = { body = rgb(130, 95, 75), belly = rgb(225, 200, 170), accent = rgb(255, 160, 140), shape = "Long", ears = "Round", tail = "Long", extra = "None" },
		fact = "Keeps one favourite shell for life.",
	},
	PearlTurtle = {
		name = "Pearl Turtle", biome = "Lagoon", rarity = "Rare", weight = 6, ideal = climate(7, 5, 9),
		look = { body = rgb(120, 190, 180), belly = rgb(240, 240, 220), accent = rgb(235, 225, 245), shape = "Round", ears = "None", tail = "Fin", extra = "Shell" },
		fact = "Polishes its shell on moonlit sand.",
	},
	DuneGecko = {
		name = "Dune Gecko", biome = "Desert", rarity = "Common", weight = 70, ideal = climate(8, 3, 2),
		look = { body = rgb(236, 190, 100), belly = rgb(255, 240, 200), accent = rgb(200, 110, 70), shape = "Long", ears = "None", tail = "Long", extra = "None" },
		fact = "Dances so the sand never burns its toes.",
	},
	CactusHog = {
		name = "Cactus Hog", biome = "Desert", rarity = "Uncommon", weight = 24, ideal = climate(8, 5, 1),
		look = { body = rgb(120, 170, 110), belly = rgb(240, 225, 190), accent = rgb(255, 130, 160), shape = "Round", ears = "Round", tail = "None", extra = "Spikes" },
		fact = "Hugs are possible. Go slowly.",
	},
	SunLion = {
		name = "Sun Lion", biome = "Desert", rarity = "Rare", weight = 6, ideal = climate(9, 4, 3),
		look = { body = rgb(245, 200, 110), belly = rgb(255, 240, 210), accent = rgb(230, 110, 50), shape = "Tall", ears = "Round", tail = "Long", extra = "Mane" },
		fact = "Its mane is brightest at noon.",
	},
	PuffPenguin = {
		name = "Puff Penguin", biome = "Frost", rarity = "Common", weight = 70, ideal = climate(2, 2, 6),
		look = { body = rgb(70, 90, 130), belly = rgb(255, 255, 255), accent = rgb(250, 180, 80), shape = "Tall", ears = "None", tail = "Fin", extra = "None" },
		fact = "Slides everywhere, even uphill, somehow.",
	},
	GlacierWolf = {
		name = "Glacier Wolf", biome = "Frost", rarity = "Uncommon", weight = 24, ideal = climate(1, 4, 4),
		look = { body = rgb(170, 195, 220), belly = rgb(245, 250, 255), accent = rgb(80, 120, 170), shape = "Long", ears = "Pointy", tail = "Long", extra = "None" },
		fact = "Howls politely, and only before nine.",
	},
	AuroraBear = {
		name = "Aurora Bear", biome = "Frost", rarity = "Rare", weight = 6, ideal = climate(1, 3, 6),
		look = { body = rgb(235, 245, 255), belly = rgb(255, 255, 255), accent = rgb(110, 220, 190), shape = "Round", ears = "Round", tail = "Puff", extra = "None" },
		fact = "Its fur remembers every colour of the northern sky.",
	},
	MarigoldJackalope = {
		name = "Marigold Jackalope", biome = "Desert", rarity = "Epic", weight = 0, ideal = climate(6, 5, 2),
		look = { body = rgb(250, 190, 90), belly = rgb(255, 245, 215), accent = rgb(230, 120, 40), shape = "Round", ears = "Long", tail = "Puff", extra = "Antlers" },
		fact = "Leaves a trail of marigolds when it is happy.",
	},
	FrostfinSeal = {
		name = "Frostfin Seal", biome = "Frost", rarity = "Epic", weight = 0, ideal = climate(3, 3, 8),
		look = { body = rgb(140, 200, 235), belly = rgb(240, 250, 255), accent = rgb(70, 110, 190), shape = "Long", ears = "None", tail = "Fin", extra = "None" },
		fact = "Claps for itself, then for you.",
	},
	TwilightFox = {
		name = "Twilight Fox", biome = "Meadow", rarity = "Epic", weight = 0, ideal = climate(3, 7, 3),
		look = { body = rgb(100, 85, 160), belly = rgb(230, 220, 250), accent = rgb(250, 190, 120), shape = "Long", ears = "Pointy", tail = "Long", extra = "Horn" },
		fact = "Only casts a shadow at sunset.",
	},
	CoralBoar = {
		name = "Coral Boar", biome = "Lagoon", rarity = "Epic", weight = 0, ideal = climate(7, 5, 6),
		look = { body = rgb(250, 140, 130), belly = rgb(255, 225, 210), accent = rgb(90, 190, 190), shape = "Round", ears = "Pointy", tail = "Puff", extra = "Spikes" },
		fact = "Tiny fish mistake it for a reef.",
	},
	EclipseLion = {
		name = "Eclipse Lion", biome = "Desert", rarity = "Legendary", weight = 0, ideal = climate(5, 3, 4),
		look = { body = rgb(60, 60, 90), belly = rgb(190, 190, 220), accent = rgb(255, 210, 100), shape = "Tall", ears = "Round", tail = "Long", extra = "Mane" },
		fact = "Day and night argue over who it belongs to.",
	},
	GardenTitan = {
		name = "Garden Titan", biome = "Meadow", rarity = "Legendary", weight = 0, ideal = climate(6, 8, 6),
		look = { body = rgb(110, 160, 120), belly = rgb(235, 240, 210), accent = rgb(255, 180, 210), shape = "Round", ears = "Round", tail = "None", extra = "Shell" },
		fact = "Carries a whole garden, and lets you visit.",
	},
} :: { [string]: SpeciesDef }

---------------------------------------------------------------------------
-- Breeding
---------------------------------------------------------------------------
GameConfig.Breeding = {
	costPerTier = 90, -- multiplied by the higher parent rarity order
	cooldownSeconds = 240, -- per parent
	hybridChance = 0.5, -- when a recipe matches
	guaranteedAfterFails = 2, -- the next matching attempt always succeeds
	hatchSeconds = 60,
	recipes = {
		{ a = "CloverBunny", b = "DuneGecko", child = "MarigoldJackalope", clue = "Something fluffy meets something that dances on sand." },
		{ a = "PuffPenguin", b = "BubbleFrog", child = "FrostfinSeal", clue = "A slider and a singer, both fond of water." },
		{ a = "BrambleFox", b = "GlacierWolf", child = "TwilightFox", clue = "Two cousins, one from the brambles and one from the ice." },
		{ a = "CactusHog", b = "ShellOtter", child = "CoralBoar", clue = "Prickles and shells." },
		{ a = "SunLion", b = "AuroraBear", child = "EclipseLion", clue = "Noon and midnight." },
		{ a = "BlossomDeer", b = "PearlTurtle", child = "GardenTitan", clue = "Blossoms on something slow and pearly." },
	},
}

---------------------------------------------------------------------------
-- Eggs in the wild
---------------------------------------------------------------------------
GameConfig.Eggs = {
	perZone = 9, -- eggs waiting in each zone at once
	respawnSeconds = 5, -- one egg is replaced per zone this often
	pickupRange = 14, -- includes a margin for network delay
	baseCapacity = 4, -- eggs carried before Basket upgrades
	incubatorSlots = 3,
	minSpacing = 9, -- between eggs in a zone
}

---------------------------------------------------------------------------
-- Creature growth, comfort and income
---------------------------------------------------------------------------
GameConfig.Creatures = {
	barnCapacity = 40, -- total creatures owned
	comfortSpan = 11, -- total dial distance at which comfort reaches 0
	nativeBonus = 0.08, -- comfort added in the native habitat
	growthMin = 0.5, -- growth speed at 0% comfort
	growthMax = 1.5, -- growth speed at 100% comfort
	incomeComfortMin = 0.5,
	incomeComfortMax = 1.5,
	juvenileAt = 0.35, -- share of growth
	stageIncome = { Baby = 0.6, Juvenile = 0.85, Adult = 1.2 } :: { [string]: number },
	stageScale = { Baby = 0.55, Juvenile = 0.78, Adult = 1 } :: { [string]: number }, -- visual size
	sizeMin = 0.85, -- visual size of an adult raised at 0% comfort
	sizeMax = 1.25,
	sizeIncome = 0.2, -- up to +20% income for a perfect size
	morphShare = 0.6, -- share of growth in one foreign habitat needed for its look
	radiantComfort = 0.9, -- average comfort needed for the Radiant look
	morphBeauty = 1.2, -- exhibition multiplier for any special look
}

---------------------------------------------------------------------------
-- Enclosures
---------------------------------------------------------------------------
GameConfig.Enclosures = {
	baseCost = 50,
	costGrowth = 2.6, -- per enclosure already built
	maxLevel = 5,
	capacity = { 1, 2, 2, 3, 3 }, -- creatures by level
	upgradeCost = 120,
	upgradeGrowth = 3,
	incomePerLevel = 0.15,
	dialReach = 3, -- each dial moves this far from the habitat base
	dialCost = 4, -- coins per dial step
}

---------------------------------------------------------------------------
-- Zoo income and upgrades
---------------------------------------------------------------------------
GameConfig.Income = {
	tillSeconds = 600, -- the booth holds this many seconds of income
	offlineRate = 0.5,
	offlineMaxSeconds = 7200,
	tickSeconds = 1,
	coinSanityCap = 1e12, -- no save may ever exceed this
	ribbonSanityCap = 1e7,
}

GameConfig.Upgrades = {
	VisitorCenter = { order = 1, name = "Visitor Center", description = "+12% income per level", baseCost = 60, costGrowth = 1.8, maxLevel = 25, perLevel = 0.12 },
	Nursery = { order = 2, name = "Nursery", description = "+10% growth speed per level", baseCost = 90, costGrowth = 2.5, maxLevel = 10, perLevel = 0.1 },
	Incubator = { order = 3, name = "Warm Incubator", description = "-6% hatch time per level", baseCost = 80, costGrowth = 2.5, maxLevel = 10, perLevel = 0.06 },
	Basket = { order = 4, name = "Egg Basket", description = "+1 egg carried per level", baseCost = 100, costGrowth = 2.5, maxLevel = 8, perLevel = 1 },
	Till = { order = 5, name = "Ticket Booth", description = "+5 minutes of stored income per level", baseCost = 70, costGrowth = 2.5, maxLevel = 10, perLevel = 300 },
} :: { [string]: UpgradeDef }

---------------------------------------------------------------------------
-- Visitors (drawn by each client; they never decide income)
---------------------------------------------------------------------------
GameConfig.Visitors = {
	basePerZoo = 1,
	perCreature = 1,
	maxPerZoo = 10,
	maxDrawn = { Low = 6, Medium = 14, High = 24 } :: { [string]: number }, -- per client, across all zoos
	drawDistance = 170,
	walkSpeed = 7,
	lookSeconds = { 3, 7 },
	cheerSeconds = 1.6,
	cheerChance = 0.6,
	stopsPerVisit = { 2, 4 },
}

---------------------------------------------------------------------------
-- Exhibitions
---------------------------------------------------------------------------
GameConfig.Exhibition = {
	openSeconds = 120,
	judgingSeconds = 12,
	resultsSeconds = 12,
	places = 4, -- rivals fill empty places
	luck = 0.06, -- judges vary each score by up to this share
	rivalScore = { 0.7, 1.08 }, -- rivals score this share of the average entrant
	comfortWeight = 0.35,
	sizeWeight = 0.35,
	stageBeauty = { Baby = 0.7, Juvenile = 0.85, Adult = 1 } :: { [string]: number },
	prizes = {
		{ ribbons = 6, coins = 60, points = 10 },
		{ ribbons = 4, coins = 40, points = 7 },
		{ ribbons = 3, coins = 25, points = 5 },
		{ ribbons = 2, coins = 15, points = 3 },
	}, -- coins are multiplied by zoo level
	rivals = { "Maple Park", "Willow Wilds", "Pebble Point", "Sunny Hollow", "Misty Pines", "Captain Coo's Zoo" },
	-- One theme per week, in order, forever.
	themes = {
		{ id = "MeadowWeek", name = "Meadow Week", hint = "Meadow creatures score +30%", biome = "Meadow", trait = "", bonus = 1.3 },
		{ id = "BigWeek", name = "Gentle Giants Week", hint = "Large creatures score up to +30%", biome = "", trait = "size", bonus = 1.3 },
		{ id = "LagoonWeek", name = "Lagoon Week", hint = "Lagoon creatures score +30%", biome = "Lagoon", trait = "", bonus = 1.3 },
		{ id = "GlowWeek", name = "Special Looks Week", hint = "Creatures with a special look score +30%", biome = "", trait = "morph", bonus = 1.3 },
		{ id = "DesertWeek", name = "Desert Week", hint = "Desert creatures score +30%", biome = "Desert", trait = "", bonus = 1.3 },
		{ id = "ComfyWeek", name = "Comfort Week", hint = "Happy creatures score up to +30%", biome = "", trait = "comfort", bonus = 1.3 },
		{ id = "FrostWeek", name = "Frost Week", hint = "Frost creatures score +30%", biome = "Frost", trait = "", bonus = 1.3 },
	},
	milestones = {
		{ points = 20, ribbons = 10 },
		{ points = 60, ribbons = 25 },
		{ points = 150, ribbons = 60 },
	}, -- weekly point rewards, paid automatically
}

---------------------------------------------------------------------------
-- Borrowing challenges
---------------------------------------------------------------------------
GameConfig.Borrow = {
	startRange = 16,
	deliverRange = 16, -- from your own gate
	reclaimRange = 9,
	carrySeconds = 75,
	carryWalkSpeed = 15,
	guestSeconds = 180,
	borrowerCooldown = 90,
	ownerCooldown = 240, -- after any challenge against this owner
	toggleCooldown = 20,
	borrowerRibbons = 4,
	borrowerCoins = 40, -- multiplied by the borrower's zoo level
	ownerCoins = 50, -- thank-you payment, multiplied by the owner's zoo level
	reclaimRibbons = 2,
	practiceRibbons = 2,
	practiceCoins = 20,
	practiceCooldown = 150,
}

GameConfig.Warden = {
	patrolSpeed = 7,
	chaseSpeed = 16, -- faster than a carrying player, so routes and head starts matter
	alertSeconds = 1.2,
	sightRange = 26,
	catchRange = 5,
	leashRange = 75, -- gives up this far from the mini zoo
	thinkSeconds = 0.2,
}

---------------------------------------------------------------------------
-- Cosmetics and purchases. Purely visual.
---------------------------------------------------------------------------
GameConfig.CosmeticKinds = { "architecture", "decoration", "outfit", "display" } :: { CosmeticKind }
GameConfig.DefaultCosmetics = {
	architecture = "TimberStyle",
	decoration = "PlainDecor",
	outfit = "CasualOutfit",
	display = "WoodDisplay",
} :: { [string]: string }

GameConfig.Cosmetics = {
	TimberStyle = { order = 1, kind = "architecture", name = "Timber Lodge", ribbons = 0, primary = rgb(150, 105, 70), secondary = rgb(235, 215, 180), prop = "None" },
	SeasideStyle = { order = 2, kind = "architecture", name = "Seaside Pier", ribbons = 25, primary = rgb(90, 160, 200), secondary = rgb(250, 250, 245), prop = "None" },
	RoyalStyle = { order = 3, kind = "architecture", name = "Royal Gardens", ribbons = 120, gamePass = "ArchitecturePack", primary = rgb(110, 80, 160), secondary = rgb(245, 215, 130), prop = "Banner" },
	GlasshouseStyle = { order = 4, kind = "architecture", name = "Grand Glasshouse", ribbons = 150, gamePass = "ArchitecturePack", primary = rgb(60, 130, 110), secondary = rgb(215, 245, 240), prop = "Crystal" },
	PlainDecor = { order = 1, kind = "decoration", name = "Simple", ribbons = 0, primary = rgb(150, 150, 150), secondary = rgb(200, 200, 200), prop = "None" },
	FlowerDecor = { order = 2, kind = "decoration", name = "Flower Boxes", ribbons = 20, primary = rgb(255, 150, 180), secondary = rgb(90, 160, 90), prop = "Flower" },
	LanternDecor = { order = 3, kind = "decoration", name = "Festival Lanterns", ribbons = 90, gamePass = "DecorationPack", primary = rgb(255, 170, 90), secondary = rgb(120, 60, 50), prop = "Lantern" },
	CrystalDecor = { order = 4, kind = "decoration", name = "Crystal Garden", ribbons = 110, gamePass = "DecorationPack", primary = rgb(150, 200, 255), secondary = rgb(210, 180, 255), prop = "Crystal" },
	CasualOutfit = { order = 1, kind = "outfit", name = "Casual", ribbons = 0, primary = rgb(90, 140, 200), secondary = rgb(240, 200, 120), prop = "None" },
	SafariOutfit = { order = 2, kind = "outfit", name = "Safari", ribbons = 20, primary = rgb(190, 165, 110), secondary = rgb(120, 95, 60), prop = "None" },
	GalaOutfit = { order = 3, kind = "outfit", name = "Gala Night", ribbons = 90, gamePass = "VisitorWardrobe", primary = rgb(45, 45, 75), secondary = rgb(235, 200, 110), prop = "None" },
	WoodDisplay = { order = 1, kind = "display", name = "Wooden Signs", ribbons = 0, primary = rgb(120, 85, 55), secondary = rgb(255, 245, 220), prop = "None" },
	ChalkDisplay = { order = 2, kind = "display", name = "Chalkboard", ribbons = 15, primary = rgb(45, 65, 60), secondary = rgb(245, 245, 240), prop = "None" },
	StarlightDisplay = { order = 3, kind = "display", name = "Starlight", ribbons = 80, product = "StarlightDisplay", primary = rgb(40, 45, 95), secondary = rgb(255, 235, 150), prop = "None" },
} :: { [string]: CosmeticDef }

-- Create each pass or product in the Creator Dashboard, then paste its ID here.
-- While an ID is 0 the Robux button stays hidden and the ribbon price still works.
GameConfig.GamePasses = {
	ArchitecturePack = { id = 0, name = "Architecture Pack" },
	DecorationPack = { id = 0, name = "Decoration Pack" },
	VisitorWardrobe = { id = 0, name = "Visitor Wardrobe" },
} :: { [string]: { id: number, name: string } }

GameConfig.Products = {
	StarlightDisplay = { id = 0, name = "Starlight Display", cosmetic = "StarlightDisplay", parade = false },
	ConfettiParade = { id = 0, name = "Confetti Parade", cosmetic = "", parade = true },
} :: { [string]: { id: number, name: string, cosmetic: string, parade: boolean } }

GameConfig.Parade = {
	seconds = 45,
	ribbons = 10, -- ribbon price, so anyone can start one
}

---------------------------------------------------------------------------
-- Live ops. Times are Unix seconds (UTC).
---------------------------------------------------------------------------
GameConfig.Codes = {
	WELCOMEZOO = { coins = 100, ribbons = 5, expires = 0 }, -- 0 means it never expires
	TINYPAWS = { coins = 150, ribbons = 0, expires = 0 },
	FIRSTRIBBON = { coins = 0, ribbons = 10, expires = 1830297600 }, -- 1 January 2028
} :: { [string]: { coins: number, ribbons: number, expires: number } }

-- Active when the UTC weekday matches (1 is Sunday) or now is between starts and ends.
GameConfig.Events = {
	{ id = "GrowthWeekend", name = "Growth Weekend", text = "Creatures grow 50% faster", weekdays = { 1, 7 }, starts = 0, ends = 0, growth = 1.5, income = 1 },
	{ id = "GrandOpening", name = "Grand Opening", text = "Visitors pay 25% more", weekdays = {} :: { number }, starts = 1798416000, ends = 1799625600, growth = 1, income = 1.25 },
}

---------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------
GameConfig.Data = {
	storeName = "ZooProfiles_v1",
	autosaveSeconds = 90,
	lockStaleSeconds = 240, -- a lock not refreshed for this long belongs to a crashed server
	loadAttempts = 10, -- waits for another server to release the save
	loadRetrySeconds = 6,
	requestAttempts = 5, -- retries for a failed data store call
	backoffSeconds = 1, -- doubles on each retry
	backoffMax = 16,
	shutdownSeconds = 25, -- Roblox allows 30 after BindToClose
	receiptHistory = 200,
}

GameConfig.Leaderboards = {
	refreshSeconds = 120,
	size = 10,
	weeklyStore = "ZooWeekly_v1_",
	lifetimeStore = "ZooLifetime_v1",
}

---------------------------------------------------------------------------
-- Networking and anti-exploit
---------------------------------------------------------------------------
GameConfig.Net = {
	globalRate = 15, -- requests per second per player across every action
	globalBurst = 30,
	defaultRate = 4,
	defaultBurst = 6,
	-- actions that need a stricter budget
	rates = {
		GoHome = { rate = 0.2, burst = 1 },
		RedeemCode = { rate = 0.5, burst = 3 },
		SaveSettings = { rate = 1, burst = 4 },
		BorrowToggle = { rate = 0.5, burst = 2 },
		BorrowStart = { rate = 1, burst = 2 },
		StartParade = { rate = 0.2, burst = 1 },
		Breed = { rate = 1, burst = 2 },
	} :: { [string]: { rate: number, burst: number } },
	stateFlushSeconds = 0.15, -- changed state is sent at most this often
	growthSyncSeconds = 4, -- how often growth progress alone is sent
	maxIdLength = 40,
	manageRange = 75, -- distance from your plot centre for zoo management
	collectRange = 18,
}

GameConfig.Movement = {
	sampleSeconds = 0.5,
	tolerance = 2.2, -- allowed speed as a multiple of the current walk speed
	slack = 14, -- extra studs per sample for jumps, falls and lag
	strikes = 3, -- strikes inside the window before interactions pause
	strikeWindow = 10,
	penaltySeconds = 8,
	strikePause = 1.5, -- interactions pause briefly after any single jump
}

---------------------------------------------------------------------------
-- Presentation budgets
---------------------------------------------------------------------------
GameConfig.Graphics = {
	creatureDistance = { Low = 90, Medium = 150, High = 230 } :: { [string]: number },
	enclosureDistance = { Low = 170, Medium = 260, High = 400 } :: { [string]: number },
	eggDistance = { Low = 90, Medium = 140, High = 200 } :: { [string]: number },
	particleBudget = { Low = 12, Medium = 40, High = 90 } :: { [string]: number }, -- live effect parts
	shadows = { Low = false, Medium = false, High = true } :: { [string]: boolean },
	autoLowFps = 40, -- Auto drops one step below this
	autoHighFps = 57, -- Auto climbs one step above this
	autoSampleSeconds = 8,
	cullSeconds = 0.5,
}

GameConfig.Feel = {
	shakeHatch = 0.35, -- studs
	shakeCatch = 0.6,
	shakeDecay = 5,
	fovBase = 70,
	fovKickHatch = -10,
	fovKickLevel = 6,
	fovReturnSeconds = 0.5,
	hitStopSeconds = 0.09,
	panelSeconds = 0.18,
	toastSeconds = 3.2,
	maxToasts = 3,
}

GameConfig.Music = {
	volume = 0.16,
	voices = 6,
	moods = {
		-- semitone offsets; -99 is a rest
		Cozy = { beat = 0.42, notes = { 0, 4, 7, 11, 9, 7, 4, -99, 2, 5, 9, 12, 9, 5, 2, -99 }, bass = { -12, -7, -10, -5 } },
		Exhibition = { beat = 0.3, notes = { 0, 4, 7, 12, 7, 12, 16, 12, 5, 9, 12, 17, 12, 9, 7, 4 }, bass = { -12, -12, -7, -5 } },
		Challenge = { beat = 0.24, notes = { 0, -99, 3, 0, 7, -99, 3, 7, 0, -99, 5, 3, 10, 7, 5, 3 }, bass = { -12, -9, -7, -9 } },
	} :: { [string]: { beat: number, notes: { number }, bass: { number } } },
}

GameConfig.Settings = {
	-- default, minimum and maximum of every numeric setting
	musicVolume = { default = 0.6, min = 0, max = 1 },
	sfxVolume = { default = 0.8, min = 0, max = 1 },
	sensitivity = { default = 1, min = 0.4, max = 2 },
	textScale = { default = 1, min = 0.9, max = 1.5 },
	graphics = { "Auto", "Low", "Medium", "High" },
}

return GameConfig
