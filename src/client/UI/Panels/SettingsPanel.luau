--!strict
-- Sound, comfort, graphics and codes. Buttons rather than sliders, so every input works.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Cleaner = require(Shared.Util.Cleaner)
local Format = require(Shared.Util.Format)
local Net = require(script.Parent.Parent.Parent.Core.Net)
local Store = require(script.Parent.Parent.Parent.Core.Store)
local UIKit = require(script.Parent.Parent.UIKit)
local Window = require(script.Parent.Parent.Window)

local NUMBERS = {
	{ key = "musicVolume", name = "🎵 Music", step = 0.1 },
	{ key = "sfxVolume", name = "🔔 Sounds", step = 0.1 },
	{ key = "sensitivity", name = "🖱 Mouse look speed", step = 0.2 },
	{ key = "textScale", name = "🔎 Text size", step = 0.1 },
}
local SAVE_DELAY = 0.6

local saving = false

-- Applies at once, then saves the final value after the last press.
local function change(key: string, value: any)
	local settings = table.clone(Store.get().settings) :: any
	settings[key] = value
	Store.apply({ settings = settings })
	if not saving then
		saving = true
		task.delay(SAVE_DELAY, function()
			saving = false
			Net.request("SaveSettings", Store.get().settings :: any)
		end)
	end
end

local function numberCard(parent: Instance, option: { key: string, name: string, step: number }, order: number): () -> ()
	local range = (GameConfig.Settings :: any)[option.key]
	local card = UIKit.card(parent, 0)
	card.frame.LayoutOrder = order
	card.detail.Visible = false
	local bar = UIKit.bar(card.body, UIKit.Colors.primary)
	local function nudge(direction: number): () -> ()
		return function()
			local value = (Store.get().settings :: any)[option.key] + direction * option.step
			-- Rounding keeps repeated steps from drifting.
			change(option.key, math.clamp(math.floor(value * 100 + 0.5) / 100, range.min, range.max))
		end
	end
	UIKit.button(card.actions, "−", "quiet", nudge(-1))
	UIKit.button(card.actions, "+", "primary", nudge(1))
	return function()
		local value: number = (Store.get().settings :: any)[option.key]
		card.title.Text = `{option.name}  {Format.percent(value)}`
		bar.set((value - range.min) / (range.max - range.min))
	end
end

local function graphicsCard(parent: Instance, order: number): () -> ()
	local card = UIKit.card(parent, 0)
	card.frame.LayoutOrder = order
	card.title.Text = "🖼 Graphics"
	card.detail.Text = "Auto adjusts to keep things smooth."
	local buttons: { [string]: UIKit.Button } = {}
	for index, tier in GameConfig.Settings.graphics do
		buttons[tier] = UIKit.button(card.actions, tier, "primary", function()
			change("graphics", tier)
		end)
		buttons[tier].frame.LayoutOrder = index
	end
	return function()
		for tier, button in buttons do
			button.setText(if Store.get().settings.graphics == tier then `✔ {tier}` else tier)
		end
	end
end

local function motionCard(parent: Instance, order: number): () -> ()
	local card = UIKit.card(parent, 0)
	card.frame.LayoutOrder = order
	card.title.Text = "🍃 Reduce motion"
	card.detail.Text = "Turns off camera shake and zoom, and calms the confetti."
	local button = UIKit.button(card.actions, "", "primary", function()
		change("reduceMotion", not Store.get().settings.reduceMotion)
	end)
	return function()
		button.setText(if Store.get().settings.reduceMotion then "✔ On" else "Off")
	end
end

local function codeCard(parent: Instance, order: number)
	local card = UIKit.card(parent, 0)
	card.frame.LayoutOrder = order
	card.title.Text = "🎁 Codes"
	card.detail.Text = "Type a code from our page and press Redeem."
	local box = UIKit.make("TextBox", card.body, {
		BackgroundColor3 = UIKit.Colors.paper,
		ClearTextOnFocus = false,
		Font = Enum.Font.GothamMedium,
		PlaceholderText = "Code",
		Text = "",
		TextColor3 = UIKit.Colors.ink,
		TextSize = 18,
		Size = UDim2.new(1, 0, 0, 44),
	}) :: TextBox
	box:SetAttribute("BaseText", 18)
	UIKit.corner(box, 10)
	UIKit.stroke(box, UIKit.Colors.line, 2)
	UIKit.button(card.actions, "Redeem", "good", function()
		local code = string.sub(box.Text, 1, 24)
		if code ~= "" and Net.request("RedeemCode", { code = code }).ok then
			box.Text = ""
		end
	end)
end

return {
	name = "Settings",
	icon = "⚙",
	mount = function(parent: Frame, cleaner: Cleaner.Cleaner)
		local refreshers: { () -> () } = {}
		for order, option in NUMBERS do
			table.insert(refreshers, numberCard(parent, option, order))
		end
		table.insert(refreshers, graphicsCard(parent, #NUMBERS + 1))
		table.insert(refreshers, motionCard(parent, #NUMBERS + 2))
		codeCard(parent, #NUMBERS + 3)
		UIKit.text(parent, `Version {GameConfig.Version}`, 14, { LayoutOrder = #NUMBERS + 4 })
		local function render()
			for _, run in refreshers do
				run()
			end
		end
		cleaner.add(Store.watch({ "settings" }, render))
		render()
	end,
} :: Window.Panel
