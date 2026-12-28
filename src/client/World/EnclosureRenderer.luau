--!strict
-- Draws enclosures from their public records, near the camera only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local PlotLayout = require(Shared.Rules.PlotLayout)
local LevelRules = require(Shared.Rules.LevelRules)
local Cleaner = require(Shared.Util.Cleaner)
local Build = require(Shared.Visual.Build)
local Quality = require(script.Parent.Parent.Core.Quality)
local Store = require(script.Parent.Parent.Core.Store)
local Prompts = require(script.Parent.Prompts)
local View = require(script.Parent.View)

type Entry = { plot: Instance, record: Instance, slot: number, cframe: CFrame, model: Folder?, stale: boolean, cleaner: Cleaner.Cleaner }

local EnclosureRenderer = {}

local SIZE = GameConfig.World.enclosureSize
local WATER = Color3.fromRGB(110, 190, 230)
local MANAGE_RANGE = 12

local entries: { [Instance]: Entry } = {}
local pads: { [number]: Folder } = {}
local folder: Folder
local openSlot: (slot: number) -> () = function() end

local function buildFence(model: Folder, cframe: CFrame, level: number)
	local color = Color3.fromRGB(190, 150, 110):Lerp(Color3.fromRGB(245, 215, 130), (level - 1) / GameConfig.Enclosures.maxLevel)
	local half = SIZE / 2
	for _, side in { -1, 1 } do
		Build.part(model, { size = Vector3.new(SIZE, 0.5, 0.4), cframe = cframe * CFrame.new(0, 1.7, side * half), color = color })
		Build.part(model, { size = Vector3.new(0.4, 0.5, SIZE), cframe = cframe * CFrame.new(side * half, 1.7, 0), color = color })
		Build.part(model, { size = Vector3.new(SIZE, 0.9, 0.5), cframe = cframe * CFrame.new(0, 0.6, side * half), color = color, collide = true })
		Build.part(model, { size = Vector3.new(0.5, 0.9, SIZE), cframe = cframe * CFrame.new(side * half, 0.6, 0), color = color, collide = true })
		for _, other in { -1, 1 } do
			Build.part(model, { size = Vector3.new(0.9, 3, 0.9), cframe = cframe * CFrame.new(side * half, 1.5, other * half), color = color })
		end
	end
end

-- The climate is visible: more greenery means more bushes, more water means a larger pond.
local function buildClimate(model: Folder, cframe: CFrame, record: Instance)
	local biome = GameConfig.Biomes[record:GetAttribute("Biome") :: string]
	local greenery = record:GetAttribute("Greenery") :: number
	local water = record:GetAttribute("Water") :: number
	Build.part(model, { size = Vector3.new(SIZE, 0.3, SIZE), cframe = cframe * CFrame.new(0, 0.2, 0), color = biome.ground, collide = true })
	for index = 1, math.ceil(greenery / 2) do
		local angle = index * 2.4
		Build.part(model, {
			size = Vector3.one * (1.2 + index % 3 * 0.4),
			cframe = cframe * CFrame.new(math.cos(angle) * SIZE * 0.4, 0.7, math.sin(angle) * SIZE * 0.4),
			color = biome.prop, shape = Enum.PartType.Ball,
		})
	end
	if water > 0 then
		local width = 1.5 + water * 0.5
		Build.part(model, {
			size = Vector3.new(0.12, width, width), cframe = cframe * CFrame.new(-SIZE * 0.2, 0.36, -SIZE * 0.2) * CFrame.Angles(0, 0, math.pi / 2),
			color = WATER, material = Enum.Material.Glass, shape = Enum.PartType.Cylinder,
		})
	end
end

local function buildDecoration(model: Folder, cframe: CFrame, id: string)
	local style = GameConfig.Cosmetics[id]
	if not style or style.prop == "None" then
		return
	end
	for _, side in { -1, 1 } do
		local at = cframe * CFrame.new(side * (SIZE / 2 - 1.6), 0, SIZE / 2 + 0.9)
		if style.prop == "Flower" then
			Build.part(model, { size = Vector3.new(2.4, 0.8, 0.9), cframe = at * CFrame.new(0, 0.6, 0), color = style.secondary })
			Build.part(model, { size = Vector3.one * 0.9, cframe = at * CFrame.new(-0.5, 1.3, 0), color = style.primary, shape = Enum.PartType.Ball })
			Build.part(model, { size = Vector3.one * 0.9, cframe = at * CFrame.new(0.5, 1.3, 0), color = style.primary, shape = Enum.PartType.Ball })
		elseif style.prop == "Lantern" then
			Build.part(model, { size = Vector3.new(0.3, 4, 0.3), cframe = at * CFrame.new(0, 2, 0), color = style.secondary })
			Build.part(model, { size = Vector3.one * 1.1, cframe = at * CFrame.new(0, 4.2, 0), color = style.primary, material = Enum.Material.Neon, shape = Enum.PartType.Ball })
		else
			Build.part(model, { size = Vector3.new(0.9, 2.4, 0.9), cframe = at * CFrame.new(0, 1.1, 0) * CFrame.Angles(0.2, 0.5, 0.2), color = style.primary, material = Enum.Material.Glass })
		end
	end
end

local function isMine(plot: Instance): boolean
	return plot:GetAttribute("OwnerId") == Players.LocalPlayer.UserId
end

local function draw(entry: Entry)
	if entry.model then
		entry.model:Destroy()
	end
	local model = Instance.new("Folder")
	model.Name = "Enclosure"
	local biome = entry.record:GetAttribute("Biome") :: string
	local level = entry.record:GetAttribute("Level") :: number
	buildClimate(model, entry.cframe, entry.record)
	buildFence(model, entry.cframe, level)
	buildDecoration(model, entry.cframe, entry.plot:GetAttribute("Decoration") :: string)

	local display = GameConfig.Cosmetics[entry.plot:GetAttribute("Display") :: string] or GameConfig.Cosmetics.WoodDisplay
	local label = Build.sign(model, {
		size = Vector3.new(7, 2, 0.3),
		cframe = entry.cframe * CFrame.new(0, 2.6, SIZE / 2 + 0.6),
		color = display.primary,
	}, Enum.NormalId.Back, `{biome}  Lv {level}`, display.secondary)
	if isMine(entry.plot) then
		Prompts.add((label.Parent :: any).Parent, {
			action = "Manage", object = `{biome} enclosure`, range = MANAGE_RANGE,
			onTrigger = function()
				openSlot(entry.slot)
			end,
		})
	end
	model.Parent = folder
	entry.model = model
	entry.stale = false
end

local function track(plot: Instance, record: Instance)
	local slot = tonumber(record.Name)
	if not slot then
		return
	end
	local cleaner = Cleaner.new()
	local entry: Entry = {
		plot = plot,
		record = record,
		slot = slot,
		cframe = PlotLayout.slotCFrame(plot:GetAttribute("Index") :: number, slot),
		stale = true,
		cleaner = cleaner,
	}
	entries[record] = entry
	local function markStale()
		entry.stale = true
	end
	cleaner.add(record.AttributeChanged:Connect(markStale))
	cleaner.add(plot:GetAttributeChangedSignal("Decoration"):Connect(markStale))
	cleaner.add(plot:GetAttributeChangedSignal("Display"):Connect(markStale))
end

local function untrack(record: Instance)
	local entry = entries[record]
	if entry then
		entries[record] = nil
		entry.cleaner.clean()
		if entry.model then
			entry.model:Destroy()
		end
	end
end

-- Outlined spaces show the owner where the next enclosure can go.
local function refreshPads()
	local state = Store.get()
	local open = if state.plot > 0 then LevelRules.slotsAt(LevelRules.levelFor(state.xp)) else 0
	for slot = 1, #GameConfig.Levels.slotUnlocks do
		local wanted = slot <= open and not state.enclosures[tostring(slot)]
		local pad = pads[slot]
		if wanted and not pad then
			pad = Instance.new("Folder")
			pad.Name = `Pad{slot}`
			local cframe = PlotLayout.slotCFrame(state.plot, slot)
			Build.part(pad, { size = Vector3.new(SIZE, 0.2, SIZE), cframe = cframe * CFrame.new(0, 0.25, 0), color = Color3.fromRGB(255, 250, 235), transparency = 0.45 })
			local label = Build.sign(pad, {
				size = Vector3.new(7, 2, 0.3), cframe = cframe * CFrame.new(0, 2.2, SIZE / 2 + 0.6), color = Color3.fromRGB(0, 114, 178),
			}, Enum.NormalId.Back, "+ Build here", Color3.new(1, 1, 1))
			Prompts.add((label.Parent :: any).Parent, {
				action = "Build", object = "Empty space", range = MANAGE_RANGE,
				onTrigger = function()
					openSlot(slot)
				end,
			})
			pad.Parent = folder
			pads[slot] = pad
		elseif not wanted and pad then
			pad:Destroy()
			pads[slot] = nil :: any
		end
	end
end

-- Called a couple of times a second, never per frame. Draws at most a few enclosures per call.
function EnclosureRenderer.cull()
	local limit = GameConfig.Graphics.enclosureDistance[Quality.tier()]
	local drawn = 0
	for _, entry in entries do
		local near = View.distance(entry.cframe.Position) <= limit
		if near and entry.stale and drawn < 3 then
			draw(entry)
			drawn += 1
		elseif not near and entry.model then
			entry.model:Destroy()
			entry.model = nil
			entry.stale = true
		end
	end
end

function EnclosureRenderer.start(onOpenSlot: (slot: number) -> ())
	openSlot = onOpenSlot
	folder = Instance.new("Folder")
	folder.Name = "Enclosures"
	folder.Parent = Workspace
	local plots = ReplicatedStorage:WaitForChild("ZooWorld"):WaitForChild("Plots")
	for _, plot in plots:GetChildren() do
		local records = plot:WaitForChild("Enclosures")
		records.ChildAdded:Connect(function(record)
			track(plot, record)
		end)
		records.ChildRemoved:Connect(untrack)
		for _, record in records:GetChildren() do
			track(plot, record)
		end
	end
	Store.watch({ "plot", "enclosures", "xp" }, refreshPads)
	refreshPads()
end

return EnclosureRenderer
