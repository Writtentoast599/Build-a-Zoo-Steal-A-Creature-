--!strict
-- Every record that is saved, replicated or passed between systems.

export type Egg = {
	id: string,
	kind: string, -- a habitat name, or "Mystery" for bred eggs
	species: string, -- decided by the server when the egg is found; never sent to clients
}

export type IncubatingEgg = {
	id: string,
	kind: string,
	species: string,
	startedAt: number,
	readyAt: number,
}

export type Creature = {
	id: string,
	species: string,
	growth: number, -- 0 to 1
	comfortSum: number, -- comfort integrated over growth; the average is the final size
	exposure: { [string]: number }, -- growth gained in each habitat
	morph: string, -- "" until adult
	slot: number, -- 0 while resting in the barn
	locked: boolean,
	breedReadyAt: number,
}

export type Enclosure = {
	biome: string,
	level: number,
	warmth: number,
	greenery: number,
	water: number,
}

export type Settings = {
	musicVolume: number,
	sfxVolume: number,
	sensitivity: number,
	textScale: number,
	graphics: string,
	reduceMotion: boolean,
}

export type Weekly = {
	week: number,
	points: number,
	claimed: number, -- how many milestones have been paid
}

export type Profile = {
	version: number,
	coins: number,
	ribbons: number,
	xp: number,
	till: number,
	eggs: { Egg },
	incubator: { IncubatingEgg },
	creatures: { Creature },
	enclosures: { [string]: Enclosure }, -- keyed by slot number as text
	upgrades: { [string]: number },
	discovered: { [string]: number }, -- species id to times hatched
	mastered: { [string]: boolean }, -- species raised to adulthood; reveals the ideal climate
	breedFails: { [string]: number },
	owned: { [string]: boolean },
	equipped: { [string]: string },
	settings: Settings,
	codes: { [string]: boolean },
	receipts: { string },
	tutorialStep: number,
	borrowOpen: boolean,
	weekly: Weekly,
	lifetimeCoins: number,
	nextId: number,
	lastSeen: number,
	quarantine: { any }, -- records this build does not understand, kept untouched
}

-- What a client is told about an egg: never the species inside.
export type EggView = { id: string, kind: string }
export type IncubatingView = { id: string, kind: string, startedAt: number, readyAt: number }

export type CreatureView = {
	id: string,
	species: string,
	growth: number,
	size: number,
	comfort: number,
	morph: string,
	slot: number,
	locked: boolean,
	breedReadyAt: number,
	rate: number, -- coins per second right now
	growthPerSecond: number,
}

export type ClientState = {
	coins: number,
	ribbons: number,
	xp: number,
	till: number,
	tillCap: number,
	incomeRate: number,
	eggs: { EggView },
	incubator: { IncubatingView },
	creatures: { CreatureView },
	enclosures: { [string]: Enclosure },
	upgrades: { [string]: number },
	discovered: { [string]: number },
	mastered: { [string]: boolean },
	owned: { [string]: boolean },
	equipped: { [string]: string },
	settings: Settings,
	tutorialStep: number,
	borrowOpen: boolean,
	weekly: Weekly,
	plot: number,
}

export type Result = { ok: boolean, message: string, data: any? }

-- One-off things the server wants the client to feel.
export type Effect = { kind: string, text: string?, tone: string?, data: any? }

return {}
