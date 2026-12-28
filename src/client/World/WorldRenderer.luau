--!strict
-- The single frame loop for everything drawn in the world.

local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Confetti = require(script.Parent.Parent.Fx.Confetti)
local CreatureRenderer = require(script.Parent.CreatureRenderer)
local EggRenderer = require(script.Parent.EggRenderer)
local EnclosureRenderer = require(script.Parent.EnclosureRenderer)
local Movers = require(script.Parent.Movers)
local ParadeRenderer = require(script.Parent.ParadeRenderer)
local PlotStations = require(script.Parent.PlotStations)
local ShowcaseRenderer = require(script.Parent.ShowcaseRenderer)
local View = require(script.Parent.View)
local VisitorRenderer = require(script.Parent.VisitorRenderer)
local WardenRenderer = require(script.Parent.WardenRenderer)

local WorldRenderer = {}

local MAX_STEP = 0.1 -- a long hitch must not fling anything across the map
local untilCull = 0

-- Slow work is spread over consecutive frames, so no single frame pays for all of it.
local CULLS: { () -> () } = {
	EnclosureRenderer.cull,
	CreatureRenderer.cull,
	EggRenderer.cull,
	VisitorRenderer.cull,
	PlotStations.tick,
}
local nextCull = #CULLS + 1

local function update(frameSeconds: number)
	local seconds = math.min(frameSeconds, MAX_STEP)
	local now = os.clock()
	View.refresh()
	CreatureRenderer.update(seconds, now)
	EggRenderer.update(now)
	VisitorRenderer.update(seconds, now)
	Movers.flush()
	ShowcaseRenderer.update(now)
	WardenRenderer.update(seconds, now)
	ParadeRenderer.update(seconds)
	Confetti.update(seconds)

	untilCull -= seconds
	if untilCull <= 0 then
		untilCull = GameConfig.Graphics.cullSeconds
		nextCull = 1
	end
	if nextCull <= #CULLS then
		CULLS[nextCull]()
		nextCull += 1
	end
end

function WorldRenderer.start(openPanel: (name: string) -> (), openSlot: (slot: number) -> ())
	Confetti.start()
	EnclosureRenderer.start(openSlot)
	CreatureRenderer.start()
	EggRenderer.start()
	VisitorRenderer.start()
	ShowcaseRenderer.start()
	WardenRenderer.start()
	ParadeRenderer.start()
	PlotStations.start(openPanel)
	RunService.RenderStepped:Connect(update)
end

return WorldRenderer
