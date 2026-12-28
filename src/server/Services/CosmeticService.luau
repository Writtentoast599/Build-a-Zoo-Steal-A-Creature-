--!strict
-- Owning and wearing cosmetics, bought with ribbons.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local Types = require(Shared.Types)
local Router = require(script.Parent.Parent.Net.Router)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local ZooWorld = require(script.Parent.Parent.World.ZooWorld)
local PlotService = require(script.Parent.PlotService)
local Wallet = require(script.Parent.Wallet)

local CosmeticService = {}

function CosmeticService.owns(profile: Types.Profile, id: string): boolean
	return GameConfig.Cosmetics[id].ribbons == 0 or profile.owned[id] == true
end

function CosmeticService.grant(player: Player, profile: Types.Profile, id: string)
	profile.owned[id] = true
	StateSync.mark(player, "owned")
end

function CosmeticService.startParade(player: Player)
	local now = Workspace:GetServerTimeNow()
	local current = ZooWorld.Root:GetAttribute("ParadeUntil")
	-- Parades queue up rather than replacing each other.
	local from = if type(current) == "number" then math.max(now, current) else now
	ZooWorld.Root:SetAttribute("ParadeHost", player.DisplayName)
	ZooWorld.Root:SetAttribute("ParadeUntil", from + GameConfig.Parade.seconds)
end

function CosmeticService.start()
	Router.on("BuyCosmetic", {}, function(player, profile, payload)
		local id: string = payload.cosmetic
		local cosmetic = GameConfig.Cosmetics[id]
		if CosmeticService.owns(profile, id) then
			return false, "You already own that."
		end
		if not Wallet.spendRibbons(player, profile, cosmetic.ribbons, id) then
			return false, "Not enough ribbons yet. Exhibitions pay the most."
		end
		CosmeticService.grant(player, profile, id)
		return true, `{cosmetic.name} is yours!`
	end)
	Router.on("EquipCosmetic", {}, function(player, profile, payload)
		local id: string = payload.cosmetic
		local cosmetic = GameConfig.Cosmetics[id]
		if not CosmeticService.owns(profile, id) then
			return false, "You do not own that yet."
		end
		profile.equipped[cosmetic.kind] = id
		StateSync.mark(player, "equipped")
		PlotService.publishHeader(player, profile)
		return true, `{cosmetic.name} looks great.`
	end)
	Router.on("StartParade", {}, function(player, profile)
		if not Wallet.spendRibbons(player, profile, GameConfig.Parade.ribbons, "Parade") then
			return false, "Not enough ribbons yet."
		end
		CosmeticService.startParade(player)
		return true, "Let the parade begin!"
	end)
end

return CosmeticService
