--!strict
-- Prompts and live labels at the player's own booth and incubator.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local PlotLayout = require(Shared.Rules.PlotLayout)
local Format = require(Shared.Util.Format)
local Build = require(Shared.Visual.Build)
local Net = require(script.Parent.Parent.Core.Net)
local Store = require(script.Parent.Parent.Core.Store)
local Audio = require(script.Parent.Parent.Fx.Audio)
local Confetti = require(script.Parent.Parent.Fx.Confetti)
local Prompts = require(script.Parent.Prompts)

local PlotStations = {}

local STATION_RANGE = 12
local folder: Folder
local built = 0
local boothLabel: TextLabel
local incubatorLabel: TextLabel

local function station(offset: Vector3, height: number): (Part, TextLabel)
	local plot = Store.get().plot
	local part = Build.part(folder, {
		size = Vector3.one,
		cframe = CFrame.new(PlotLayout.point(plot, offset + Vector3.new(0, 3, 0))),
		color = Color3.new(1, 1, 1), transparency = 1,
	})
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 44)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = 70
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 22
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = part
	return part, label
end

local function collect()
	local plot = Store.get().plot
	local result = Net.request("Collect")
	if result.ok then
		Audio.play("coins")
		Confetti.burst(PlotLayout.point(plot, PlotLayout.Booth + Vector3.new(0, 5, 0)), 14)
	end
end

local function build(openPanel: (name: string) -> ())
	local plot = Store.get().plot
	if plot == built or plot == 0 then
		return
	end
	built = plot
	folder:ClearAllChildren()
	local booth, booths = station(PlotLayout.Booth, 7)
	boothLabel = booths
	Prompts.add(booth, { action = "Collect", object = "Ticket booth", range = STATION_RANGE, onTrigger = collect })
	local incubator, incubators = station(PlotLayout.Incubator, 4)
	incubatorLabel = incubators
	Prompts.add(incubator, {
		action = "Open", object = "Incubator", range = STATION_RANGE,
		onTrigger = function()
			openPanel("Eggs")
		end,
	})
end

-- Called about twice a second.
function PlotStations.tick()
	if built == 0 then
		return
	end
	local state = Store.get()
	boothLabel.Text = if state.tillCap > 0 and state.till >= state.tillCap
		then `🪙 {Format.number(state.till)} (full)`
		else `🪙 {Format.number(state.till)}`
	local now = Workspace:GetServerTimeNow()
	local ready, soonest = 0, math.huge
	for _, egg in state.incubator do
		if egg.readyAt <= now then
			ready += 1
		else
			soonest = math.min(soonest, egg.readyAt - now)
		end
	end
	if ready > 0 then
		incubatorLabel.Text = `🥚 {ready} ready to hatch!`
	elseif soonest < math.huge then
		incubatorLabel.Text = `🥚 {Format.time(soonest)}`
	else
		incubatorLabel.Text = `🥚 {#state.incubator}/{GameConfig.Eggs.incubatorSlots}`
	end
end

function PlotStations.start(openPanel: (name: string) -> ())
	folder = Instance.new("Folder")
	folder.Name = "Stations"
	folder.Parent = Workspace
	Store.watch({ "plot" }, function()
		build(openPanel)
	end)
	build(openPanel)
end

return PlotStations
