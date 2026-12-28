--!strict
-- Draws creatures on show and lets them hop around their enclosure.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local PlotLayout = require(Shared.Rules.PlotLayout)
local CreatureModel = require(Shared.Visual.CreatureModel)
local Net = require(script.Parent.Parent.Core.Net)
local Quality = require(script.Parent.Parent.Core.Quality)
local Store = require(script.Parent.Parent.Core.Store)
local Movers = require(script.Parent.Movers)
local Prompts = require(script.Parent.Prompts)
local View = require(script.Parent.View)

type Entry = {
	plot: Instance,
	record: Instance,
	home: CFrame,
	model: Model?,
	root: BasePart?,
	stale: boolean,
	x: number,
	z: number,
	goalX: number,
	goalZ: number,
	facing: number,
	rest: number,
	phase: number,
	connection: RBXScriptConnection,
}

local CreatureRenderer = {}

local ROAM = GameConfig.World.enclosureSize / 2 - 3
local GROUND = 0.35
local SPEED = 2.6
local HOP_HEIGHT = 0.55
local HOP_RATE = 9
local BORROW_RANGE = GameConfig.Borrow.startRange - 3

local entries: { [Instance]: Entry } = {}
local folder: Folder
local random = Random.new()

local function borrowable(entry: Entry): boolean
	return entry.plot:GetAttribute("OwnerId") ~= Players.LocalPlayer.UserId
		and entry.plot:GetAttribute("BorrowOpen") == true
		and Store.get().borrowOpen
		and entry.record:GetAttribute("Locked") ~= true
		and entry.record:GetAttribute("Stage") == "Adult"
end

local function erase(entry: Entry)
	if entry.model then
		entry.model:Destroy()
		entry.model = nil
		entry.root = nil
	end
end

local function draw(entry: Entry)
	erase(entry)
	local record = entry.record
	local species = record:GetAttribute("Species") :: string
	local model = CreatureModel.new(
		species,
		record:GetAttribute("Stage") :: string,
		record:GetAttribute("Size") :: number,
		record:GetAttribute("Morph") :: string,
		true
	)
	entry.model = model
	entry.root = model.PrimaryPart
	entry.stale = false
	if borrowable(entry) then
		-- The prompt sits by the sign, where the server measures the distance.
		-- Each resident gets its own spot, so every one of them can be chosen.
		local sign = Instance.new("Part")
		sign.Name = "BorrowPoint"
		sign.Anchored = true
		sign.CanCollide = false
		sign.Transparency = 1
		sign.Size = Vector3.one
		sign.CFrame = entry.home * CFrame.new(entry.phase - 3, 2, GameConfig.World.enclosureSize / 2 + 1.2)
		Prompts.add(sign, {
			action = "Borrow", object = GameConfig.Species[species].name, range = BORROW_RANGE, hold = 0.6,
			onTrigger = function()
				Net.request("BorrowStart", {
					owner = entry.plot:GetAttribute("OwnerId"),
					creature = record.Name,
				})
			end,
		})
		sign.Parent = model
	end
	model.Parent = folder
end

local function homeFor(plot: Instance, record: Instance): CFrame
	return PlotLayout.slotCFrame(plot:GetAttribute("Index") :: number, record:GetAttribute("Slot") :: number)
end

local function track(plot: Instance, record: Instance)
	local entry: Entry
	entry = {
		plot = plot,
		record = record,
		home = homeFor(plot, record),
		model = nil,
		root = nil,
		stale = true,
		x = random:NextNumber(-ROAM, ROAM),
		z = random:NextNumber(-ROAM, ROAM),
		goalX = 0,
		goalZ = 0,
		facing = 0,
		rest = random:NextNumber(0, 2),
		phase = random:NextNumber(0, 6),
		connection = record.AttributeChanged:Connect(function()
			entry.home = homeFor(plot, record)
			entry.stale = true
		end),
	}
	entries[record] = entry :: Entry
end

local function untrack(record: Instance)
	local entry = entries[record]
	if entry then
		entries[record] = nil
		entry.connection:Disconnect()
		erase(entry)
	end
end

local function animate(entry: Entry, root: BasePart, seconds: number, now: number)
	local lift = 0
	if entry.rest > 0 then
		entry.rest -= seconds
		-- Breathing while still.
		lift = math.sin(now * 2 + entry.phase) * 0.05
	else
		local dx, dz = entry.goalX - entry.x, entry.goalZ - entry.z
		local distance = math.sqrt(dx * dx + dz * dz)
		if distance < 0.4 then
			entry.rest = random:NextNumber(1, 4)
			entry.goalX = random:NextNumber(-ROAM, ROAM)
			entry.goalZ = random:NextNumber(-ROAM, ROAM)
		else
			local step = math.min(distance, SPEED * seconds) / distance
			entry.x += dx * step
			entry.z += dz * step
			entry.facing = math.atan2(-dx, -dz)
			lift = math.abs(math.sin(now * HOP_RATE + entry.phase)) * HOP_HEIGHT
		end
	end
	Movers.move(root, entry.home * CFrame.new(entry.x, GROUND + lift, entry.z) * CFrame.Angles(0, entry.facing, 0))
end

function CreatureRenderer.update(seconds: number, now: number)
	for _, entry in entries do
		local root = entry.root
		if root then
			animate(entry, root, seconds, now)
		end
	end
end

function CreatureRenderer.cull()
	local limit = GameConfig.Graphics.creatureDistance[Quality.tier()]
	local drawn = 0
	for _, entry in entries do
		local near = View.distance(entry.home.Position) <= limit
		if near and entry.stale and drawn < 3 then
			draw(entry)
			drawn += 1
		elseif not near and entry.model then
			erase(entry)
			entry.stale = true
		end
	end
end

local function refreshPrompts()
	for _, entry in entries do
		entry.stale = true
	end
end

function CreatureRenderer.start()
	folder = Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = Workspace
	local plots = ReplicatedStorage:WaitForChild("ZooWorld"):WaitForChild("Plots")
	for _, plot in plots:GetChildren() do
		local records = plot:WaitForChild("Creatures")
		records.ChildAdded:Connect(function(record)
			track(plot, record)
		end)
		records.ChildRemoved:Connect(untrack)
		for _, record in records:GetChildren() do
			track(plot, record)
		end
		plot:GetAttributeChangedSignal("BorrowOpen"):Connect(refreshPrompts)
	end
	Store.watch({ "borrowOpen" }, refreshPrompts)
end

return CreatureRenderer
