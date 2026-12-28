--!strict
-- Assembles every screen, binds the shortcuts and turns server messages into feedback.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Types = require(Shared.Types)
local Net = require(script.Parent.Parent.Core.Net)
local Store = require(script.Parent.Parent.Core.Store)
local Audio = require(script.Parent.Parent.Fx.Audio)
local CameraFx = require(script.Parent.Parent.Fx.CameraFx)
local Guide = require(script.Parent.Guide)
local Hud = require(script.Parent.Hud)
local Reveal = require(script.Parent.Reveal)
local Toasts = require(script.Parent.Toasts)
local UIKit = require(script.Parent.UIKit)
local Window = require(script.Parent.Window)
local ZooPanel = require(script.Parent.Panels.ZooPanel)

local Interface = {}

local BASE_HEIGHT = 800 -- the screen height at which interface scale is 1
local MIN_SCALE, MAX_SCALE = 0.8, 1.7
local NARROW_BELOW = 700
local PRIORITY = 3000

-- Routine answers that the screen already shows, so they need no message.
local QUIET: { [string]: boolean } = { Ready = true, SetDial = true, Hatch = true, SaveSettings = true, GoHome = true }

local scale: UIScale

local function fitScreen()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local size = camera.ViewportSize
	local factor = math.clamp(size.Y / BASE_HEIGHT, MIN_SCALE, MAX_SCALE)
	-- Portrait phones are tall but narrow, so width limits the scale too.
	factor = math.min(factor, math.max(MIN_SCALE, size.X / 480))
	scale.Scale = factor
	local available = size / factor
	local narrow = available.X < NARROW_BELOW
	Window.resize(available - Vector2.new(0, 48))
	Hud.resize(narrow)
	Toasts.resize(available, narrow)
	Guide.resize(available)
end

local function watchCamera()
	local connection: RBXScriptConnection?
	local function attach()
		if connection then
			connection:Disconnect()
		end
		local camera = Workspace.CurrentCamera
		if camera then
			connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
		end
		fitScreen()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(attach)
	attach()
end

local function onMenu(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if Reveal.isOpen() then
		Reveal.close()
	else
		Window.toggle()
	end
	return Enum.ContextActionResult.Sink
end

local function onHome(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	-- With a menu open, the D-pad belongs to the menu.
	if state ~= Enum.UserInputState.Begin or Window.isOpen() or Reveal.isOpen() then
		return Enum.ContextActionResult.Pass
	end
	Hud.goHome()
	return Enum.ContextActionResult.Sink
end

local function onBack(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin or not (Window.isOpen() or Reveal.isOpen()) then
		return Enum.ContextActionResult.Pass
	end
	Reveal.close()
	Window.hide()
	return Enum.ContextActionResult.Sink
end

local function onEffect(effect: Types.Effect)
	local text = effect.text or ""
	if effect.kind == "levelUp" then
		Hud.celebrateLevel(effect.data.level)
		return
	elseif effect.kind == "exhibition" then
		Audio.play(if effect.data.rank == 1 then "level" else "good")
		Hud.banner(text, if effect.data.rank == 1 then "Best in show!" else "Lovely showing.")
		return
	elseif effect.kind == "borrowAlert" then
		Audio.play("alert")
	elseif effect.kind == "borrowFailed" then
		Audio.play("lose")
		CameraFx.shake(GameConfig.Feel.shakeCatch)
	elseif effect.kind == "borrowWon" or effect.kind == "grown" or effect.kind == "purchase" then
		Audio.play("good")
	end
	Toasts.show(text, effect.tone)
end

local function onAnswer(action: string, result: Types.Result)
	if not result.ok then
		if action ~= "Ready" and result.message ~= "" then
			Audio.play("deny")
			Toasts.show(result.message, "bad")
		end
	elseif not QUIET[action] then
		Toasts.show(result.message, "good")
	end
end

local function applySettings()
	local settings = Store.get().settings
	UIKit.setTextScale(settings.textScale)
	UserInputService.MouseDeltaSensitivity = settings.sensitivity
end

function Interface.openPanel(name: string)
	Reveal.close()
	Window.show(name)
end

function Interface.openSlot(slot: number)
	ZooPanel.select(slot)
	-- Reopen, so the panel shows the new enclosure even if it was already up.
	Window.hide()
	Interface.openPanel("Zoo")
end

function Interface.start()
	local gui = UIKit.make("ScreenGui", nil, {
		Name = "ZooInterface",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: ScreenGui
	scale = UIKit.make("UIScale", gui, {})
	-- UIScale on the ScreenGui scales every child, so one number fits all devices.
	Hud.start(gui, Window.toggle)
	Guide.start(gui)
	Window.start(gui, {
		require(script.Parent.Panels.EggsPanel),
		ZooPanel.panel,
		require(script.Parent.Panels.CreaturesPanel),
		require(script.Parent.Panels.UpgradesPanel),
		require(script.Parent.Panels.BreedPanel),
		require(script.Parent.Panels.CompetePanel),
		require(script.Parent.Panels.BookPanel),
		require(script.Parent.Panels.ShopPanel),
		require(script.Parent.Panels.SettingsPanel),
	})
	Reveal.start(gui)
	Toasts.start(gui)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	watchCamera()

	ContextActionService:BindActionAtPriority("ZooMenu", onMenu, false, PRIORITY, Enum.KeyCode.M, Enum.KeyCode.ButtonY)
	ContextActionService:BindActionAtPriority("ZooHome", onHome, false, PRIORITY, Enum.KeyCode.H, Enum.KeyCode.DPadDown)
	ContextActionService:BindActionAtPriority("ZooBack", onBack, false, PRIORITY, Enum.KeyCode.ButtonB)
	Net.effect.connect(onEffect)
	Net.answered.connect(onAnswer)
	Store.watch({ "settings" }, applySettings)
	applySettings()
end

return Interface
