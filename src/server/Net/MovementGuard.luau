--!strict
--[[
	Characters are simulated by their own client, so position is a claim, not a fact.
	This samples every character and notices moves that walking cannot explain.
	It pauses interactions rather than punishing, because lag looks similar.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local Signal = require(Shared.Util.Signal)
local Characters = require(script.Parent.Parent.World.Characters)

type Track = {
	x: number,
	z: number,
	at: number,
	strikes: number,
	windowStart: number,
	pausedUntil: number,
}

local MovementGuard = {}

MovementGuard.jumped = Signal.new() :: Signal.Signal<Player>

local config = GameConfig.Movement
local tracks: { [Player]: Track } = {}

-- Call after the server moves a character, so the move is not counted.
function MovementGuard.forgive(player: Player)
	local track = tracks[player]
	if track then
		track.at = 0
	end
end

function MovementGuard.isPaused(player: Player): boolean
	local track = tracks[player]
	return track ~= nil and os.clock() < track.pausedUntil
end

local function strike(player: Player, track: Track, now: number)
	if now - track.windowStart > config.strikeWindow then
		track.windowStart = now
		track.strikes = 0
	end
	track.strikes += 1
	local pause = if track.strikes >= config.strikes then config.penaltySeconds else config.strikePause
	track.pausedUntil = now + pause
	MovementGuard.jumped.fire(player)
end

local function sample(player: Player, now: number)
	local position = Characters.position(player)
	local track = tracks[player]
	if not position then
		if track then
			track.at = 0
		end
		return
	end
	if not track then
		tracks[player] = { x = position.X, z = position.Z, at = now, strikes = 0, windowStart = now, pausedUntil = 0 }
		return
	end
	if track.at > 0 then
		local dx, dz = position.X - track.x, position.Z - track.z
		local allowed = Characters.walkSpeed(player) * config.tolerance * (now - track.at) + config.slack
		if dx * dx + dz * dz > allowed * allowed then
			strike(player, track, now)
		end
	end
	track.x, track.z, track.at = position.X, position.Z, now
end

function MovementGuard.start()
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(config.sampleSeconds)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				sample(player, now)
			end
		end
	end)
end

return MovementGuard
