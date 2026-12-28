--!strict
-- Exhibitions, the weekly board and borrowing challenges.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Calendar = require(Shared.Rules.Calendar)
local CreatureRules = require(Shared.Rules.CreatureRules)
local LevelRules = require(Shared.Rules.LevelRules)
local Format = require(Shared.Util.Format)
local Types = require(Shared.Types)
local Net = require(script.Parent.Parent.Parent.Core.Net)
local Store = require(script.Parent.Parent.Parent.Core.Store)
local Thumbnail = require(script.Parent.Parent.Thumbnail)
local UIKit = require(script.Parent.Parent.UIKit)
local Window = require(script.Parent.Parent.Window)
local Words = require(script.Parent.Parent.Words)

type Entrant = { creature: Types.CreatureView, score: number }

local SHOWN_ENTRANTS = 6

local function bestEntrants(now: number): { Entrant }
	local theme = Calendar.theme(now)
	local list: { Entrant } = {}
	for _, creature in Store.get().creatures do
		table.insert(list, {
			creature = creature,
			score = CreatureRules.beauty(creature.species, creature.growth, creature.size, creature.comfort, creature.morph, theme),
		})
	end
	table.sort(list, function(a: Entrant, b: Entrant)
		return a.score > b.score
	end)
	return table.move(list, 1, math.min(SHOWN_ENTRANTS, #list), 1, {})
end

local function entrantRow(entrant: Entrant): UIKit.Row
	local id = entrant.creature.id
	local card = UIKit.card(nil :: any, 72)
	Thumbnail.new(card.icon, entrant.creature.species, { morph = entrant.creature.morph })
	local button = UIKit.button(card.actions, "", "primary", function()
		Net.request("EnterExhibition", { creature = id })
	end)
	return {
		frame = card.frame,
		update = function(item: Entrant)
			local entered = Players.LocalPlayer:GetAttribute("ExhibitionEntry") == id
			card.title.Text = Words.name(item.creature)
			card.detail.Text = `Expected score about {math.floor(item.score + 0.5)}`
			button.setText(if entered then "✔ Entered" else "Enter")
		end,
	}
end

local function podium(record: Instance): string
	local lines = {}
	for rank = 1, GameConfig.World.maxPlayers do
		local entry = record:FindFirstChild(tostring(rank))
		if entry then
			local species = GameConfig.Species[entry:GetAttribute("Species") :: string]
			table.insert(lines, `#{rank}  {entry:GetAttribute("ZooName")}: {species.name}, {entry:GetAttribute("Score")}`)
		end
	end
	return table.concat(lines, "\n")
end

local function milestoneText(weekly: Types.Weekly): string
	local nextGoal = GameConfig.Exhibition.milestones[weekly.claimed + 1]
	return if nextGoal
		then `{weekly.points}/{nextGoal.points} points to win 🎀 {nextGoal.ribbons}`
		else `{weekly.points} points. Every weekly goal is complete!`
end

local function boardText(): string
	local encoded = ReplicatedStorage:WaitForChild("ZooWorld"):GetAttribute("WeeklyBoard")
	if type(encoded) ~= "string" then
		return "The board is warming up."
	end
	local lines = {}
	for rank, row in HttpService:JSONDecode(encoded) do
		table.insert(lines, `{rank}.  {row.name}   {row.value}`)
	end
	return if #lines > 0 then table.concat(lines, "\n") else "Nobody yet. Be the first!"
end

local function buildBorrowing(parent: Frame): () -> ()
	UIKit.section(parent, "Borrowing challenges", 7)
	local card = UIKit.card(parent, 0)
	card.frame.LayoutOrder = 8
	local toggle = UIKit.button(card.actions, "", "primary", function()
		Net.request("BorrowToggle", { open = not Store.get().borrowOpen })
	end)
	return function()
		local state = Store.get()
		local config = GameConfig.Borrow
		local unlocked = LevelRules.levelFor(state.xp) >= GameConfig.Levels.borrowLevel
		card.title.Text = if state.borrowOpen then "Your zoo is open" else "Your zoo is closed"
		card.detail.Text = if unlocked
			then `Completely optional. While open, you can borrow unlocked adults from other open zoos, and they can borrow yours. Creatures always come back, keep earning for their owner, and the owner is paid. Carry one home within {config.carrySeconds} seconds for 🎀 {config.borrowerRibbons}. To practise, visit Professor Pip's mini zoo behind the north plots.`
			else `Unlocks at zoo level {GameConfig.Levels.borrowLevel}. It is always optional and nobody can lose a creature.`
		toggle.setText(if state.borrowOpen then "Close my zoo" else "Open my zoo")
		toggle.setEnabled(unlocked)
	end
end

return {
	name = "Compete",
	icon = "🏆",
	mount = function(parent, cleaner)
		local record = ReplicatedStorage:WaitForChild("ZooWorld"):WaitForChild("Exhibition")
		local show = UIKit.card(parent, 0)
		show.frame.LayoutOrder = 1
		UIKit.section(parent, "Your best entries", 2)
		local list = UIKit.group(parent, 3)
		local empty = UIKit.text(parent, "Hatch a creature first, then bring it to the show.", 16, { LayoutOrder = 4 })
		local week = UIKit.card(parent, 0)
		week.frame.LayoutOrder = 5
		local weekBar = UIKit.bar(week.body, UIKit.Colors.gold)
		local board = UIKit.card(parent, 0)
		board.frame.LayoutOrder = 6
		board.title.Text = "This week's best"
		local renderBorrowing = buildBorrowing(parent)
		local sync = UIKit.keyed(list, entrantRow)

		local function render()
			local now = Workspace:GetServerTimeNow()
			local theme = Calendar.theme(now)
			local phase = record:GetAttribute("Phase")
			local left = ((record:GetAttribute("EndsAt") :: number?) or now) - now
			show.title.Text = theme.name
			show.detail.Text = if phase == "Open"
				then `{theme.hint}\nEntries close in {Format.time(left)}`
				else `{if phase == "Judging" then "The judges are scoring..." else "Results"}\n{podium(record)}`
			local entrants = bestEntrants(now)
			empty.Visible = #entrants == 0
			sync(entrants, function(item: Entrant)
				return `{item.creature.id}{item.creature.morph}`
			end)
			local weekly = Store.get().weekly
			local nextGoal = GameConfig.Exhibition.milestones[weekly.claimed + 1]
			week.title.Text = `Weekly goals, {Format.time(Calendar.secondsLeftInWeek(now))} left`
			week.detail.Text = milestoneText(weekly)
			weekBar.set(if nextGoal then weekly.points / nextGoal.points else 1)
			board.detail.Text = boardText()
			renderBorrowing()
		end
		cleaner.add(Store.watch({ "creatures", "weekly", "borrowOpen", "xp" }, render))
		UIKit.every(cleaner, 1, render)
	end,
} :: Window.Panel
