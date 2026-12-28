--!strict
-- Visitors strolling through nearby zoos. Decorative, pooled and capped per device.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local PlotLayout = require(Shared.Rules.PlotLayout)
local VisitorBrain = require(Shared.Rules.VisitorBrain)
local Quality = require(script.Parent.Parent.Core.Quality)
local Movers = require(script.Parent.Movers)
local PersonModel = require(script.Parent.PersonModel)
local View = require(script.Parent.View)

type Plot = { record: Instance, origin: CFrame, slots: { number }, count: number }
type Guest = { brain: VisitorBrain.Visitor, person: PersonModel.Person, plot: Plot?, phase: number }

local VisitorRenderer = {}

local config = GameConfig.Visitors
local HIDDEN = CFrame.new(0, -90, 0)
local GROUND = 0.3
local plots: { Plot } = {}
local guests: { Guest } = {}
local folder: Folder
local random = Random.new()

-- Which enclosures have someone to look at.
local function refreshSlots(plot: Plot)
	table.clear(plot.slots)
	for _, creature in (plot.record :: any).Creatures:GetChildren() do
		local slot = creature:GetAttribute("Slot")
		if slot and not table.find(plot.slots, slot) then
			table.insert(plot.slots, slot)
		end
	end
end

local function send(guest: Guest, plot: Plot)
	guest.plot = plot
	plot.count += 1
	local outfit = GameConfig.Cosmetics[plot.record:GetAttribute("Outfit") :: string] or GameConfig.Cosmetics.CasualOutfit
	PersonModel.dress(guest.person, outfit.primary, outfit.secondary)
	VisitorBrain.begin(guest.brain, plot.slots, random)
end

local function retire(guest: Guest)
	local plot = guest.plot
	if plot then
		plot.count -= 1
		guest.plot = nil
		guest.person.root.CFrame = HIDDEN
	end
end

local function idleGuest(limit: number): Guest?
	for _, guest in guests do
		if not guest.plot then
			return guest
		end
	end
	if #guests < limit then
		local guest: Guest = {
			brain = VisitorBrain.new(random),
			person = PersonModel.new(folder, #guests),
			phase = random:NextNumber(0, 6),
		}
		guest.person.root.CFrame = HIDDEN
		table.insert(guests, guest)
		return guest
	end
	return nil
end

local function busyCount(): number
	local count = 0
	for _, guest in guests do
		if guest.plot then
			count += 1
		end
	end
	return count
end

-- Sends at most one new visitor per zoo each call, so arrivals feel natural.
function VisitorRenderer.cull()
	local limit = config.maxDrawn[Quality.tier()]
	local busy = busyCount()
	for _, plot in plots do
		refreshSlots(plot)
		local near = View.distance(plot.origin.Position) <= config.drawDistance
		local wanted = if near then (plot.record:GetAttribute("Visitors") :: number?) or 0 else 0
		if plot.count < wanted and busy < limit and #plot.slots > 0 then
			local guest = idleGuest(limit)
			if guest then
				send(guest, plot)
				busy += 1
			end
		end
		if not near and plot.count > 0 then
			for _, guest in guests do
				if guest.plot == plot then
					retire(guest)
				end
			end
		end
	end
end

function VisitorRenderer.update(seconds: number, now: number)
	for _, guest in guests do
		local plot = guest.plot
		if plot then
			local brain = guest.brain
			VisitorBrain.update(brain, plot.slots, seconds, random)
			if brain.state == "Gone" then
				retire(guest)
			else
				local lift = 0
				if brain.state == "Walk" then
					lift = math.abs(math.sin(now * 8 + guest.phase)) * 0.18
				elseif brain.state == "Cheer" then
					lift = math.abs(math.sin(now * 7 + guest.phase)) * 0.9
				end
				Movers.move(
					guest.person.root,
					plot.origin
						* CFrame.new(brain.position.X, GROUND + lift, brain.position.Z)
						* CFrame.Angles(0, math.atan2(-brain.facing.X, -brain.facing.Z), 0)
				)
			end
		end
	end
end

function VisitorRenderer.start()
	folder = Instance.new("Folder")
	folder.Name = "Visitors"
	folder.Parent = Workspace
	for _, record in ReplicatedStorage:WaitForChild("ZooWorld"):WaitForChild("Plots"):GetChildren() do
		record:WaitForChild("Creatures")
		local plot: Plot = {
			record = record,
			origin = PlotLayout.plotCFrame(record:GetAttribute("Index") :: number),
			slots = {},
			count = 0,
		}
		table.insert(plots, plot)
	end
end

return VisitorRenderer
