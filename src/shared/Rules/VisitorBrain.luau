--!strict
--[[
	The visitor state machine, free of any Roblox objects so it can be tested alone.
	Walk -> Look -> (Cheer) -> Walk ... -> Walk to the gate -> Gone
]]

local GameConfig = require(script.Parent.Parent.GameConfig)
local PlotLayout = require(script.Parent.PlotLayout)

export type StateName = "Walk" | "Look" | "Cheer" | "Gone"

export type Visitor = {
	state: StateName,
	position: Vector3, -- in plot space
	facing: Vector3,
	route: { Vector3 },
	routeIndex: number,
	stopsLeft: number,
	timer: number,
	slot: number,
}

local VisitorBrain = {}

local config = GameConfig.Visitors
local VIEW_DISTANCE = GameConfig.World.enclosureSize / 2 + 3.5
local ARRIVE_DISTANCE = 0.4
local SPREAD = 5 -- visitors stand side by side rather than inside each other

function VisitorBrain.new(random: Random): Visitor
	return {
		state = "Gone",
		position = PlotLayout.Gate,
		facing = Vector3.new(0, 0, -1),
		route = {},
		routeIndex = 1,
		stopsLeft = random:NextInteger(config.stopsPerVisit[1], config.stopsPerVisit[2]),
		timer = 0,
		slot = 0,
	}
end

-- Paths follow the central walkway, then turn along the row of the target.
local function routeTo(visitor: Visitor, goal: Vector3)
	table.clear(visitor.route)
	if math.abs(visitor.position.Z - goal.Z) > 1 then
		table.insert(visitor.route, Vector3.new(0, 0, visitor.position.Z))
		table.insert(visitor.route, Vector3.new(0, 0, goal.Z))
	end
	table.insert(visitor.route, goal)
	visitor.routeIndex = 1
	visitor.state = "Walk"
end

-- slots lists the enclosures that currently have residents.
function VisitorBrain.begin(visitor: Visitor, slots: { number }, random: Random)
	visitor.position = PlotLayout.Gate
	visitor.stopsLeft = random:NextInteger(config.stopsPerVisit[1], config.stopsPerVisit[2])
	VisitorBrain.chooseNext(visitor, slots, random)
end

function VisitorBrain.chooseNext(visitor: Visitor, slots: { number }, random: Random)
	if visitor.stopsLeft <= 0 or #slots == 0 then
		visitor.slot = 0
		routeTo(visitor, PlotLayout.Gate)
		return
	end
	visitor.stopsLeft -= 1
	visitor.slot = slots[random:NextInteger(1, #slots)]
	local view = PlotLayout.slotOffset(visitor.slot) + Vector3.new(random:NextNumber(-SPREAD, SPREAD), 0, VIEW_DISTANCE)
	routeTo(visitor, view)
end

local function walk(visitor: Visitor, seconds: number, random: Random)
	local goal = visitor.route[visitor.routeIndex]
	local offset = goal - visitor.position
	local distance = offset.Magnitude
	if distance > ARRIVE_DISTANCE then
		visitor.facing = offset.Unit
		visitor.position += visitor.facing * math.min(distance, config.walkSpeed * seconds)
		return
	end
	visitor.routeIndex += 1
	if visitor.routeIndex <= #visitor.route then
		return
	end
	if visitor.slot == 0 then
		visitor.state = "Gone"
	else
		visitor.state = "Look"
		visitor.facing = Vector3.new(0, 0, -1)
		visitor.timer = random:NextNumber(config.lookSeconds[1], config.lookSeconds[2])
	end
end

function VisitorBrain.update(visitor: Visitor, slots: { number }, seconds: number, random: Random)
	if visitor.state == "Walk" then
		walk(visitor, seconds, random)
	elseif visitor.state == "Look" then
		visitor.timer -= seconds
		if visitor.timer <= 0 then
			if random:NextNumber() < config.cheerChance then
				visitor.state = "Cheer"
				visitor.timer = config.cheerSeconds
			else
				VisitorBrain.chooseNext(visitor, slots, random)
			end
		end
	elseif visitor.state == "Cheer" then
		visitor.timer -= seconds
		if visitor.timer <= 0 then
			VisitorBrain.chooseNext(visitor, slots, random)
		end
	end
end

return VisitorBrain
