--!strict
-- Builds the whole static map from primitives at boot, and dresses each plot for its owner.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local PlotLayout = require(Shared.Rules.PlotLayout)
local Build = require(Shared.Visual.Build)

type PlotParts = {
	primary: { BasePart },
	secondary: { BasePart },
	title: TextLabel,
	props: Folder,
	spawnPoint: SpawnLocation,
}
type Board = { title: TextLabel, rows: TextLabel }

local MapBuilder = {}

local world = GameConfig.World
local rgb = Color3.fromRGB
local GRASS = rgb(150, 210, 120)
local STONE = rgb(222, 212, 196)
local PATH = rgb(236, 222, 190)
local HEDGE = rgb(92, 158, 88)
local INK = rgb(50, 45, 60)
local CREAM = rgb(255, 250, 238)
local MAP_SIZE = Vector3.new(720, 4, 620)

local map = Instance.new("Folder")
map.Name = "ZooMap"
local plots: { [number]: PlotParts } = {}
local boards: { [string]: Board } = {}

local function slab(parent: Instance, center: Vector3, size: Vector3, color: Color3, material: Enum.Material?): Part
	return Build.part(parent, { size = size, cframe = CFrame.new(center), color = color, material = material, collide = true })
end

local function buildGround()
	slab(map, Vector3.new(0, -MAP_SIZE.Y / 2, 0), MAP_SIZE, GRASS, Enum.Material.Grass)
	slab(map, Vector3.new(0, 0.05, 0), Vector3.new(world.plazaSize.X, 0.3, world.plazaSize.Z), STONE)
	-- Invisible walls keep everyone on the map.
	for _, side in { -1, 1 } do
		Build.part(map, {
			size = Vector3.new(4, 80, MAP_SIZE.Z),
			cframe = CFrame.new(side * MAP_SIZE.X / 2, 40, 0),
			color = GRASS, transparency = 1, collide = true, name = "Edge",
		})
		Build.part(map, {
			size = Vector3.new(MAP_SIZE.X, 80, 4),
			cframe = CFrame.new(0, 40, side * MAP_SIZE.Z / 2),
			color = GRASS, transparency = 1, collide = true, name = "Edge",
		})
	end
	-- The path to Professor Pip runs between two north plots.
	local lane = world.plotSpacing / 2
	slab(map, Vector3.new(lane, 0.05, -130), Vector3.new(12, 0.2, 170), PATH)
	slab(map, Vector3.new(lane / 2, 0.05, -209), Vector3.new(lane, 0.2, 12), PATH)
end

local function buildStage()
	local stage = Instance.new("Folder")
	stage.Name = "Stage"
	stage.Parent = map
	slab(stage, Vector3.new(0, 0.7, 0), Vector3.new(56, 1.2, 20), rgb(120, 90, 150))
	slab(stage, Vector3.new(0, 1.35, 0), Vector3.new(52, 0.2, 17), CREAM)
	for _, side in { -1, 1 } do
		Build.part(stage, {
			size = Vector3.new(1.4, 14, 1.4), cframe = CFrame.new(side * 27, 7, 0), color = rgb(245, 200, 100), collide = true,
		})
	end
	for _, facing in { 0, math.pi } do
		Build.sign(stage, {
			size = Vector3.new(54, 4, 0.6),
			cframe = CFrame.new(0, 14, 0) * CFrame.Angles(0, facing, 0) * CFrame.new(0, 0, 0.4),
			color = rgb(120, 90, 150),
		}, Enum.NormalId.Back, "Zoo Exhibition", CREAM)
	end
end

local function buildBoard(key: string, position: Vector3, facing: number, title: string)
	local cframe = CFrame.new(position) * CFrame.Angles(0, facing, 0)
	Build.part(map, { size = Vector3.new(19, 15, 0.8), cframe = cframe, color = rgb(110, 80, 60), collide = true })
	local titleLabel = Build.sign(map, {
		size = Vector3.new(18, 2.6, 0.3), cframe = cframe * CFrame.new(0, 5.6, 0.5), color = rgb(245, 200, 100),
	}, Enum.NormalId.Back, title, INK)
	local rows = Build.sign(map, {
		size = Vector3.new(18, 10.6, 0.3), cframe = cframe * CFrame.new(0, -1.4, 0.5), color = CREAM,
	}, Enum.NormalId.Back, "Be the first on the board!", INK)
	boards[key] = { title = titleLabel, rows = rows }
end

local function buildProp(parent: Instance, biome: string, position: Vector3, height: number)
	local color = GameConfig.Biomes[biome].prop
	if biome == "Meadow" then
		Build.part(parent, { size = Vector3.new(1.4, height, 1.4), cframe = CFrame.new(position + Vector3.new(0, height / 2, 0)), color = rgb(130, 95, 70), collide = true })
		Build.part(parent, { size = Vector3.one * height, cframe = CFrame.new(position + Vector3.new(0, height * 1.3, 0)), color = color, shape = Enum.PartType.Ball })
	elseif biome == "Lagoon" then
		for index = -1, 1 do
			Build.part(parent, { size = Vector3.new(0.8, height * 0.7, 0.8), cframe = CFrame.new(position) * CFrame.Angles(0, 0, index * 0.5) * CFrame.new(0, height * 0.35, 0), color = color })
		end
	elseif biome == "Desert" then
		Build.part(parent, { size = Vector3.new(1.6, height, 1.6), cframe = CFrame.new(position + Vector3.new(0, height / 2, 0)), color = color, collide = true })
		Build.part(parent, { size = Vector3.new(4, 1.2, 1.2), cframe = CFrame.new(position + Vector3.new(0, height * 0.6, 0)), color = color })
	else
		Build.part(parent, { size = Vector3.new(2, height * 1.2, 2), cframe = CFrame.new(position + Vector3.new(0, height * 0.5, 0)) * CFrame.Angles(0.2, height, 0.15), color = color, material = Enum.Material.Ice, collide = true })
	end
end

local function buildZone(biome: string)
	local definition = GameConfig.Biomes[biome]
	local center = definition.zoneCenter
	local zone = Instance.new("Folder")
	zone.Name = biome
	zone.Parent = map
	slab(zone, center + Vector3.new(0, 0.05, 0), Vector3.new(world.zoneSize, 0.4, world.zoneSize), definition.ground)
	-- A fixed seed gives every server the same scenery.
	local random = Random.new(definition.order)
	local reach = world.zoneSize / 2 - 4
	for index = 1, 14 do
		local angle = index / 14 * math.pi * 2
		local distance = reach * random:NextNumber(0.7, 1)
		buildProp(zone, biome, center + Vector3.new(math.cos(angle) * distance, 0.2, math.sin(angle) * distance), random:NextNumber(4, 7))
	end
	local side = -math.sign(center.X)
	local text = if definition.unlockLevel > 1 then `{biome}  (zoo level {definition.unlockLevel})` else biome
	Build.sign(zone, {
		size = Vector3.new(20, 5, 0.6),
		cframe = CFrame.new(center + Vector3.new(side * 44, 7, 0)) * CFrame.Angles(0, side * math.pi / 2, 0),
		color = rgb(110, 80, 60),
	}, Enum.NormalId.Back, text, CREAM)
end

local function buildMiniZoo()
	local center = world.miniZooCenter
	local zoo = Instance.new("Folder")
	zoo.Name = "MiniZoo"
	zoo.Parent = map
	Build.part(zoo, {
		size = Vector3.new(0.5, world.miniZooRadius * 2, world.miniZooRadius * 2),
		cframe = CFrame.new(center + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = PATH, shape = Enum.PartType.Cylinder, collide = true,
	})
	Build.part(zoo, {
		size = Vector3.new(1, 8, 8), cframe = CFrame.new(center + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = rgb(245, 200, 100), shape = Enum.PartType.Cylinder, collide = true,
	})
	Build.sign(zoo, {
		size = Vector3.new(24, 4, 0.6), cframe = CFrame.new(center + Vector3.new(0, 9, -10)), color = rgb(120, 90, 150),
	}, Enum.NormalId.Back, "Professor Pip's Practice Zoo", CREAM)
end

local function buildPlot(plot: number)
	local origin = PlotLayout.plotCFrame(plot)
	local folder = Instance.new("Folder")
	folder.Name = `Plot{plot}`
	local size = world.plotSize
	local primary: { BasePart } = {}
	local secondary: { BasePart } = {}

	local function piece(list: { BasePart }?, offset: CFrame, dimensions: Vector3, color: Color3, collide: boolean): Part
		local part = Build.part(folder, { size = dimensions, cframe = origin * offset, color = color, collide = collide })
		if list then
			table.insert(list, part)
		end
		return part
	end

	piece(nil, CFrame.new(0, 0.05, 0), Vector3.new(size, 0.3, size), rgb(176, 222, 146), true)
	piece(nil, CFrame.new(0, 0.12, 4), Vector3.new(9, 0.3, size - 8), PATH, true)
	piece(nil, CFrame.new(0, 0.12, -15), Vector3.new(size - 8, 0.3, 8), PATH, true)
	piece(nil, CFrame.new(0, 0.12, 18), Vector3.new(size - 8, 0.3, 14), PATH, true)

	local half = size / 2
	piece(nil, CFrame.new(-half, 1.5, 0), Vector3.new(1.6, 3, size), HEDGE, true)
	piece(nil, CFrame.new(half, 1.5, 0), Vector3.new(1.6, 3, size), HEDGE, true)
	piece(nil, CFrame.new(0, 1.5, -half), Vector3.new(size, 3, 1.6), HEDGE, true)
	for _, side in { -1, 1 } do
		piece(nil, CFrame.new(side * (half / 2 + 4), 1.5, half), Vector3.new(half - 8, 3, 1.6), HEDGE, true)
		piece(primary, CFrame.new(side * 8.5, 5.5, half), Vector3.new(2.4, 11, 2.4), CREAM, true)
		piece(secondary, CFrame.new(side * 8.5, 11.4, half), Vector3.new(3, 1, 3), CREAM, false)
	end

	local arch = CFrame.new(0, 13, half)
	piece(primary, arch, Vector3.new(24, 3.6, 1), CREAM, false)
	local title = Build.sign(folder, {
		size = Vector3.new(23, 3, 0.3), cframe = origin * arch * CFrame.new(0, 0, 0.6), color = CREAM, name = "GateSign",
	}, Enum.NormalId.Back, "Free plot", INK)

	local booth = CFrame.new(PlotLayout.Booth)
	piece(primary, booth * CFrame.new(0, 1.7, 0), Vector3.new(6, 3, 4), CREAM, true)
	piece(secondary, booth * CFrame.new(0, 3.4, 0), Vector3.new(6.8, 0.5, 4.8), CREAM, false)
	for _, side in { -1, 1 } do
		piece(secondary, booth * CFrame.new(side * 3, 5, 1.8), Vector3.new(0.5, 4, 0.5), CREAM, false)
	end
	piece(primary, booth * CFrame.new(0, 7.2, 0), Vector3.new(8, 0.7, 6), CREAM, false)

	local incubator = CFrame.new(PlotLayout.Incubator)
	piece(primary, incubator * CFrame.new(0, 1.2, 0), Vector3.new(9, 2, 4), CREAM, true)
	piece(secondary, incubator * CFrame.new(0, 2.4, 0), Vector3.new(9.6, 0.4, 4.6), CREAM, false)

	Build.part(folder, {
		size = Vector3.new(1, 7, 7),
		cframe = origin * CFrame.new(PlotLayout.Guest + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color = rgb(245, 200, 100), shape = Enum.PartType.Cylinder, collide = true,
	})

	local spawnPoint = Instance.new("SpawnLocation")
	spawnPoint.Name = "PlotSpawn"
	spawnPoint.Anchored = true
	spawnPoint.CanCollide = false
	spawnPoint.Transparency = 1
	spawnPoint.Neutral = true
	spawnPoint.Duration = 0
	spawnPoint.Size = Vector3.new(6, 0.4, 6)
	-- Characters face the enclosures when they arrive.
	spawnPoint.CFrame = origin * CFrame.new(PlotLayout.Spawn.X, 0.3, PlotLayout.Spawn.Z)
	spawnPoint.Parent = folder

	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = folder
	folder.Parent = map
	plots[plot] = { primary = primary, secondary = secondary, title = title, props = props, spawnPoint = spawnPoint }
end

function MapBuilder.spawnFor(plot: number): SpawnLocation
	return plots[plot].spawnPoint
end

local function paint(plot: number, styleId: string)
	local parts = plots[plot]
	local style = GameConfig.Cosmetics[styleId]
	for _, part in parts.primary do
		part.Color = style.primary
	end
	for _, part in parts.secondary do
		part.Color = style.secondary
	end
	parts.props:ClearAllChildren()
	if style.prop == "None" then
		return
	end
	local origin = PlotLayout.plotCFrame(plot)
	for _, side in { -1, 1 } do
		local top = origin * CFrame.new(side * 8.5, 13.5, world.plotSize / 2)
		if style.prop == "Banner" then
			Build.part(parts.props, { size = Vector3.new(2.2, 6, 0.2), cframe = top * CFrame.new(0, -6, 1.4), color = style.secondary, material = Enum.Material.Fabric })
		else
			Build.part(parts.props, { size = Vector3.new(1.6, 3.4, 1.6), cframe = top * CFrame.Angles(0.3, 0.6, 0.2), color = style.secondary, material = Enum.Material.Glass })
		end
	end
end

function MapBuilder.dressPlot(plot: number, title: string, level: number, styleId: string)
	local parts = plots[plot]
	parts.title.Text = `{title}  Lv {level}`
	if parts.props:GetAttribute("Style") ~= styleId then
		parts.props:SetAttribute("Style", styleId)
		paint(plot, styleId)
	end
end

function MapBuilder.clearPlot(plot: number)
	local style = GameConfig.DefaultCosmetics.architecture
	plots[plot].props:SetAttribute("Style", style)
	plots[plot].title.Text = "Free plot"
	paint(plot, style)
end

function MapBuilder.writeBoard(key: string, title: string, rows: { { name: string, value: number } })
	local board = boards[key]
	local lines = {}
	for rank, row in rows do
		table.insert(lines, `{rank}.  {row.name}   {row.value}`)
	end
	board.title.Text = title
	board.rows.Text = if #lines > 0 then table.concat(lines, "\n") else "Be the first on the board!"
end

function MapBuilder.start()
	buildGround()
	buildStage()
	buildBoard("WeeklyBoard", Vector3.new(-70, 8, 0), math.pi / 2, "This Week's Exhibitors")
	buildBoard("LifetimeBoard", Vector3.new(70, 8, 0), -math.pi / 2, "Busiest Zoos")
	for biome in GameConfig.Biomes do
		buildZone(biome)
	end
	buildMiniZoo()
	for plot = 1, PlotLayout.plotCount() do
		buildPlot(plot)
		MapBuilder.clearPlot(plot)
	end
	map.Parent = Workspace
end

return MapBuilder
