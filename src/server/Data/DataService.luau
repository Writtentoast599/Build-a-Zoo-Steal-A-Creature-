--!strict
-- Owns every live profile: load on join, autosave, save on leave and on shutdown.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local Logger = require(Shared.Util.Logger)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)
local ProfileStore = require(script.Parent.ProfileStore)
local Storage = require(script.Parent.Storage)

local DataService = {}

DataService.loaded = Signal.new() :: Signal.Signal<Player, Types.Profile>
-- Fires before the final save, so systems can settle their business.
DataService.leaving = Signal.new() :: Signal.Signal<Player, Types.Profile>

local log = Logger.new("Data")
local config = GameConfig.Data
local sessions: { [Player]: ProfileStore.Session } = {}
local releasing: { [ProfileStore.Session]: boolean } = {}
local closing = false
local loading = 0
local profiles: ProfileStore.ProfileStore

local KICK_MESSAGES = {
	locked = "Your zoo is still being saved by another server. Please rejoin in a few minutes. Nothing is lost.",
	unreadable = "Your zoo was saved by a newer version of the game. Please rejoin to get an updated server. Nothing is lost.",
	error = "Roblox saving is having trouble right now, so we did not open your zoo. Please rejoin soon. Nothing is lost.",
	lost = "Your zoo was opened on another server, so this one stopped to keep your save safe.",
}

local function isPresent(player: Player): boolean
	return player.Parent == Players
end

local function openSession(player: Player)
	local session, reason = profiles.load(`Player_{player.UserId}`, function()
		return isPresent(player) and not closing
	end)
	if not session then
		if isPresent(player) then
			player:Kick((KICK_MESSAGES :: any)[reason] or KICK_MESSAGES.error)
		end
		return
	end
	if closing or not isPresent(player) then
		profiles.release(session)
		return
	end
	sessions[player] = session
	log.info(`Loaded {player.Name}`)
	DataService.loaded.fire(player, session.data)
end

local function addPlayer(player: Player)
	loading += 1
	openSession(player)
	loading -= 1
end

local function removePlayer(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	DataService.leaving.fire(player, session.data)
	sessions[player] = nil
	releasing[session] = true
	profiles.release(session)
	releasing[session] = nil
end

local function autosave()
	while not closing do
		task.wait(config.autosaveSeconds)
		for player, session in table.clone(sessions) do
			if sessions[player] == session and not closing then
				profiles.save(session)
				if session.state == "lost" and isPresent(player) then
					player:Kick(KICK_MESSAGES.lost)
				end
			end
		end
	end
end

local function shutdown()
	closing = true
	for player in table.clone(sessions) do
		task.spawn(removePlayer, player)
	end
	local deadline = os.clock() + config.shutdownSeconds
	while (next(sessions) or next(releasing) or loading > 0) and os.clock() < deadline do
		task.wait(0.1)
	end
end

function DataService.get(player: Player): Types.Profile?
	local session = sessions[player]
	return if session and session.state == "active" then session.data else nil
end

-- Saves immediately and reports whether the save is confirmed.
function DataService.saveNow(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and profiles.save(session)
end

function DataService.nextId(profile: Types.Profile, prefix: string): string
	local id = `{prefix}{profile.nextId}`
	profile.nextId += 1
	return id
end

function DataService.start()
	profiles = ProfileStore.new(Storage.store(config.storeName))
	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(addPlayer, player)
	end
	task.spawn(autosave)
	game:BindToClose(shutdown)
end

return DataService
