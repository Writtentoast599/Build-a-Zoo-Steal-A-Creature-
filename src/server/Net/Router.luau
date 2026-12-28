--!strict
--[[
	The only door from clients into the server. Each request passes, in order:
	known action, rate limit, payload shape, loaded profile, movement check,
	plot distance. Only then does the handler run.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Actions = require(Shared.Net.Actions)
local GameConfig = require(Shared.GameConfig)
local Logger = require(Shared.Util.Logger)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)
local PlotLayout = require(Shared.Rules.PlotLayout)
local Characters = require(script.Parent.Parent.World.Characters)
local DataService = require(script.Parent.Parent.Data.DataService)
local MovementGuard = require(script.Parent.MovementGuard)
local RateLimiter = require(script.Parent.RateLimiter)

export type Handler = (player: Player, profile: Types.Profile, payload: any) -> (boolean, string, any?)
type Options = { atPlot: boolean?, physical: boolean? }

local Router = {}

-- Fires after every accepted request that succeeded.
Router.succeeded = Signal.new() :: Signal.Signal<Player, Types.Profile, string>

local log = Logger.new("Router")
local handlers: { [string]: { run: Handler, options: Options } } = {}

local function refuse(message: string): Types.Result
	return { ok = false, message = message }
end

-- atPlot: the player must stand in their own zoo. physical: the action depends on position.
function Router.on(action: string, options: Options, handler: Handler)
	assert(Actions[action], `unknown action {action}`)
	assert(not handlers[action], `duplicate handler for {action}`)
	handlers[action] = { run = handler, options = options }
end

local function isAtOwnPlot(player: Player): boolean
	local plot = player:GetAttribute("Plot")
	local position = Characters.position(player)
	if type(plot) ~= "number" or not position then
		return false
	end
	return (position - PlotLayout.plotCFrame(plot).Position).Magnitude <= GameConfig.Net.manageRange
end

local function handle(player: Player, action: any, payload: any): Types.Result
	if type(action) ~= "string" or not Actions[action] then
		return refuse("Unknown request.")
	end
	if not RateLimiter.allow(player, action) then
		return refuse("One moment, please.")
	end
	if not Actions[action](payload) then
		return refuse("That request was not valid.")
	end
	local profile = DataService.get(player)
	local entry = handlers[action]
	if not profile or not entry then
		return refuse("Your zoo is still loading.")
	end
	if (entry.options.atPlot or entry.options.physical) and MovementGuard.isPaused(player) then
		return refuse("Hold still for a second, then try again.")
	end
	if entry.options.atPlot and not isAtOwnPlot(player) then
		return refuse("Go back to your zoo to do that.")
	end
	local ran, ok, message, data = xpcall(entry.run, function(problem)
		log.warn(`{action} failed: {problem}\n{debug.traceback()}`)
		return problem
	end, player, profile, payload)
	if not ran then
		return refuse("Something went wrong. Nothing was spent.")
	end
	if ok then
		Router.succeeded.fire(player, profile, action)
	end
	return { ok = ok :: boolean, message = message, data = data }
end

function Router.start()
	for action in Actions do
		assert(handlers[action], `no handler for {action}`)
	end
	local request = Instance.new("RemoteFunction")
	request.Name = "Request"
	request.OnServerInvoke = handle
	request.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(RateLimiter.forget)
end

return Router
