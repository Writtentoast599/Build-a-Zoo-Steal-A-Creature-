--!strict
-- Draws Warden Wobble and smooths the few positions per second the server sends.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PersonModel = require(script.Parent.PersonModel)
local Audio = require(script.Parent.Parent.Fx.Audio)
local View = require(script.Parent.View)

local WardenRenderer = {}

local GROUND = 0.35
local SMOOTHING = 9
local DRAW_DISTANCE = 220
local ALERT_DISTANCE = 70
local MOODS: { [string]: string } = { Patrol = "", Alert = "!?", Chase = "!!", Return = "..." }

local root: BasePart
local goal = Vector3.zero
local position = Vector3.zero
local facing = 0

function WardenRenderer.update(seconds: number, now: number)
	if not root or View.distance(goal) > DRAW_DISTANCE then
		return
	end
	local offset = goal - position
	if offset.Magnitude > 0.05 then
		facing = math.atan2(-offset.X, -offset.Z)
	end
	position += offset * (1 - math.exp(-SMOOTHING * seconds))
	local lift = GROUND + math.abs(math.sin(now * 6)) * math.min(0.25, offset.Magnitude)
	root.CFrame = CFrame.new(position + Vector3.new(0, lift, 0)) * CFrame.Angles(0, facing, 0)
end

function WardenRenderer.start()
	local folder = Instance.new("Folder")
	folder.Name = "Warden"
	folder.Parent = Workspace
	local person = PersonModel.new(folder, 1)
	PersonModel.dress(person, Color3.fromRGB(40, 80, 140), Color3.fromRGB(245, 200, 100))
	root = person.root

	local bubble = Instance.new("BillboardGui")
	bubble.Size = UDim2.fromOffset(120, 50)
	bubble.StudsOffset = Vector3.new(0, 6, 0)
	bubble.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 34
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Parent = bubble
	bubble.Parent = root

	local record = ReplicatedStorage:WaitForChild("ZooWorld"):WaitForChild("Warden")
	local function readPosition()
		local value = record:GetAttribute("Position")
		if typeof(value) == "Vector3" then
			goal = value
		end
	end
	local function readState()
		local state = (record:GetAttribute("State") :: string?) or "Patrol"
		label.Text = MOODS[state] or ""
		if state == "Alert" and View.distance(goal) < ALERT_DISTANCE then
			Audio.play("alert")
		end
	end
	record:GetAttributeChangedSignal("Position"):Connect(readPosition)
	record:GetAttributeChangedSignal("State"):Connect(readState)
	readPosition()
	readState()
	position = goal
end

return WardenRenderer
