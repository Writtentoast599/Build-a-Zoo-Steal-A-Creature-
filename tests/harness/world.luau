--!nocheck
--[[
	A pretend Roblox server with any number of clients, all running the real
	scripts from src. Network calls are delayed and copied like the real thing.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Instances = require("./instances")
local Scheduler = require("./scheduler")

local World = {}
World.__index = World

local EPOCH = 1798500000 -- a Monday, just after launch
local LATENCY = 0.04
local task = Scheduler.task

---------------------------------------------------------------------------
-- Shared helpers
---------------------------------------------------------------------------
-- Copies a value the way a remote or data store does, and rejects what they reject.
local function transmit(value)
	local kind = Instances.typeOf(value)
	assert(kind ~= "function" and kind ~= "thread", `cannot send a {kind}`)
	if type(value) ~= "table" or kind == "Instance" then
		return value
	end
	local copy = {}
	local numeric, named = 0, 0
	for key, item in value do
		if type(key) == "number" then
			numeric += 1
		else
			named += 1
		end
		copy[key] = transmit(item)
	end
	assert(numeric == 0 or named == 0, "cannot send a table with mixed keys")
	assert(numeric == #value, "cannot send a list with gaps")
	return copy
end
World.transmit = transmit

local function randomClass()
	return {
		new = function(seed)
			local state = math.floor(seed or math.random(1, 2 ^ 30))
			local function roll()
				state = (state * 1103515245 + 12345) % 2147483648
				return state / 2147483648
			end
			return {
				NextNumber = function(_, low, high)
					return if low then low + (high - low) * roll() else roll()
				end,
				NextInteger = function(_, low, high)
					assert(low <= high, "empty range")
					return low + math.floor(roll() * (high - low + 1))
				end,
				Shuffle = function(_, list)
					for index = #list, 2, -1 do
						local other = 1 + math.floor(roll() * index)
						list[index], list[other] = list[other], list[index]
					end
				end,
			}
		end,
	}
end

---------------------------------------------------------------------------
-- Data stores, shared between worlds so two servers can compete for a save
---------------------------------------------------------------------------
function World.backend()
	return { stores = {}, failures = 0, writes = 0 }
end

local function dataStore(backend, name)
	backend.stores[name] = backend.stores[name] or {}
	local values = backend.stores[name]
	local function call()
		task.wait(0.05)
		if backend.failures > 0 then
			backend.failures -= 1
			error("502: API Services rejected request", 0)
		end
	end
	return {
		GetAsync = function(_, key)
			call()
			return transmit(values[key])
		end,
		SetAsync = function(_, key, value)
			call()
			backend.writes += 1
			values[key] = transmit(value)
		end,
		UpdateAsync = function(_, key, transform)
			call()
			local result = transform(transmit(values[key]))
			if result == nil then
				return nil
			end
			-- Round-trip through JSON, exactly like a real save.
			serde.encode("json", result)
			backend.writes += 1
			values[key] = transmit(result)
			return transmit(result)
		end,
		GetSortedAsync = function(_, _, count)
			call()
			local rows = {}
			for key, value in values do
				table.insert(rows, { key = key, value = value })
			end
			table.sort(rows, function(a, b)
				return a.value > b.value
			end)
			return {
				GetCurrentPage = function()
					return table.move(rows, 1, math.min(#rows, count), 1, {})
				end,
			}
		end,
	}
end

---------------------------------------------------------------------------
-- Services
---------------------------------------------------------------------------
local function makeServices(world)
	local new = Instances.new
	local services = {
		ReplicatedStorage = new("ReplicatedStorage"),
		ServerScriptService = new("ServerScriptService"),
		Workspace = new("Workspace"),
		Players = new("Players"),
		Lighting = new("Lighting"),
		SoundService = new("SoundService"),
		StarterPlayer = new("StarterPlayer"),
	}
	services.DataStoreService = {
		GetDataStore = function(_, name)
			return dataStore(world.backend, name)
		end,
		GetOrderedDataStore = function(_, name)
			return dataStore(world.backend, name)
		end,
	}
	services.RunService = {
		IsStudio = function()
			return world.studio
		end,
	}
	services.HttpService = {
		GenerateGUID = function()
			world.guid += 1
			return `{world.name}-{world.guid}`
		end,
		JSONEncode = function(_, value)
			return serde.encode("json", value)
		end,
		JSONDecode = function(_, text)
			return serde.decode("json", text)
		end,
	}
	services.AnalyticsService = setmetatable({}, {
		__index = function(_, name)
			return function(_, _, first, second)
				table.insert(world.analytics, { name = name, first = first, second = second })
			end
		end,
	})
	services.MarketplaceService = {
		PromptGamePassPurchaseFinished = Instances.signal(),
		UserOwnsGamePassAsync = function(_, userId, passId)
			task.wait(0.05)
			return world.passes[`{userId}:{passId}`] == true
		end,
		PromptGamePassPurchase = function() end,
		PromptProductPurchase = function() end,
	}
	services.TweenService = {
		Create = function(_, item, info, goals)
			assert(info, "a tween needs info")
			return {
				Play = function()
					if not info.loops then
						for key, value in goals do
							item[key] = value
						end
					end
				end,
				Cancel = function() end,
			}
		end,
	}
	local shared = services.Workspace
	Instances.data(shared).props.GetServerTimeNow = function()
		return EPOCH + Scheduler.now()
	end
	local players = Instances.data(services.Players).props
	players.GetPlayers = function()
		local list = {}
		for _, child in services.Players:GetChildren() do
			table.insert(list, child)
		end
		return list
	end
	players.GetPlayerByUserId = function(_, id)
		for _, child in services.Players:GetChildren() do
			if child.UserId == id then
				return child
			end
		end
		return nil
	end
	players.GetNameFromUserIdAsync = function(_, id)
		return `User{id}`
	end
	return services
end

---------------------------------------------------------------------------
-- Scripts
---------------------------------------------------------------------------
local sources = {}
local compiled = {}

-- Lune reads files asynchronously, so everything is read before any script runs.
local function register(module, path)
	sources[module] = path
	compiled[path] = compiled[path] or luau.compile(fs.readFile(path), { optimizationLevel = 1, debugLevel = 1 })
end

local function mount(path, parent, name)
	local isFolder = fs.isDir(path)
	if not isFolder then
		local module = Instances.new("ModuleScript")
		module.Name = name
		register(module, path)
		module.Parent = parent
		return module
	end
	local folder
	for _, init in { "init.server.luau", "init.client.luau" } do
		if fs.isFile(`{path}/{init}`) then
			folder = Instances.new("ModuleScript")
			register(folder, `{path}/{init}`)
		end
	end
	folder = folder or Instances.new("Folder")
	folder.Name = name
	for _, item in fs.readDir(path) do
		if not string.find(item, "^init%.") then
			mount(`{path}/{item}`, folder, (string.gsub(item, "%.luau$", "")))
		end
	end
	folder.Parent = parent
	return folder
end

local function makeRequire(peer)
	local loaded = {}
	local function requireModule(module)
		local entry = loaded[module]
		if entry then
			assert(entry.done, `circular require of {module.Name}`)
			return entry.value
		end
		entry = { done = false }
		loaded[module] = entry
		local path = assert(sources[module], `{module} is not a module`)
		local env = setmetatable({ script = module, require = requireModule }, { __index = peer.env })
		entry.value = luau.load(compiled[path], { debugName = path, environment = env, injectGlobals = false })()
		entry.done = true
		return entry.value
	end
	peer.require = requireModule
	return requireModule
end

local function makePeer(world, player)
	local peer = { world = world, player = player, binds = {}, renderSteps = {} }
	local isClient = player ~= nil
	local overrides = {}
	peer.heartbeat, peer.renderStepped = Instances.signal(), Instances.signal()
	overrides.RunService = {
		IsStudio = world.services.RunService.IsStudio,
		Heartbeat = peer.heartbeat,
		RenderStepped = peer.renderStepped,
		BindToRenderStep = function(_, name, _, run)
			peer.renderSteps[name] = run
		end,
	}
	if isClient then
		peer.camera = Instances.new("Camera")
		peer.camera.ViewportSize = world.viewport
		peer.camera.CFrame = roblox.CFrame.new()
		-- Each client draws into its own workspace, as it does for real.
		overrides.Workspace = Instances.new("Workspace")
		overrides.Workspace.CurrentCamera = peer.camera
		Instances.data(overrides.Workspace).props.GetServerTimeNow = function()
			return EPOCH + Scheduler.now()
		end
		overrides.Players = setmetatable({}, {
			__index = function(_, key)
				if key == "LocalPlayer" then
					return player
				end
				local value = world.services.Players[key]
				if type(value) == "function" then
					return function(_, ...)
						return value(world.services.Players, ...)
					end
				end
				return value
			end,
		})
		overrides.SoundService = Instances.new("SoundService")
		overrides.GuiService = { ReducedMotionEnabled = false }
		overrides.UserInputService = { TouchEnabled = world.touch, GamepadEnabled = world.gamepad, MouseDeltaSensitivity = 1 }
		overrides.ContextActionService = {
			BindActionAtPriority = function(_, name, run)
				peer.binds[name] = run
			end,
		}
	end
	peer.services = overrides
	local game = {
		GetService = function(_, name)
			return assert(overrides[name] or world.services[name], `no service {name}`)
		end,
		BindToClose = function(_, run)
			table.insert(world.closers, function()
				Scheduler.runAs(peer, run)
			end)
		end,
	}
	peer.env = setmetatable({
		game = game,
		workspace = world.services.Workspace,
		task = task,
		typeof = Instances.typeOf,
		Instance = {
			new = function(className, parent)
				local item = Instances.new(className, parent)
				if item:IsA("BaseRemoteEvent") or className == "RemoteFunction" then
					World.wireRemote(world, item)
				end
				return item
			end,
		},
		Random = randomClass(),
		TweenInfo = {
			new = function(seconds, _, _, repeats)
				return { seconds = seconds, loops = repeats == -1 }
			end,
		},
		os = {
			clock = Scheduler.now,
			time = function()
				return math.floor(EPOCH + Scheduler.now())
			end,
		},
		print = function() end,
		warn = function(...)
			table.insert(world.warnings, table.concat({ ... }, " "))
		end,
	}, {
		__index = function(_, key)
			local value = roblox[key]
			if value ~= nil then
				return value
			end
			return getfenv(0)[key]
		end,
	})
	peer.env.shared = nil
	makeRequire(peer)
	return peer
end

---------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------
function World.wireRemote(world, remote)
	local props = Instances.data(remote).props
	if remote.ClassName == "RemoteFunction" then
		props.InvokeServer = function(_, ...)
			local peer = Scheduler.peer()
			local player = assert(peer and peer.player, "InvokeServer must come from a client")
			local args = table.pack(...)
			for index = 1, args.n do
				args[index] = transmit(args[index])
			end
			task.wait(LATENCY)
			world.requests += 1
			local thread = coroutine.running()
			local answer, finished
			Scheduler.runAs(world.server, function()
				answer = transmit(remote.OnServerInvoke(player, table.unpack(args, 1, args.n)))
				finished = true
				if coroutine.status(thread) == "suspended" then
					Scheduler.resume(thread)
				end
			end)
			if not finished then
				coroutine.yield()
			end
			task.wait(LATENCY)
			return answer
		end
	else
		local inbox = {}
		props.FireClient = function(_, player, ...)
			local peer = world.peers[player]
			if not peer then
				return
			end
			local args = table.pack(...)
			for index = 1, args.n do
				args[index] = transmit(args[index])
			end
			inbox[peer] = inbox[peer] or Instances.signal()
			task.delay(LATENCY, function()
				inbox[peer]:Fire(table.unpack(args, 1, args.n))
			end)
		end
		props.OnClientEvent = {
			Connect = function(_, run)
				local peer = Scheduler.peer()
				inbox[peer] = inbox[peer] or Instances.signal()
				return inbox[peer]:Connect(run)
			end,
		}
	end
end

---------------------------------------------------------------------------
-- The world itself
---------------------------------------------------------------------------
function World.new(options)
	options = options or {}
	local self = setmetatable({
		name = options.name or "server",
		backend = options.backend or World.backend(),
		studio = options.studio == true,
		viewport = options.viewport or roblox.Vector2.new(1280, 720),
		touch = options.touch == true,
		gamepad = options.gamepad == true,
		guid = 0,
		requests = 0,
		analytics = {},
		warnings = {},
		passes = {},
		closers = {},
		peers = {},
		goals = {}, -- where each bot is walking
	}, World)
	self.services = makeServices(self)
	mount("src/shared", self.services.ReplicatedStorage, "Shared")
	self.serverScript = mount("src/server", self.services.ServerScriptService, "Server")
	self.clientScript = mount("src/client", self.services.StarterPlayer, "Client")
	self.server = makePeer(self, nil)
	Scheduler.runAs(self.server, function()
		self.server.require(self.serverScript)
	end)
	return self
end

-- Requires a server module from the running server, for inspection.
function World:module(path)
	local at = self.serverScript
	for name in string.gmatch(path, "[^/]+") do
		at = at:FindFirstChild(name)
	end
	return self.server.require(at)
end

function World:shared(path)
	local at = self.services.ReplicatedStorage.Shared
	for name in string.gmatch(path, "[^/]+") do
		at = at:FindFirstChild(name)
	end
	return self.server.require(at)
end

function World:asServer(run)
	local result
	Scheduler.runAs(self.server, function()
		result = table.pack(run())
	end)
	return if result then table.unpack(result) else nil
end

local function makeCharacter(world, player)
	if player.Character then
		player.Character:Destroy()
	end
	local character = Instances.new("Model")
	character.Name = player.Name
	local start = if player.RespawnLocation then player.RespawnLocation.CFrame + roblox.Vector3.new(0, 3, 0) else roblox.CFrame.new(0, 3, 0)
	for _, name in { "HumanoidRootPart", "Head" } do
		local part = Instances.new("Part")
		part.Name = name
		part.CFrame = if name == "Head" then start + roblox.Vector3.new(0, 1.5, 0) else start
		part.Parent = character
	end
	character.PrimaryPart = character.HumanoidRootPart
	local humanoid = Instances.new("Humanoid")
	humanoid.Parent = character
	character.Parent = world.services.Workspace
	player.Character = character
	player.CharacterAdded:Fire(character)
end

function World:join(name, userId, options)
	options = options or {}
	local player = Instances.new("Player")
	player.Name = name
	local props = Instances.data(player).props
	props.UserId = userId
	props.DisplayName = name
	props.LoadCharacterAsync = function()
		task.wait(0.1)
		makeCharacter(self, player)
	end
	props.Kick = function(_, message)
		player:SetAttribute("Kicked", message)
		self:leave(player)
	end
	local gui = Instances.new("PlayerGui")
	gui.Parent = player
	local peer = makePeer(self, player)
	self.peers[player] = peer
	player.Parent = self.services.Players
	self.services.Players.PlayerAdded:Fire(player)
	if options.client ~= false then
		Scheduler.runAs(peer, function()
			peer.require(self.clientScript)
		end)
	end
	return player, peer
end

function World:leave(player)
	if player.Parent == nil then
		return
	end
	local character = player.Character
	-- PlayerRemoving fires while the player is still parented, then it is gone.
	self.services.Players.PlayerRemoving:Fire(player)
	Instances.data(player).props.Character = nil
	player.Parent = nil
	if character then
		character:Destroy()
	end
	self.peers[player] = nil
end

function World:close()
	for _, player in self.services.Players:GetPlayers() do
		self:leave(player)
	end
	for _, run in self.closers do
		run()
	end
end

-- Moves a bot toward its goal at the walk speed the server allows.
function World:walk(player, character, seconds)
	local goal = self.goals[player]
	if not goal then
		return
	end
	local root = character.HumanoidRootPart
	local offset = roblox.Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
	local distance = offset.Magnitude
	if distance < 0.5 then
		self.goals[player] = nil
		return
	end
	local move = offset * (math.min(distance, character.Humanoid.WalkSpeed * seconds) / distance)
	root.CFrame += move
	character.Head.CFrame += move
end

-- Advances every client frame by frame.
function World:run(seconds, frameSeconds)
	local frame = frameSeconds or 1 / 30
	local left = seconds
	while left > 0 do
		local step = math.min(frame, left)
		Scheduler.advance(step)
		for player, peer in self.peers do
			local character = player.Character
			if character then
				self:walk(player, character, step)
				peer.camera.CFrame = character.HumanoidRootPart.CFrame + roblox.Vector3.new(0, 8, 0)
			end
			peer.heartbeat:Fire(step)
			for _, run in peer.renderSteps do
				Scheduler.runAs(peer, run, step)
			end
			peer.renderStepped:Fire(step)
		end
		left -= step
	end
end

return World
