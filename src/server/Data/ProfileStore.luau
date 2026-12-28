--!strict
--[[
	Session-locked saves.

	Each record holds { data, lock = { id, at }, lastSession }. A server must hold
	the lock to write, so two servers can never overwrite each other. A lock that
	has not been refreshed for lockStaleSeconds belongs to a crashed server.
]]

local HttpService = game:GetService("HttpService")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local Logger = require(Shared.Util.Logger)
local Types = require(Shared.Types)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Storage = require(script.Parent.Storage)

export type Session = {
	key: string,
	id: string,
	data: Types.Profile,
	state: "active" | "released" | "lost",
	busy: boolean,
}

export type ProfileStore = {
	load: (key: string, stillWanted: () -> boolean) -> (Session?, string),
	save: (session: Session) -> boolean,
	release: (session: Session) -> boolean,
}

local ProfileStore = {}

local config = GameConfig.Data
local log = Logger.new("ProfileStore")

-- Retries a failing call with exponential backoff.
local function withRetries(label: string, call: () -> ()): boolean
	local delaySeconds = config.backoffSeconds
	for attempt = 1, config.requestAttempts do
		local ok, problem = pcall(call)
		if ok then
			return true
		end
		if attempt == config.requestAttempts then
			log.warn(`{label} failed after {attempt} attempts: {problem}`)
			return false
		end
		task.wait(delaySeconds)
		delaySeconds = math.min(delaySeconds * 2, config.backoffMax)
	end
	return false
end

function ProfileStore.new(store: Storage.Store): ProfileStore
	-- One attempt to take the lock. Returns a session, or why there is none.
	local function tryLoad(key: string): (Session?, string)
		local id = HttpService:GenerateGUID(false)
		local outcome = "error"
		local loaded: Types.Profile? = nil
		local reached = withRetries(`load {key}`, function()
			store.update(key, function(old: any): any?
				loaded = nil
				local record = if type(old) == "table" then old else {}
				local lock = record.lock
				if lock and lock.id ~= id and os.time() - lock.at < config.lockStaleSeconds then
					outcome = "locked"
					return nil
				end
				local ok, result = pcall(ProfileSchema.load, record.data)
				if not ok then
					outcome = "unreadable"
					log.warn(`{key} was not loaded and not changed: {result}`)
					return nil
				end
				loaded = result
				outcome = "loaded"
				return {
					data = ProfileSchema.clone(result),
					lock = { id = id, at = os.time() },
					lastSession = record.lastSession,
				}
			end)
		end)
		if reached and outcome == "loaded" and loaded then
			return { key = key, id = id, data = loaded, state = "active", busy = false }, "loaded"
		end
		return nil, if reached then outcome else "error"
	end

	local function write(session: Session, releasing: boolean): boolean
		-- Saves for one player run one at a time.
		while session.busy do
			task.wait(0.05)
		end
		if session.state ~= "active" then
			return session.state == "released"
		end
		session.busy = true
		session.data.lastSeen = os.time()
		local snapshot = ProfileSchema.clone(session.data)
		local lost = false
		local reached = withRetries(`save {session.key}`, function()
			store.update(session.key, function(old: any): any?
				lost = false
				local record = if type(old) == "table" then old else {}
				if not record.lock or record.lock.id ~= session.id then
					-- An earlier attempt may have landed even though it reported an error.
					lost = not (releasing and not record.lock and record.lastSession == session.id)
					return nil
				end
				return {
					data = snapshot,
					lock = if releasing then nil else { id = session.id, at = os.time() },
					lastSession = session.id,
				}
			end)
		end)
		session.busy = false
		if lost then
			session.state = "lost"
			log.warn(`{session.key} is now owned by another server; this copy was not saved`)
			return false
		end
		if reached and releasing then
			session.state = "released"
		end
		return reached
	end

	return {
		load = function(key: string, stillWanted: () -> boolean): (Session?, string)
			local reason = "error"
			for attempt = 1, config.loadAttempts do
				local session
				session, reason = tryLoad(key)
				if session or reason == "unreadable" then
					return session, reason
				end
				if attempt < config.loadAttempts then
					task.wait(config.loadRetrySeconds)
				end
				if not stillWanted() then
					return nil, "left"
				end
			end
			return nil, reason
		end,
		save = function(session: Session): boolean
			return write(session, false)
		end,
		release = function(session: Session): boolean
			return write(session, true)
		end,
	}
end

return ProfileStore
