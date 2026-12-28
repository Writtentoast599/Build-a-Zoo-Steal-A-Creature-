--!strict
-- The hatching moment: wobble, a beat of stillness, then the big hello.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Cleaner = require(Shared.Util.Cleaner)
local Audio = require(script.Parent.Parent.Fx.Audio)
local CameraFx = require(script.Parent.Parent.Fx.CameraFx)
local Thumbnail = require(script.Parent.Thumbnail)
local UIKit = require(script.Parent.UIKit)
local Words = require(script.Parent.Words)

local Reveal = {}

local feel = GameConfig.Feel
local WOBBLE_SECONDS = 0.9
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local layer: Frame
local cleaner: Cleaner.Cleaner? = nil

function Reveal.isOpen(): boolean
	return cleaner ~= nil
end

function Reveal.close()
	if cleaner then
		local current = cleaner
		cleaner = nil
		layer.Visible = false
		current.clean()
	end
end

local function wobble(egg: TextLabel, own: Cleaner.Cleaner)
	local started = os.clock()
	local connection = own.add(RunService.RenderStepped:Connect(function()
		local share = (os.clock() - started) / WOBBLE_SECONDS
		-- About two and a half swings a second, growing as it goes.
		egg.Rotation = math.sin(share * WOBBLE_SECONDS * 15) * 14 * share
	end))
	task.wait(WOBBLE_SECONDS)
	connection:Disconnect()
	-- Hit-stop: everything holds still for a blink before the pop.
	Audio.play("crack")
	task.wait(feel.hitStopSeconds)
end

local function greet(speciesId: string, isNew: boolean, own: Cleaner.Cleaner)
	local species = GameConfig.Species[speciesId]
	local rarity = GameConfig.Rarities[species.rarity]
	local card = own.add(UIKit.box(layer, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(360, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0,
		BackgroundColor3 = UIKit.Colors.paper,
	}))
	UIKit.corner(card, 22)
	UIKit.stroke(card, rarity.color, 5)
	UIKit.pad(card, 18, 14)
	UIKit.stack(card, false, 6).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local centered = { TextXAlignment = Enum.TextXAlignment.Center }
	UIKit.title(card, if isNew then "New discovery!" else "Hello again!", 22, centered).TextColor3 = UIKit.Colors.primary
	local stage = UIKit.box(card, { Size = UDim2.fromOffset(200, 170), LayoutOrder = 1 })
	local _, model = Thumbnail.new(stage, speciesId, { stage = "Adult" })
	UIKit.title(card, species.name, 30, centered).LayoutOrder = 2
	UIKit.text(card, `{Words.rarity(speciesId)}  ·  {species.biome}`, 18, centered).LayoutOrder = 3
	UIKit.text(card, species.fact, 16, centered).LayoutOrder = 4
	local button = UIKit.button(card, "Wonderful!", "good", Reveal.close)
	button.frame.LayoutOrder = 5

	local scale = UIKit.make("UIScale", card, { Scale = 0.3 })
	TweenService:Create(scale, POP, { Scale = 1 }):Play()
	own.add(RunService.RenderStepped:Connect(function()
		model:PivotTo(CFrame.Angles(0, math.sin(os.clock() * 1.2) * 0.7, 0))
	end))
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = button.frame
	end
end

function Reveal.play(speciesId: string, isNew: boolean)
	Reveal.close()
	local own = Cleaner.new()
	cleaner = own
	layer.Visible = true
	if not CameraFx.isCalm() then
		local egg = own.add(UIKit.symbol(layer, "🥚", 130)) :: TextLabel
		wobble(egg, own)
		egg.Visible = false
	end
	-- The player may have closed it, or hatched another egg, during the wobble.
	if cleaner ~= own then
		return
	end
	Audio.play(if isNew then "hatchNew" else "hatch")
	CameraFx.shake(feel.shakeHatch)
	CameraFx.kick(feel.fovKickHatch)
	greet(speciesId, isNew, own)
end

function Reveal.start(parent: Instance)
	layer = UIKit.box(parent, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.45,
		BackgroundColor3 = Color3.new(0, 0, 0),
		Visible = false,
		ZIndex = 60,
		Active = true,
	})
end

return Reveal
