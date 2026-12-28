--!strict
--[[
	Warden Wobble guards Professor Pip's practice zoo.
	States: Patrol -> Alert -> Chase -> Return -> Patrol.
	Only the position is simulated here; clients draw and smooth the character.
]]

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local Characters = require(script.Parent.Parent.World.Characters)
local ZooWorld = require(script.Parent.Parent.World.ZooWorld)
local BorrowService = require(script.Parent.BorrowService)

type StateName = "Patrol" | "Alert" | "Chase" | "Return"

local WardenService = {}

local config = GameConfig.Warden
local HOME = GameConfig.World.miniZooCenter
local PATROL_POINTS = 6
local ARRIVE_DISTANCE = 1.5

local state: StateName = "Patrol"
local position = HOME + Vector3.new(GameConfig.World.miniZooRadius, 0, 0)
local waypoint = 1
local alertLeft = 0
local target: Player? = nil

local function setState(nextState: StateName)
	state = nextState
	ZooWorld.Warden:SetAttribute("State", nextState)
end

local function patrolPoint(index: number): Vector3
	local angle = index / PATROL_POINTS * math.pi * 2
	local radius = GameConfig.World.miniZooRadius
	return HOME + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
end

-- Moves along the ground and reports whether the goal was reached.
local function moveTo(goal: Vector3, speed: number, seconds: number): boolean
	local offset = Vector3.new(goal.X - position.X, 0, goal.Z - position.Z)
	local distance = offset.Magnitude
	if distance > 0 then
		position += offset.Unit * math.min(distance, speed * seconds)
	end
	return distance <= ARRIVE_DISTANCE
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function findTarget(): Player?
	local best: Player? = nil
	local bestDistance = config.sightRange
	for _, player in BorrowService.practiceCarriers() do
		local point = Characters.position(player)
		if point then
			local distance = flatDistance(point, position)
			if distance < bestDistance then
				best, bestDistance = player, distance
			end
		end
	end
	return best
end

local function isCarrying(player: Player): boolean
	return player:GetAttribute("CarryPractice") == true
end

local STATES: { [StateName]: (seconds: number) -> () } = {
	Patrol = function(seconds)
		target = findTarget()
		if target then
			alertLeft = config.alertSeconds
			setState("Alert")
		elseif moveTo(patrolPoint(waypoint), config.patrolSpeed, seconds) then
			waypoint = waypoint % PATROL_POINTS + 1
		end
	end,
	Alert = function(seconds)
		alertLeft -= seconds
		if alertLeft <= 0 then
			setState("Chase")
		end
	end,
	Chase = function(seconds)
		local point = target and Characters.position(target)
		if not target or not point or not isCarrying(target) or flatDistance(position, HOME) > config.leashRange then
			target = nil
			setState("Return")
			return
		end
		moveTo(point, config.chaseSpeed, seconds)
		if flatDistance(position, point) <= config.catchRange then
			BorrowService.fail(target, "Warden Wobble caught you. So close!")
			target = nil
			setState("Return")
		end
	end,
	Return = function(seconds)
		if moveTo(patrolPoint(waypoint), config.patrolSpeed, seconds) then
			setState("Patrol")
		end
	end,
}

function WardenService.start()
	setState("Patrol")
	ZooWorld.Warden:SetAttribute("Species", BorrowService.practiceSpecies())
	task.spawn(function()
		while true do
			local seconds = task.wait(config.thinkSeconds)
			STATES[state](seconds)
			ZooWorld.Warden:SetAttribute("Position", position)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(60)
			ZooWorld.Warden:SetAttribute("Species", BorrowService.practiceSpecies())
		end
	end)
end

return WardenService
