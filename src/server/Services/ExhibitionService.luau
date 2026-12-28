--!strict
-- The plaza show: Open for entries, Judging, Results, then around again.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local Calendar = require(Shared.Rules.Calendar)
local CreatureRules = require(Shared.Rules.CreatureRules)
local Types = require(Shared.Types)
local DataService = require(script.Parent.Parent.Data.DataService)
local Router = require(script.Parent.Parent.Net.Router)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local ZooWorld = require(script.Parent.Parent.World.ZooWorld)
local Telemetry = require(script.Parent.Telemetry)
local Wallet = require(script.Parent.Wallet)
local ZooMath = require(script.Parent.ZooMath)

type Contestant = {
	player: Player?,
	name: string,
	species: string,
	stage: string,
	size: number,
	morph: string,
	score: number,
}

local ExhibitionService = {}

local config = GameConfig.Exhibition
local random = Random.new()
local entries: { [Player]: string } = {} -- creature id
local phase = "Open"

local function setPhase(name: string, seconds: number)
	phase = name
	local record = ZooWorld.Exhibition
	local theme = Calendar.theme(os.time())
	record:SetAttribute("Theme", theme.name)
	record:SetAttribute("Hint", theme.hint)
	record:SetAttribute("EndsAt", Workspace:GetServerTimeNow() + seconds)
	record:SetAttribute("Phase", name)
end

-- Starts a new week's score when the calendar has moved on.
function ExhibitionService.refreshWeek(player: Player, profile: Types.Profile)
	local week = Calendar.week(os.time())
	if profile.weekly.week ~= week then
		profile.weekly = { week = week, points = 0, claimed = 0 }
		StateSync.mark(player, "weekly")
	end
end

local function contestantFor(player: Player, creatureId: string): Contestant?
	local profile = DataService.get(player)
	local creature = profile and ZooMath.creature(profile, creatureId)
	if not profile or not creature then
		return nil
	end
	local size = CreatureRules.size(creature)
	return {
		player = player,
		name = player.DisplayName,
		species = creature.species,
		stage = CreatureRules.stage(creature.growth),
		size = size,
		morph = creature.morph,
		score = CreatureRules.beauty(
			creature.species,
			creature.growth,
			size,
			ZooMath.comfort(profile, creature),
			creature.morph,
			Calendar.theme(os.time())
		),
	}
end

-- Rivals bring something of the same rarity, so they look like a fair match.
local function addRivals(contestants: { Contestant })
	local average = 0
	for _, contestant in contestants do
		average += contestant.score / #contestants
	end
	local rarity = GameConfig.Species[contestants[1].species].rarity
	local choices = {}
	for id, species in GameConfig.Species do
		if species.rarity == rarity then
			table.insert(choices, id)
		end
	end
	local names = table.clone(config.rivals)
	random:Shuffle(names)
	for index = 1, config.places - #contestants do
		table.insert(contestants, {
			name = names[index],
			species = choices[random:NextInteger(1, #choices)],
			stage = "Adult",
			size = random:NextNumber(0.3, 0.9),
			morph = "",
			score = average * random:NextNumber(config.rivalScore[1], config.rivalScore[2]),
		})
	end
end

local function judge(): { Contestant }
	local contestants: { Contestant } = {}
	for player, creatureId in entries do
		local contestant = contestantFor(player, creatureId)
		if contestant then
			table.insert(contestants, contestant)
		end
	end
	if #contestants == 0 then
		return contestants
	end
	addRivals(contestants)
	for _, contestant in contestants do
		contestant.score *= random:NextNumber(1 - config.luck, 1 + config.luck)
	end
	table.sort(contestants, function(a: Contestant, b: Contestant)
		return a.score > b.score
	end)
	return contestants
end

local function publish(contestants: { Contestant })
	ZooWorld.Exhibition:ClearAllChildren()
	for rank, contestant in contestants do
		ZooWorld.write(ZooWorld.Exhibition, tostring(rank), {
			Rank = rank,
			ZooName = contestant.name,
			Species = contestant.species,
			Stage = contestant.stage,
			Size = contestant.size,
			Morph = contestant.morph,
			Score = math.floor(contestant.score + 0.5),
		})
	end
end

local function payMilestones(player: Player, profile: Types.Profile)
	local weekly = profile.weekly
	while config.milestones[weekly.claimed + 1] and weekly.points >= config.milestones[weekly.claimed + 1].points do
		weekly.claimed += 1
		local prize = config.milestones[weekly.claimed]
		Wallet.addRibbons(player, profile, prize.ribbons, "WeeklyMilestone")
		StateSync.effect(player, "notice", `Weekly goal reached: +{prize.ribbons} ribbons!`, "good")
	end
end

local function award(contestants: { Contestant })
	for rank, contestant in contestants do
		local player = contestant.player
		local profile = player and DataService.get(player)
		if player and profile then
			local prize = config.prizes[math.min(rank, #config.prizes)]
			ExhibitionService.refreshWeek(player, profile)
			profile.weekly.points += prize.points
			StateSync.mark(player, "weekly")
			Wallet.addRibbons(player, profile, prize.ribbons, "Exhibition")
			Wallet.addCoins(player, profile, prize.coins * ZooMath.level(profile), "Exhibition")
			Wallet.addXp(player, profile, GameConfig.Xp.exhibition)
			payMilestones(player, profile)
			Telemetry.custom(player, "ExhibitionRank", rank)
			StateSync.effect(player, "exhibition", `You placed #{rank}! +{prize.ribbons} ribbons`, "good", { rank = rank })
		end
	end
end

local function runRound()
	table.clear(entries)
	publish({})
	setPhase("Open", config.openSeconds)
	task.wait(config.openSeconds)
	local contestants = judge()
	if #contestants == 0 then
		return
	end
	publish(contestants)
	setPhase("Judging", config.judgingSeconds)
	task.wait(config.judgingSeconds)
	setPhase("Results", config.resultsSeconds)
	award(contestants)
	task.wait(config.resultsSeconds)
end

local function enter(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	if phase ~= "Open" then
		return false, "The judges are busy. Entries open again in a moment."
	end
	local creature = ZooMath.creature(profile, payload.creature)
	if not creature then
		return false, "That creature is not in your zoo."
	end
	local swapped = entries[player] ~= nil
	entries[player] = creature.id
	player:SetAttribute("ExhibitionEntry", creature.id)
	local name = GameConfig.Species[creature.species].name
	return true, if swapped then `Switched your entry to {name}.` else `{name} is entered. Good luck!`
end

function ExhibitionService.start()
	DataService.loaded.connect(ExhibitionService.refreshWeek)
	Players.PlayerRemoving:Connect(function(player)
		entries[player] = nil
	end)
	Router.on("EnterExhibition", {}, enter)
	setPhase("Open", config.openSeconds)
	task.spawn(function()
		while true do
			runRound()
			for _, player in Players:GetPlayers() do
				player:SetAttribute("ExhibitionEntry", nil)
			end
		end
	end)
end

return ExhibitionService
