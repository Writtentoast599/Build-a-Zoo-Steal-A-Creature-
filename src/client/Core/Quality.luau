--!strict
-- Chooses the graphics tier. Auto measures frame rate and steps up or down slowly.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Signal = require(Shared.Util.Signal)
local Store = require(script.Parent.Store)

export type Tier = "Low" | "Medium" | "High"

local Quality = {}

Quality.changed = Signal.new() :: Signal.Signal<Tier>

local config = GameConfig.Graphics
local ORDER: { Tier } = { "Low", "Medium", "High" }
local autoIndex = if UserInputService.TouchEnabled then 1 else 2
local tier: Tier = ORDER[autoIndex]
local frames, elapsed = 0, 0

function Quality.tier(): Tier
	return tier
end

local function refresh()
	local choice = Store.get().settings.graphics
	local nextTier: Tier = if choice == "Auto" then ORDER[autoIndex] else choice :: Tier
	Lighting.GlobalShadows = config.shadows[nextTier]
	if nextTier ~= tier then
		tier = nextTier
		Quality.changed.fire(tier)
	end
end

local function measure(seconds: number)
	frames += 1
	elapsed += seconds
	if elapsed < config.autoSampleSeconds then
		return
	end
	local fps = frames / elapsed
	frames, elapsed = 0, 0
	if fps < config.autoLowFps then
		autoIndex = math.max(1, autoIndex - 1)
	elseif fps > config.autoHighFps then
		autoIndex = math.min(#ORDER, autoIndex + 1)
	end
	refresh()
end

function Quality.start()
	refresh()
	Store.watch({ "settings" }, refresh)
	RunService.Heartbeat:Connect(measure)
end

return Quality
