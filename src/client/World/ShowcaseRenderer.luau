--!strict
-- Single creatures on display: guests, the exhibition line-up, the practice zoo and carried creatures.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local PlotLayout = require(Shared.Rules.PlotLayout)
local CreatureModel = require(Shared.Visual.CreatureModel)
local Net = require(script.Parent.Parent.Core.Net)
local Prompts = require(script.Parent.Prompts)

type Exhibit = { key: string, model: Model, root: BasePart, place: () -> CFrame?, spin: number }

local ShowcaseRenderer = {}

local HIDDEN = CFrame.new(0, -90, 0)
local STAGE_GAP = 8
local exhibits: { [string]: Exhibit } = {}
local folder: Folder

local function hide(name: string)
	local exhibit = exhibits[name]
	if exhibit then
		exhibits[name] = nil
		exhibit.model:Destroy()
	end
end

-- Redraws only when the creature itself is different.
local function show(name: string, species: string, stage: string, size: number, morph: string, spin: number, place: () -> CFrame?)
	local key = `{species}{stage}{size}{morph}`
	local current = exhibits[name]
	if current and current.key == key then
		current.place = place
		return
	end
	hide(name)
	local model = CreatureModel.new(species, stage, size, morph, true)
	model.Parent = folder
	exhibits[name] = { key = key, model = model, root = model.PrimaryPart :: BasePart, place = place, spin = spin }
end

local function fixed(cframe: CFrame): () -> CFrame?
	return function()
		return cframe
	end
end

local function refreshGuest(plot: Instance)
	local species = plot:GetAttribute("GuestSpecies")
	if type(species) ~= "string" then
		hide(plot.Name)
		return
	end
	local origin = PlotLayout.plotCFrame(plot:GetAttribute("Index") :: number)
	show(
		plot.Name, species, "Adult",
		(plot:GetAttribute("GuestSize") :: number?) or 0.5,
		(plot:GetAttribute("GuestMorph") :: string?) or "",
		0.7, fixed(origin * CFrame.new(PlotLayout.Guest + Vector3.new(0, 1.1, 0)))
	)
end

local function refreshStage(record: Instance)
	local count = 0
	if record:GetAttribute("Phase") ~= "Open" then
		for _, entry in record:GetChildren() do
			local rank = entry:GetAttribute("Rank") :: number
			count = math.max(count, rank)
			-- First place stands in the middle, the rest fan out to both sides.
			local side = if rank % 2 == 0 then 1 else -1
			local x = side * (rank // 2) * STAGE_GAP
			show(
				`Stage{rank}`,
				entry:GetAttribute("Species") :: string,
				entry:GetAttribute("Stage") :: string,
				entry:GetAttribute("Size") :: number,
				entry:GetAttribute("Morph") :: string,
				0.9, fixed(CFrame.new(x, 1.5, 0))
			)
		end
	end
	for rank = count + 1, GameConfig.World.maxPlayers do
		hide(`Stage{rank}`)
	end
end

local function refreshPractice(warden: Instance)
	local species = warden:GetAttribute("Species")
	if type(species) == "string" then
		show("Practice", species, "Adult", 0.5, "", 0.7, fixed(CFrame.new(GameConfig.World.miniZooCenter + Vector3.new(0, 1.2, 0))))
	end
end

local function addReclaimPrompt(player: Player, model: Model)
	if player:GetAttribute("CarryOwner") ~= Players.LocalPlayer.UserId then
		return
	end
	Prompts.add(model.PrimaryPart :: BasePart, {
		action = "Reclaim", object = "Your creature", range = GameConfig.Borrow.reclaimRange - 1,
		onTrigger = function()
			Net.request("Reclaim", { borrower = player.UserId })
		end,
	})
end

local function refreshCarry(player: Player)
	local name = `Carry{player.UserId}`
	local species = player:GetAttribute("CarrySpecies")
	if type(species) ~= "string" then
		hide(name)
		return
	end
	show(name, species, "Baby", 0.5, (player:GetAttribute("CarryMorph") :: string?) or "", 0, function()
		local character = player.Character
		local head = character and character:FindFirstChild("Head") :: BasePart?
		return if head then head.CFrame * CFrame.new(0, 1.2, 0) else nil
	end)
	addReclaimPrompt(player, exhibits[name].model)
end

function ShowcaseRenderer.update(now: number)
	for _, exhibit in exhibits do
		local cframe = exhibit.place()
		exhibit.root.CFrame = if cframe then cframe * CFrame.Angles(0, now * exhibit.spin, 0) else HIDDEN
	end
end

function ShowcaseRenderer.start()
	folder = Instance.new("Folder")
	folder.Name = "Showcases"
	folder.Parent = Workspace
	local zooWorld = ReplicatedStorage:WaitForChild("ZooWorld")

	for _, plot in zooWorld:WaitForChild("Plots"):GetChildren() do
		plot:GetAttributeChangedSignal("GuestSpecies"):Connect(function()
			refreshGuest(plot)
		end)
		refreshGuest(plot)
	end

	local exhibition = zooWorld:WaitForChild("Exhibition")
	exhibition:GetAttributeChangedSignal("Phase"):Connect(function()
		refreshStage(exhibition)
	end)
	refreshStage(exhibition)

	local warden = zooWorld:WaitForChild("Warden")
	warden:GetAttributeChangedSignal("Species"):Connect(function()
		refreshPractice(warden)
	end)
	refreshPractice(warden)

	local practice = Instance.new("Part")
	practice.Name = "PracticePoint"
	practice.Anchored = true
	practice.CanCollide = false
	practice.Transparency = 1
	practice.Size = Vector3.one
	practice.CFrame = CFrame.new(GameConfig.World.miniZooCenter + Vector3.new(0, 3, 0))
	Prompts.add(practice, {
		action = "Borrow", object = "Practice creature", range = GameConfig.Borrow.startRange - 4, hold = 0.6,
		onTrigger = function()
			Net.request("PracticeStart")
		end,
	})
	practice.Parent = folder

	local function watchPlayer(player: Player)
		player:GetAttributeChangedSignal("CarrySpecies"):Connect(function()
			refreshCarry(player)
		end)
		refreshCarry(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		hide(`Carry{player.UserId}`)
	end)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

return ShowcaseRenderer
