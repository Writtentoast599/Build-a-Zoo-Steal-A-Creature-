--!strict
-- Small per-player requests: first sync, settings and codes, plus session analytics.

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local Types = require(Shared.Types)
local DataService = require(script.Parent.Parent.Data.DataService)
local Router = require(script.Parent.Parent.Net.Router)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local PlotService = require(script.Parent.PlotService)
local Telemetry = require(script.Parent.Telemetry)
local Wallet = require(script.Parent.Wallet)

local PlayerService = {}

local function redeem(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	local name = string.upper((string.gsub(payload.code, "%s", "")))
	local code = GameConfig.Codes[name]
	if not code or (code.expires > 0 and os.time() >= code.expires) then
		return false, "That code is not active."
	end
	if profile.codes[name] then
		return false, "You already used that code."
	end
	profile.codes[name] = true
	Wallet.addCoins(player, profile, code.coins, "Code")
	Wallet.addRibbons(player, profile, code.ribbons, "Code")
	Telemetry.custom(player, `Code_{name}`)
	return true, "Code accepted. Enjoy!"
end

local function saveSettings(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	-- The router has already checked every field and its range.
	profile.settings = table.clone(payload)
	StateSync.mark(player, "settings")
	return true, "Settings saved."
end

function PlayerService.start()
	Router.on("Ready", {}, function(player)
		StateSync.markAll(player)
		return true, "Welcome!"
	end)
	Router.on("SaveSettings", {}, saveSettings)
	Router.on("RedeemCode", {}, redeem)
	DataService.loaded.connect(function(player, profile)
		Telemetry.custom(player, if profile.lastSeen == 0 then "FirstSession" else "SessionStart")
	end)
	Wallet.levelUp.connect(function(player, profile, level)
		Telemetry.level(player, level)
		PlotService.publishHeader(player, profile)
	end)
end

return PlayerService
