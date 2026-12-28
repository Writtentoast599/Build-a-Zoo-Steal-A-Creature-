--!strict
-- Weekly exhibition points and lifetime income, refreshed every couple of minutes.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local Calendar = require(Shared.Rules.Calendar)
local Logger = require(Shared.Util.Logger)
local Types = require(Shared.Types)
local DataService = require(script.Parent.Parent.Data.DataService)
local Storage = require(script.Parent.Parent.Data.Storage)
local MapBuilder = require(script.Parent.Parent.World.MapBuilder)
local ZooWorld = require(script.Parent.Parent.World.ZooWorld)

type Row = { name: string, value: number }

local LeaderboardService = {}

local config = GameConfig.Leaderboards
local log = Logger.new("Leaderboards")
local MAX_NAMES = 200
local names: { [string]: string } = {}
local nameCount = 0
local submitted: { [Player]: { weekly: number, lifetime: number } } = {}

local function nameFor(key: string): string
	local known = names[key]
	if known then
		return known
	end
	local userId = tonumber(key)
	local ok, name = pcall(function()
		local present = userId and Players:GetPlayerByUserId(userId)
		return if present then present.Name else Players:GetNameFromUserIdAsync(userId :: number)
	end)
	if not ok then
		return "Zookeeper"
	end
	if nameCount >= MAX_NAMES then
		table.clear(names)
		nameCount = 0
	end
	names[key] = name
	nameCount += 1
	return name
end

local function submit(player: Player, profile: Types.Profile, weekly: Storage.Board, lifetime: Storage.Board, week: number)
	local last = submitted[player]
	if not last then
		last = { weekly = 0, lifetime = 0 }
		submitted[player] = last
	end
	local key = tostring(player.UserId)
	if profile.weekly.week == week and profile.weekly.points ~= last.weekly then
		weekly.set(key, profile.weekly.points)
		last.weekly = profile.weekly.points
	end
	if profile.lifetimeCoins ~= last.lifetime then
		lifetime.set(key, profile.lifetimeCoins)
		last.lifetime = profile.lifetimeCoins
	end
end

local function publish(attribute: string, title: string, board: Storage.Board)
	local rows: { Row } = {}
	for _, entry in board.top(config.size) do
		table.insert(rows, { name = nameFor(entry.key), value = entry.value })
	end
	ZooWorld.Root:SetAttribute(attribute, HttpService:JSONEncode(rows))
	MapBuilder.writeBoard(attribute, title, rows)
end

function LeaderboardService.start()
	Players.PlayerRemoving:Connect(function(player)
		submitted[player] = nil
	end)
	task.spawn(function()
		local lifetime = Storage.board(config.lifetimeStore)
		local week = Calendar.week(os.time())
		local weekly = Storage.board(config.weeklyStore .. week)
		while true do
			if Calendar.week(os.time()) ~= week then
				week = Calendar.week(os.time())
				weekly = Storage.board(config.weeklyStore .. week)
				table.clear(submitted)
			end
			local ok, problem = pcall(function()
				for _, player in Players:GetPlayers() do
					local profile = DataService.get(player)
					if profile then
						submit(player, profile, weekly, lifetime, week)
					end
				end
				publish("WeeklyBoard", "This Week's Exhibitors", weekly)
				publish("LifetimeBoard", "Busiest Zoos", lifetime)
			end)
			if not ok then
				log.info(`Refresh skipped: {problem}`)
			end
			task.wait(config.refreshSeconds)
		end
	end)
end

return LeaderboardService
