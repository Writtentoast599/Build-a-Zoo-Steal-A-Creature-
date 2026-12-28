--!strict
-- What is always on screen: money, level, the next show, and two buttons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Calendar = require(Shared.Rules.Calendar)
local LevelRules = require(Shared.Rules.LevelRules)
local Format = require(Shared.Util.Format)
local Net = require(script.Parent.Parent.Core.Net)
local Store = require(script.Parent.Parent.Core.Store)
local Audio = require(script.Parent.Parent.Fx.Audio)
local CameraFx = require(script.Parent.Parent.Fx.CameraFx)
local UIKit = require(script.Parent.UIKit)

local Hud = {}

local TICK_SECONDS = 0.25
local BANNER_SECONDS = 3
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local PULSE = TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

local root: Frame
local top: Frame
local coinLabel: TextLabel
local showLabel: TextLabel
local carryLabel: TextLabel
local shownCoins = 0
local menuPulse: Tween

local function pill(parent: Instance, color: Color3, order: number): TextLabel
	local frame = UIKit.box(parent, {
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = color,
		BackgroundTransparency = 0.08,
		LayoutOrder = order,
	})
	UIKit.corner(frame, 14)
	UIKit.pad(frame, 12, 6)
	return UIKit.title(frame, "", 20, {
		TextColor3 = UIKit.Colors.white,
		TextWrapped = false,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
	})
end

local function buildMoney()
	local column = UIKit.box(root, { Position = UDim2.fromOffset(12, 6), AutomaticSize = Enum.AutomaticSize.XY })
	UIKit.stack(column, false, 6)
	coinLabel = pill(column, UIKit.Colors.ink, 1)
	local ribbonLabel = pill(column, UIKit.Colors.ink, 2)
	local levelLabel = pill(column, UIKit.Colors.ink, 3)
	local holder = UIKit.box(column, { Size = UDim2.fromOffset(150, 12), LayoutOrder = 4 })
	local bar = UIKit.bar(holder, UIKit.Colors.gold)

	local function refresh()
		local state = Store.get()
		ribbonLabel.Text = `🎀 {Format.number(state.ribbons)}`
		levelLabel.Text = `⭐ Zoo level {LevelRules.levelFor(state.xp)}`
		bar.set(LevelRules.progress(state.xp))
	end
	Store.watch({ "ribbons", "xp" }, refresh)
	refresh()
end

local function writeCoins()
	coinLabel.Text = `🪙 {Format.number(shownCoins)}  +{Format.rate(Store.get().incomeRate)}`
end

-- Coins count up instead of jumping. Does nothing once the number is right.
local function countCoins(seconds: number)
	local goal = Store.get().coins
	if shownCoins == goal then
		return
	end
	local gap = goal - shownCoins
	shownCoins = if math.abs(gap) < 1 then goal else shownCoins + gap * math.min(1, seconds * 9)
	writeCoins()
end

local function buildButtons(onMenu: () -> ())
	local column = UIKit.box(root, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 6),
		AutomaticSize = Enum.AutomaticSize.XY,
	})
	UIKit.stack(column, false, 8).HorizontalAlignment = Enum.HorizontalAlignment.Right
	local menu = UIKit.button(column, "☰  Menu", "primary", onMenu)
	menu.frame.LayoutOrder = 1
	local glow = UIKit.make("UIStroke", menu.frame, {
		Color = UIKit.Colors.gold, Thickness = 4, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
	menuPulse = TweenService:Create(glow, PULSE, { Transparency = 0 })
	UIKit.button(column, "🏠  Home", "good", Hud.goHome).frame.LayoutOrder = 2
end

function Hud.goHome()
	Net.request("GoHome")
end

-- Draws a slow glow around the menu button while the guide needs it.
function Hud.setMenuHint(on: boolean)
	if on then
		menuPulse:Play()
	else
		menuPulse:Cancel()
	end
end

local function tickShow(record: Instance)
	local now = Workspace:GetServerTimeNow()
	local left = ((record:GetAttribute("EndsAt") :: number?) or now) - now
	local phase = record:GetAttribute("Phase")
	local _, _, event = Calendar.boosts(now)
	local line = if phase == "Open"
		then `🏆 {record:GetAttribute("Theme")}: next show in {Format.time(left)}`
		elseif phase == "Judging" then "🏆 The judges are looking..."
		else "🏆 Results are in!"
	showLabel.Text = if event ~= "" then `{line}\n🎉 {event}` else line
end

local function tickCarry()
	local endsAt = Players.LocalPlayer:GetAttribute("CarryEndsAt")
	local frame = carryLabel.Parent :: Frame
	frame.Visible = type(endsAt) == "number"
	if type(endsAt) == "number" then
		carryLabel.Text = `🐾 Carry it to your gate!  {Format.time(endsAt - Workspace:GetServerTimeNow())}`
	end
end

-- A large celebratory line in the middle of the screen.
function Hud.banner(title: string, detail: string)
	local box = UIKit.box(root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.35),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = UIKit.Colors.primary,
		BackgroundTransparency = 0.05,
		ZIndex = 40,
	})
	UIKit.corner(box, 20)
	UIKit.pad(box, 28, 16)
	UIKit.stack(box, false, 4).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local style = {
		TextColor3 = UIKit.Colors.white, TextWrapped = false,
		Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY,
	}
	UIKit.title(box, title, 34, style)
	if detail ~= "" then
		UIKit.text(box, detail, 18, style).LayoutOrder = 1
	end
	local scale = UIKit.make("UIScale", box, { Scale = 0.4 })
	TweenService:Create(scale, POP, { Scale = 1 }):Play()
	task.delay(BANNER_SECONDS, function()
		box:Destroy()
	end)
end

local function unlocksAt(level: number): string
	local news = {}
	if LevelRules.slotsAt(level) > LevelRules.slotsAt(level - 1) then
		table.insert(news, "a new enclosure space")
	end
	for biome, definition in GameConfig.Biomes do
		if definition.unlockLevel == level then
			table.insert(news, `the {biome}`)
		end
	end
	if level == GameConfig.Levels.breedingLevel then
		table.insert(news, "breeding")
	end
	if level == GameConfig.Levels.borrowLevel then
		table.insert(news, "borrowing challenges")
	end
	return if #news > 0 then `Unlocked {table.concat(news, ", ")}` else ""
end

function Hud.celebrateLevel(level: number)
	Audio.play("level")
	CameraFx.kick(GameConfig.Feel.fovKickLevel)
	Hud.banner(`Zoo level {level}!`, unlocksAt(level))
end

-- Narrow screens move the show timer below the corner displays.
function Hud.resize(narrow: boolean)
	top.Position = UDim2.new(0.5, 0, 0, if narrow then 160 else 6)
end

function Hud.start(parent: Instance, onMenu: () -> ())
	root = UIKit.box(parent, { Size = UDim2.fromScale(1, 1) })
	buildMoney()
	buildButtons(onMenu)

	top = UIKit.box(root, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		AutomaticSize = Enum.AutomaticSize.XY,
	})
	UIKit.stack(top, false, 6).HorizontalAlignment = Enum.HorizontalAlignment.Center
	showLabel = pill(top, UIKit.Colors.ink, 1)
	showLabel.TextXAlignment = Enum.TextXAlignment.Center
	showLabel:SetAttribute("BaseText", 15)
	showLabel.TextSize = 15
	carryLabel = pill(top, UIKit.Colors.danger, 2)

	local exhibition = ReplicatedStorage:WaitForChild("ZooWorld"):WaitForChild("Exhibition")
	Store.watch({ "incomeRate" }, writeCoins)
	RunService.Heartbeat:Connect(countCoins)
	task.spawn(function()
		while true do
			tickShow(exhibition)
			tickCarry()
			task.wait(TICK_SECONDS)
		end
	end)
end

return Hud
