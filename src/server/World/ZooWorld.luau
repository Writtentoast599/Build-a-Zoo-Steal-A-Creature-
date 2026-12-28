--!strict
--[[
	The public record of the world: folders and attributes under
	ReplicatedStorage.ZooWorld. Clients draw from it; only the server writes it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PlotLayout = require(Shared.Rules.PlotLayout)

local ZooWorld = {}

local function folder(name: string, parent: Instance): Folder
	local item = Instance.new("Folder")
	item.Name = name
	item.Parent = parent
	return item
end

local root = Instance.new("Folder")
root.Name = "ZooWorld"

ZooWorld.Root = root
ZooWorld.Eggs = folder("Eggs", root)
ZooWorld.Plots = folder("Plots", root)
ZooWorld.Exhibition = folder("Exhibition", root)
ZooWorld.Warden = folder("Warden", root)

for plot = 1, PlotLayout.plotCount() do
	local item = folder(`Plot{plot}`, ZooWorld.Plots)
	item:SetAttribute("Index", plot)
	item:SetAttribute("OwnerId", 0)
	folder("Enclosures", item)
	folder("Creatures", item)
end

function ZooWorld.plot(plot: number): Folder
	return ZooWorld.Plots:FindFirstChild(`Plot{plot}`) :: Folder
end

-- Creates or updates a record. Unchanged attributes are not sent again.
function ZooWorld.write(parent: Instance, name: string, attributes: { [string]: any }): Instance
	local record = parent:FindFirstChild(name)
	local isNew = record == nil
	local target: Instance = record or Instance.new("Folder")
	for key, value in attributes do
		if target:GetAttribute(key) ~= value then
			target:SetAttribute(key, value)
		end
	end
	if isNew then
		target.Name = name
		target.Parent = parent
	end
	return target
end

function ZooWorld.erase(parent: Instance, name: string)
	local record = parent:FindFirstChild(name)
	if record then
		record:Destroy()
	end
end

function ZooWorld.start()
	root.Parent = ReplicatedStorage
end

return ZooWorld
