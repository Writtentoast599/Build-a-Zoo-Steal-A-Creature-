--!strict
--[[
	Sound effects and music.
	Every sound ships inside the Roblox client, so nothing needs uploading.
	Music is original: a small sequencer plays one engine tone at different pitches.
]]

local SoundService = game:GetService("SoundService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Store = require(script.Parent.Parent.Core.Store)

local Audio = {}

local TONE = "rbxasset://sounds/electronicpingshort.wav"
local POP = "rbxasset://sounds/action_jump.mp3"
local LAND = "rbxasset://sounds/action_jump_land.mp3"
local SPLASH = "rbxasset://sounds/impact_water.mp3"
local REST = -99

type Cue = { id: string, volume: number, notes: { number }, gap: number }

-- notes are semitones, played one after another
local CUES: { [string]: Cue } = {
	click = { id = TONE, volume = 0.25, notes = { 12 }, gap = 0 },
	open = { id = TONE, volume = 0.2, notes = { 7, 12 }, gap = 0.05 },
	deny = { id = TONE, volume = 0.3, notes = { -5, -9 }, gap = 0.1 },
	good = { id = TONE, volume = 0.35, notes = { 4, 7, 12 }, gap = 0.07 },
	coins = { id = TONE, volume = 0.35, notes = { 12, 16, 19, 24 }, gap = 0.05 },
	pickup = { id = POP, volume = 0.5, notes = { 5 }, gap = 0 },
	build = { id = LAND, volume = 0.7, notes = { -3, 2 }, gap = 0.12 },
	water = { id = SPLASH, volume = 0.25, notes = { 7 }, gap = 0 },
	crack = { id = LAND, volume = 0.5, notes = { 10 }, gap = 0 },
	hatch = { id = TONE, volume = 0.45, notes = { 0, 4, 7, 12, 16 }, gap = 0.08 },
	hatchNew = { id = TONE, volume = 0.5, notes = { 0, 4, 7, 12, 16, 19, 24 }, gap = 0.09 },
	level = { id = TONE, volume = 0.5, notes = { 0, 7, 12, 7, 12, 19 }, gap = 0.09 },
	alert = { id = TONE, volume = 0.45, notes = { 12, 9, 12 }, gap = 0.14 },
	lose = { id = TONE, volume = 0.35, notes = { 5, 2, -3 }, gap = 0.14 },
}

local EFFECT_VOICES = 10
local effectVoices: { Sound } = {}
local musicVoices: { Sound } = {}
local effectGroup: SoundGroup
local musicGroup: SoundGroup
local effectIndex, musicIndex = 0, 0
local mood = "Cozy"

local function pitch(semitones: number): number
	return 2 ^ (semitones / 12)
end

local function makeVoices(list: { Sound }, count: number, group: SoundGroup, id: string)
	for index = 1, count do
		local sound = Instance.new("Sound")
		sound.Name = `Voice{index}`
		sound.SoundId = id
		sound.SoundGroup = group
		sound.Parent = group
		list[index] = sound
	end
end

local function playEffect(id: string, volume: number, note: number)
	effectIndex = effectIndex % EFFECT_VOICES + 1
	local voice = effectVoices[effectIndex]
	if voice.SoundId ~= id then
		voice.SoundId = id
	end
	voice.Volume = volume
	voice.PlaybackSpeed = pitch(note)
	voice:Play()
end

function Audio.play(name: string)
	local cue = CUES[name]
	if not cue or Store.get().settings.sfxVolume <= 0 then
		return
	end
	for index, note in cue.notes do
		if index == 1 or cue.gap == 0 then
			playEffect(cue.id, cue.volume, note)
		else
			task.delay(cue.gap * (index - 1), playEffect, cue.id, cue.volume, note)
		end
	end
end

function Audio.setMood(name: string)
	mood = name
end

local function playNote(note: number, volume: number)
	if note == REST then
		return
	end
	musicIndex = musicIndex % #musicVoices + 1
	local voice = musicVoices[musicIndex]
	voice.Volume = volume
	voice.PlaybackSpeed = pitch(note)
	voice:Play()
end

local function runMusic()
	local beat = 0
	local playing = mood
	while true do
		local track = GameConfig.Music.moods[mood]
		if playing ~= mood then
			playing = mood
			beat = 0
		end
		if musicGroup.Volume > 0 then
			playNote(track.notes[beat % #track.notes + 1], 0.5)
			if beat % 4 == 0 then
				playNote(track.bass[beat // 4 % #track.bass + 1], 0.7)
			end
		end
		beat += 1
		task.wait(track.beat)
	end
end

local function applyVolumes()
	local settings = Store.get().settings
	effectGroup.Volume = settings.sfxVolume
	musicGroup.Volume = settings.musicVolume * GameConfig.Music.volume
end

function Audio.start()
	effectGroup = Instance.new("SoundGroup")
	effectGroup.Name = "Effects"
	effectGroup.Parent = SoundService
	musicGroup = Instance.new("SoundGroup")
	musicGroup.Name = "Music"
	musicGroup.Parent = SoundService
	makeVoices(effectVoices, EFFECT_VOICES, effectGroup, TONE)
	makeVoices(musicVoices, GameConfig.Music.voices, musicGroup, TONE)
	applyVolumes()
	Store.watch({ "settings" }, applyVolumes)
	task.spawn(runMusic)
end

return Audio
