--!strict
-- The one menu window. Tabs on the left, the chosen panel on the right.

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Cleaner = require(Shared.Util.Cleaner)
local Audio = require(script.Parent.Parent.Fx.Audio)
local UIKit = require(script.Parent.UIKit)

export type Panel = {
	name: string,
	icon: string,
	mount: (parent: Frame, cleaner: Cleaner.Cleaner) -> (),
}

local Window = {}

local MAX_SIZE = Vector2.new(880, 580)
local HEADER = 56
local WIDE_RAIL, SLIM_RAIL = 168, 60
local SLIM_BELOW = 700 -- logical width at which tabs show icons only
local OPEN = TweenInfo.new(GameConfig.Feel.panelSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local panels: { Panel } = {}
local tabs: { [string]: TextButton } = {}
local frame: Frame
local rail: ScrollingFrame
local content: ScrollingFrame
local title: TextLabel
local popScale: UIScale
local slim = false
local current: string? = nil
local cleaner = Cleaner.new()

Window.changed = nil :: ((open: boolean) -> ())?

function Window.isOpen(): boolean
	return frame.Visible
end

local function find(name: string): Panel
	for _, panel in panels do
		if panel.name == name then
			return panel
		end
	end
	return panels[1]
end

local function paintTabs()
	for _, panel in panels do
		local tab = tabs[panel.name]
		local chosen = panel.name == current
		tab.BackgroundColor3 = if chosen then UIKit.Colors.primary else UIKit.Colors.paper
		tab.TextColor3 = if chosen then UIKit.Colors.white else UIKit.Colors.ink
		tab.Text = if slim then panel.icon else `{panel.icon}  {panel.name}`
		tab.TextXAlignment = if slim then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	end
end

local function focusFirst()
	if UserInputService.GamepadEnabled and current then
		GuiService.SelectedObject = tabs[current]
	end
end

function Window.show(name: string)
	local wasOpen = frame.Visible
	if wasOpen and current == name then
		return
	end
	cleaner.clean()
	current = name
	local panel = find(name)
	title.Text = `{panel.icon}  {panel.name}`
	content.CanvasPosition = Vector2.zero
	local body = cleaner.add(UIKit.group(content, 1))
	panel.mount(body, cleaner)
	paintTabs()
	if not wasOpen then
		frame.Visible = true
		Audio.play("open")
		popScale.Scale = 0.85
		TweenService:Create(popScale, OPEN, { Scale = 1 }):Play()
		if Window.changed then
			Window.changed(true)
		end
	end
	focusFirst()
end

function Window.hide()
	if not frame.Visible then
		return
	end
	frame.Visible = false
	cleaner.clean()
	current = nil
	GuiService.SelectedObject = nil
	if Window.changed then
		Window.changed(false)
	end
end

function Window.toggle()
	if frame.Visible then
		Window.hide()
	else
		Window.show(panels[1].name)
	end
end

-- Fits the window to the screen. Sizes are in scaled pixels.
function Window.resize(available: Vector2)
	slim = available.X < SLIM_BELOW
	local width = math.min(MAX_SIZE.X, available.X - 20)
	local height = math.min(MAX_SIZE.Y, available.Y - 16)
	local railWidth = if slim then SLIM_RAIL else WIDE_RAIL
	frame.Size = UDim2.fromOffset(width, height)
	rail.Size = UDim2.new(0, railWidth, 1, -HEADER - 10)
	content.Position = UDim2.fromOffset(railWidth + 18, HEADER)
	content.Size = UDim2.new(1, -railWidth - 28, 1, -HEADER - 10)
	paintTabs()
end

local function scroller(position: UDim2): ScrollingFrame
	return UIKit.make("ScrollingFrame", frame, {
		BackgroundTransparency = 1,
		Position = position,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = UIKit.Colors.quiet,
	})
end

local function addTab(panel: Panel, order: number)
	local tab = UIKit.make("TextButton", rail, {
		BackgroundColor3 = UIKit.Colors.paper,
		Font = Enum.Font.FredokaOne,
		TextSize = 18,
		Size = UDim2.new(1, -8, 0, 44),
		LayoutOrder = order,
	})
	tab:SetAttribute("BaseText", 18)
	UIKit.corner(tab, 12)
	UIKit.pad(tab, 10, 0)
	tab.Activated:Connect(function()
		Audio.play("click")
		Window.show(panel.name)
	end)
	tabs[panel.name] = tab
end

function Window.start(parent: Instance, list: { Panel })
	panels = list
	frame = UIKit.box(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 0,
		BackgroundColor3 = UIKit.Colors.paper,
		Visible = false,
		Active = true,
		ZIndex = 20,
	})
	UIKit.corner(frame, 20)
	UIKit.stroke(frame, UIKit.Colors.primary, 4)
	popScale = UIKit.make("UIScale", frame, {})
	title = UIKit.title(frame, "", 28, { Position = UDim2.fromOffset(20, 12), Size = UDim2.new(1, -110, 0, 0) })
	local close = UIKit.button(frame, "✕", "danger", Window.hide)
	close.frame.AnchorPoint = Vector2.new(1, 0)
	close.frame.Position = UDim2.new(1, -10, 0, 8)

	rail = scroller(UDim2.fromOffset(10, HEADER))
	UIKit.stack(rail, false, 6)
	content = scroller(UDim2.fromOffset(0, HEADER))
	UIKit.stack(content, false, 8)
	UIKit.make("UIPadding", content, { PaddingRight = UDim.new(0, 12), PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 10) })
	for order, panel in panels do
		addTab(panel, order)
	end
end

return Window
