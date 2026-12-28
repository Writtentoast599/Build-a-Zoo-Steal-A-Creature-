--!strict
-- Gives each player a zoo, spawns them in it and publishes how it looks.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local PlotLayout = require(Shared.Rules.PlotLayout)
local Types = require(Shared.Types)
local CreatureRules = require(Shared.Rules.CreatureRules)
local DataService = require(script.Parent.Parent.Data.DataService)
local MapBuilder = require(script.Parent.Parent.World.MapBuilder)
local MovementGuard = require(script.Parent.Parent.Net.MovementGuard)
local Router = require(script.Parent.Parent.Net.Router)
local ZooWorld = require(script.Parent.Parent.World.ZooWorld)
local ZooMath = require(script.Parent.ZooMath)

local PlotService = {}

local RESPAWN_SECONDS = 3
local owners: { [number]: Player } = {}

function PlotService.plotOf(player: Player): number?
	local plot = player:GetAttribute("Plot")
	return if type(plot) == "number" then plot else nil
end

function PlotService.publishHeader(player: Player, profile: Types.Profile)
	local plot = PlotService.plotOf(player)
	if not plot then
		return
	end
	local onShow = 0
	for _, creature in profile.creatures do
		if creature.slot > 0 then
			onShow += 1
		end
	end
	local visitors = GameConfig.Visitors
	local level = ZooMath.level(profile)
	ZooWorld.write(ZooWorld.Plots, `Plot{plot}`, {
		OwnerId = player.UserId,
		OwnerName = player.DisplayName,
		Level = level,
		Visitors = if onShow > 0
			then math.min(visitors.maxPerZoo, visitors.basePerZoo + onShow * visitors.perCreature)
			else 0,
		BorrowOpen = profile.borrowOpen,
		Decoration = profile.equipped.decoration,
		Outfit = profile.equipped.outfit,
		Display = profile.equipped.display,
	})
	MapBuilder.dressPlot(plot, `{player.DisplayName}'s Zoo`, level, profile.equipped.architecture)
end

function PlotService.publishEnclosure(player: Player, profile: Types.Profile, slot: number)
	local plot = PlotService.plotOf(player)
	local enclosure = ZooMath.enclosure(profile, slot)
	if plot and enclosure then
		ZooWorld.write((ZooWorld.plot(plot) :: any).Enclosures, tostring(slot), {
			Biome = enclosure.biome,
			Level = enclosure.level,
			Greenery = enclosure.greenery,
			Water = enclosure.water,
			Warmth = enclosure.warmth,
		})
	end
end

-- Rounded, so slow growth does not send an update every second.
function PlotService.publishedSize(creature: Types.Creature): number
	return math.floor(CreatureRules.size(creature) * 20 + 0.5) / 20
end

-- Resting creatures are private, so only creatures on show are published.
function PlotService.publishCreature(player: Player, profile: Types.Profile, creature: Types.Creature)
	local plot = PlotService.plotOf(player)
	if not plot then
		return
	end
	local creatures = (ZooWorld.plot(plot) :: any).Creatures
	if creature.slot == 0 then
		ZooWorld.erase(creatures, creature.id)
		return
	end
	ZooWorld.write(creatures, creature.id, {
		Species = creature.species,
		Stage = CreatureRules.stage(creature.growth),
		Size = PlotService.publishedSize(creature),
		Happy = ZooMath.comfort(profile, creature) >= 0.6,
		Morph = creature.morph,
		Slot = creature.slot,
		Locked = creature.locked,
	})
end

function PlotService.eraseCreature(player: Player, id: string)
	local plot = PlotService.plotOf(player)
	if plot then
		ZooWorld.erase((ZooWorld.plot(plot) :: any).Creatures, id)
	end
end

function PlotService.publishAll(player: Player, profile: Types.Profile)
	for slot in profile.enclosures do
		PlotService.publishEnclosure(player, profile, tonumber(slot) :: number)
	end
	for _, creature in profile.creatures do
		PlotService.publishCreature(player, profile, creature)
	end
	PlotService.publishHeader(player, profile)
end

local function clearPlot(plot: number)
	local record = ZooWorld.plot(plot) :: any
	record.Enclosures:ClearAllChildren()
	record.Creatures:ClearAllChildren()
	for key in record:GetAttributes() do
		if key ~= "Index" then
			record:SetAttribute(key, if key == "OwnerId" then 0 else nil)
		end
	end
	MapBuilder.clearPlot(plot)
end

local function spawnCharacter(player: Player)
	if player.Parent == Players then
		player:LoadCharacterAsync()
	end
end

local function watchCharacter(player: Player)
	player.CharacterAdded:Connect(function(character)
		MovementGuard.forgive(player)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.WalkSpeed = GameConfig.World.walkSpeed
		humanoid.Died:Once(function()
			task.wait(RESPAWN_SECONDS)
			spawnCharacter(player)
		end)
	end)
end

local function assign(player: Player, profile: Types.Profile)
	for plot = 1, PlotLayout.plotCount() do
		if not owners[plot] then
			owners[plot] = player
			player:SetAttribute("Plot", plot)
			player.RespawnLocation = MapBuilder.spawnFor(plot)
			PlotService.publishAll(player, profile)
			watchCharacter(player)
			spawnCharacter(player)
			return
		end
	end
	player:Kick("This server is full of zoos. Please join another one. Nothing is lost.")
end

local function free(player: Player)
	for plot, owner in owners do
		if owner == player then
			owners[plot] = nil
			clearPlot(plot)
		end
	end
end

function PlotService.sendHome(player: Player)
	local plot = PlotService.plotOf(player)
	local character = player.Character
	if plot and character then
		MovementGuard.forgive(player)
		character:PivotTo(PlotLayout.plotCFrame(plot) * CFrame.new(PlotLayout.Spawn))
	end
end

function PlotService.start()
	DataService.loaded.connect(assign)
	Players.PlayerRemoving:Connect(free)
	Router.on("GoHome", {}, function(player)
		if player:GetAttribute("CarrySpecies") then
			return false, "You have to walk while carrying a creature."
		end
		PlotService.sendHome(player)
		return true, "Welcome home."
	end)
end

return PlotService
