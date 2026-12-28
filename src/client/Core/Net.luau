--!strict
-- Sends intent to the server and turns every answer into feedback.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)
local Store = require(script.Parent.Store)

local Net = {}

Net.effect = Signal.new() :: Signal.Signal<Types.Effect>
-- action, result
Net.answered = Signal.new() :: Signal.Signal<string, Types.Result>

local pending: { [string]: boolean } = {}
local requestRemote = ReplicatedStorage:WaitForChild("Request") :: RemoteFunction

-- Yields. A second press while the first is in flight is ignored.
function Net.request(action: string, payload: { [string]: any }?): Types.Result
	if pending[action] then
		return { ok = false, message = "" }
	end
	pending[action] = true
	local reached, result = pcall(function()
		return requestRemote:InvokeServer(action, payload or {})
	end)
	pending[action] = nil
	if not reached or type(result) ~= "table" then
		result = { ok = false, message = "The connection hiccuped. Please try again." }
	end
	Net.answered.fire(action, result)
	return result
end

function Net.start()
	local stateRemote = ReplicatedStorage:WaitForChild("State") :: RemoteEvent
	local effectRemote = ReplicatedStorage:WaitForChild("Effect") :: RemoteEvent
	stateRemote.OnClientEvent:Connect(Store.apply)
	effectRemote.OnClientEvent:Connect(Net.effect.fire)
	task.spawn(function()
		-- The profile may still be loading, so ask until the first state arrives.
		while Store.get().tutorialStep == 0 do
			Net.request("Ready")
			task.wait(0.5)
		end
	end)
end

return Net
