--!strict
-- Cosmetics only. Everything permanent can be earned with ribbons.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Net = require(script.Parent.Parent.Parent.Core.Net)
local Store = require(script.Parent.Parent.Parent.Core.Store)
local Audio = require(script.Parent.Parent.Parent.Fx.Audio)
local UIKit = require(script.Parent.Parent.UIKit)
local Window = require(script.Parent.Parent.Window)

local KIND_NAMES: { [string]: string } = {
	architecture = "Building styles",
	decoration = "Enclosure decorations",
	outfit = "Visitor outfits",
	display = "Sign themes",
}

local function sortedOf(kind: string): { string }
	local ids = {}
	for id, cosmetic in GameConfig.Cosmetics do
		if cosmetic.kind == kind then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a: string, b: string)
		return GameConfig.Cosmetics[a].order < GameConfig.Cosmetics[b].order
	end)
	return ids
end

-- Shows a Robux button only for passes and products that exist in the dashboard.
local function addRobuxButton(parent: Instance, cosmetic: GameConfig.CosmeticDef): UIKit.Button?
	local pass = if cosmetic.gamePass then GameConfig.GamePasses[cosmetic.gamePass] else nil
	if pass and pass.id > 0 then
		return UIKit.button(parent, `Robux  {pass.name}`, "quiet", function()
			MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, pass.id)
		end)
	end
	local product = if cosmetic.product then GameConfig.Products[cosmetic.product] else nil
	if product and product.id > 0 then
		return UIKit.button(parent, `Robux  {product.name}`, "quiet", function()
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, product.id)
		end)
	end
	return nil
end

local function cosmeticCard(parent: Instance, id: string, order: number): () -> ()
	local cosmetic = GameConfig.Cosmetics[id]
	local card = UIKit.card(parent, 52)
	card.frame.LayoutOrder = order
	card.title.Text = cosmetic.name
	for index, color in { cosmetic.primary, cosmetic.secondary } do
		local swatch = UIKit.box(card.icon, {
			Position = UDim2.fromScale((index - 1) * 0.5, 0), Size = UDim2.fromScale(0.5, 1),
			BackgroundTransparency = 0, BackgroundColor3 = color,
		})
		UIKit.corner(swatch, 8)
	end
	local button = UIKit.button(card.actions, "", "good", function()
		local owned = cosmetic.ribbons == 0 or Store.get().owned[id]
		if Net.request(if owned then "EquipCosmetic" else "BuyCosmetic", { cosmetic = id }).ok then
			Audio.play("good")
		end
	end)
	local robux = addRobuxButton(card.actions, cosmetic)
	return function()
		local state = Store.get()
		local owned = cosmetic.ribbons == 0 or state.owned[id] == true
		local wearing = state.equipped[cosmetic.kind] == id
		card.detail.Text = if wearing then "✔ In use" elseif owned then "Yours" else `🎀 {cosmetic.ribbons} ribbons`
		button.setText(if wearing then "In use" elseif owned then "Use" else `Buy  🎀 {cosmetic.ribbons}`)
		button.setEnabled(not wearing and (owned or state.ribbons >= cosmetic.ribbons))
		if robux then
			robux.frame.Visible = not owned
		end
	end
end

local function paradeCard(parent: Instance, order: number): () -> ()
	local config = GameConfig.Parade
	local card = UIKit.card(parent, 52)
	card.frame.LayoutOrder = order
	UIKit.symbol(card.icon, "🎉", 38)
	card.title.Text = "Confetti parade"
	card.detail.Text = `{config.seconds} seconds of confetti over the plaza for everyone here.`
	local button = UIKit.button(card.actions, `Start  🎀 {config.ribbons}`, "good", function()
		Net.request("StartParade")
	end)
	local product = GameConfig.Products.ConfettiParade
	if product.id > 0 then
		UIKit.button(card.actions, `Robux  {product.name}`, "quiet", function()
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, product.id)
		end)
	end
	return function()
		button.setEnabled(Store.get().ribbons >= config.ribbons)
	end
end

return {
	name = "Shop",
	icon = "🎀",
	mount = function(parent, cleaner)
		UIKit.text(parent, "Everything here is for looks. Ribbons come from exhibitions, weekly goals and borrowing challenges.", 16, { LayoutOrder = 0 })
		local refreshers: { () -> () } = {}
		local order = 1
		for _, kind in GameConfig.CosmeticKinds do
			UIKit.section(parent, KIND_NAMES[kind], order)
			for _, id in sortedOf(kind) do
				order += 1
				table.insert(refreshers, cosmeticCard(parent, id, order))
			end
			order += 1
		end
		UIKit.section(parent, "Celebrate", order)
		table.insert(refreshers, paradeCard(parent, order + 1))
		local function render()
			for _, run in refreshers do
				run()
			end
		end
		cleaner.add(Store.watch({ "ribbons", "owned", "equipped" }, render))
		render()
	end,
} :: Window.Panel
