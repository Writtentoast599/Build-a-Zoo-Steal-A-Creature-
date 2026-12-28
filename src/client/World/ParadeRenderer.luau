--!strict
-- Confetti over the plaza while a parade is running.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Confetti = require(script.Parent.Parent.Fx.Confetti)

local ParadeRenderer = {}

local BURST_SECONDS = 0.8
local random = Random.new()
local untilTime = 0
local wait = 0

function ParadeRenderer.isRunning(): boolean
	return Workspace:GetServerTimeNow() < untilTime
end

function ParadeRenderer.update(seconds: number)
	if untilTime == 0 then
		return
	end
	wait -= seconds
	if wait > 0 then
		return
	end
	wait = BURST_SECONDS
	if ParadeRenderer.isRunning() then
		Confetti.burst(Vector3.new(random:NextNumber(-45, 45), 14, random:NextNumber(-30, 30)), 8)
	else
		untilTime = 0
	end
end

function ParadeRenderer.start()
	local root = ReplicatedStorage:WaitForChild("ZooWorld")
	local function read()
		local value = root:GetAttribute("ParadeUntil")
		untilTime = if type(value) == "number" then value else 0
	end
	root:GetAttributeChangedSignal("ParadeUntil"):Connect(read)
	read()
end

return ParadeRenderer
