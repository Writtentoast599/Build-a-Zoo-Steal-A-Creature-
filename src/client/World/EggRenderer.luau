--!strict
-- Wild eggs, drawn from a pool. Each one bobs and offers a prompt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Build = require(Shared.Visual.Build)
local Audio = require(script.Parent.Parent.Fx.Audio)
local Confetti = require(script.Parent.Parent.Fx.Confetti)
local Net = require(script.Parent.Parent.Core.Net)
local Quality = require(script.Parent.Parent.Core.Quality)
local Movers = require(script.Parent.Movers)
local Prompts = require(script.Parent.Prompts)
local View = require(script.Parent.View)

type Egg = { part: Part, prompt: ProximityPrompt, id: string }
type Entry = { id: string, biome: string, position: Vector3, egg: Egg?, phase: number }

local EggRenderer = {}

local HIDDEN = CFrame.new(0, -90, 0)
local PROMPT_RANGE = GameConfig.Eggs.pickupRange - 4

local entries: { [Instance]: Entry } = {}
local pool: { Egg } = {}
local folder: Folder

local function pick(egg: Egg)
	local position = egg.part.Position
	local result = Net.request("PickEgg", { egg = egg.id })
	if result.ok then
		Audio.play("pickup")
		Confetti.burst(position, 10)
	end
end

local function makeEgg(): Egg
	local part = Build.part(folder, { size = Vector3.new(2, 2.7, 2), cframe = HIDDEN, color = Color3.new(1, 1, 1), name = "Egg" })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	local egg: Egg
	local prompt = Prompts.add(part, {
		action = "Pick up", object = "Egg", range = PROMPT_RANGE,
		onTrigger = function()
			pick(egg)
		end,
	})
	egg = { part = part, prompt = prompt, id = "" }
	return egg
end

local function show(entry: Entry)
	local egg = table.remove(pool) or makeEgg()
	egg.id = entry.id
	egg.part.Color = GameConfig.Biomes[entry.biome].morphColor
	egg.prompt.ObjectText = `{entry.biome} egg`
	egg.prompt.Enabled = true
	entry.egg = egg
end

local function hide(entry: Entry)
	local egg = entry.egg
	if egg then
		entry.egg = nil
		egg.prompt.Enabled = false
		egg.part.CFrame = HIDDEN
		table.insert(pool, egg)
	end
end

function EggRenderer.update(now: number)
	for _, entry in entries do
		local egg = entry.egg
		if egg then
			local lift = math.sin(now * 2 + entry.phase) * 0.25
			local lean = math.sin(now * 3 + entry.phase) * 0.12
			Movers.move(
				egg.part,
				CFrame.new(entry.position.X, entry.position.Y + lift, entry.position.Z) * CFrame.Angles(0, now + entry.phase, lean)
			)
		end
	end
end

function EggRenderer.cull()
	local limit = GameConfig.Graphics.eggDistance[Quality.tier()]
	for _, entry in entries do
		local near = View.distance(entry.position) <= limit
		if near and not entry.egg then
			show(entry)
		elseif not near and entry.egg then
			hide(entry)
		end
	end
end

function EggRenderer.start()
	folder = Instance.new("Folder")
	folder.Name = "Eggs"
	folder.Parent = Workspace
	local records = ReplicatedStorage:WaitForChild("ZooWorld"):WaitForChild("Eggs")
	local function track(record: Instance)
		local owner = record:GetAttribute("OwnerId")
		if owner == 0 or owner == Players.LocalPlayer.UserId then
			local position = record:GetAttribute("Position") :: Vector3
			entries[record] = {
				id = record.Name,
				biome = record:GetAttribute("Biome") :: string,
				position = position,
				phase = position.X % 6,
			}
		end
	end
	records.ChildAdded:Connect(track)
	records.ChildRemoved:Connect(function(record)
		local entry = entries[record]
		if entry then
			entries[record] = nil
			hide(entry)
		end
	end)
	for _, record in records:GetChildren() do
		track(record)
	end
end

return EggRenderer
