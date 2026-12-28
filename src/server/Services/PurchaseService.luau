--!strict
--[[
	Robux purchases. Cosmetic only.
	A receipt is accepted only after its PurchaseId is saved with the reward, so a
	retry can never pay twice and a failed save can never lose a purchase.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local Logger = require(Shared.Util.Logger)
local Types = require(Shared.Types)
local DataService = require(script.Parent.Parent.Data.DataService)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local CosmeticService = require(script.Parent.CosmeticService)
local Telemetry = require(script.Parent.Telemetry)

local PurchaseService = {}

local log = Logger.new("Purchases")
local PASS_CHECKS = 4
local PASS_CHECK_SECONDS = 3

local function productById(id: number): (string?, { id: number, name: string, cosmetic: string, parade: boolean }?)
	if id > 0 then
		for key, product in GameConfig.Products do
			if product.id == id then
				return key, product
			end
		end
	end
	return nil, nil
end

local function processReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local profile = player and DataService.get(player)
	local key, product = productById(receipt.ProductId)
	if not player or not profile or not key or not product then
		-- Roblox asks again when the player next joins.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not table.find(profile.receipts, receipt.PurchaseId) then
		if product.cosmetic ~= "" then
			CosmeticService.grant(player, profile, product.cosmetic)
		end
		if product.parade then
			CosmeticService.startParade(player)
		end
		table.insert(profile.receipts, receipt.PurchaseId)
		if #profile.receipts > GameConfig.Data.receiptHistory then
			table.remove(profile.receipts, 1)
		end
		StateSync.effect(player, "purchase", `Thank you! {product.name} is ready.`, "good")
		Telemetry.custom(player, `Purchase_{key}`, receipt.CurrencySpent)
	end
	if DataService.saveNow(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function grantPass(player: Player, profile: Types.Profile, passKey: string)
	for id, cosmetic in GameConfig.Cosmetics do
		if cosmetic.gamePass == passKey and not CosmeticService.owns(profile, id) then
			CosmeticService.grant(player, profile, id)
		end
	end
end

local function ownsPass(player: Player, passId: number): boolean
	local ok, owned = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
	end)
	return ok and owned
end

local function checkPasses(player: Player, profile: Types.Profile)
	for key, pass in GameConfig.GamePasses do
		if pass.id > 0 and ownsPass(player, pass.id) then
			grantPass(player, profile, key)
		end
	end
end

-- The finished event can be forged by a client, so ownership is always confirmed with Roblox.
local function onPassPrompt(player: Player, passId: number, purchased: boolean)
	if not purchased then
		return
	end
	for key, pass in GameConfig.GamePasses do
		if pass.id == passId and pass.id > 0 then
			for _ = 1, PASS_CHECKS do
				local profile = DataService.get(player)
				if not profile then
					return
				end
				if ownsPass(player, passId) then
					grantPass(player, profile, key)
					StateSync.effect(player, "purchase", `Thank you! {pass.name} is ready.`, "good")
					Telemetry.custom(player, `Purchase_{key}`)
					return
				end
				task.wait(PASS_CHECK_SECONDS)
			end
			log.info(`{player.Name}'s pass {passId} was not confirmed yet; it will be checked again on join.`)
		end
	end
end

function PurchaseService.start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPassPrompt)
	DataService.loaded.connect(checkPasses)
end

return PurchaseService
