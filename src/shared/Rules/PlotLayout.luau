--!strict
-- Where everything stands. The server validates against it and the client draws from it.
-- In plot space, +Z points at the gate and the plaza.

local GameConfig = require(script.Parent.Parent.GameConfig)

local PlotLayout = {}

local world = GameConfig.World
local PER_ROW = 3

-- Slot order puts the two starting slots beside the gate path.
local SLOTS: { Vector3 } = {
	Vector3.new(-14, 0, -2),
	Vector3.new(14, 0, -2),
	Vector3.new(-32, 0, -2),
	Vector3.new(32, 0, -2),
	Vector3.new(-14, 0, -28),
	Vector3.new(14, 0, -28),
	Vector3.new(-32, 0, -28),
	Vector3.new(32, 0, -28),
}

PlotLayout.Gate = Vector3.new(0, 0, 41)
PlotLayout.Spawn = Vector3.new(0, 4, 30)
PlotLayout.Booth = Vector3.new(13, 0, 26)
PlotLayout.Incubator = Vector3.new(-13, 0, 26)
PlotLayout.Guest = Vector3.new(30, 0, 26)
PlotLayout.StarterEgg = Vector3.new(-5, 0, 20)

function PlotLayout.plotCount(): number
	return world.maxPlayers
end

function PlotLayout.plotCFrame(plot: number): CFrame
	local column = (plot - 1) % PER_ROW - 1
	local southRow = plot > PER_ROW
	local z = if southRow then world.plotRowOffset else -world.plotRowOffset
	local position = Vector3.new(column * world.plotSpacing, 0, z)
	-- The south row turns around so every gate faces the plaza.
	return CFrame.new(position) * CFrame.Angles(0, if southRow then math.pi else 0, 0)
end

function PlotLayout.point(plot: number, offset: Vector3): Vector3
	return (PlotLayout.plotCFrame(plot) * CFrame.new(offset)).Position
end

function PlotLayout.slotOffset(slot: number): Vector3
	return SLOTS[slot]
end

function PlotLayout.slotCFrame(plot: number, slot: number): CFrame
	return PlotLayout.plotCFrame(plot) * CFrame.new(SLOTS[slot])
end

-- The sign and prompt stand on the path side of the enclosure.
function PlotLayout.signCFrame(plot: number, slot: number): CFrame
	return PlotLayout.slotCFrame(plot, slot) * CFrame.new(0, 0, world.enclosureSize / 2 + 1.2)
end

return PlotLayout
