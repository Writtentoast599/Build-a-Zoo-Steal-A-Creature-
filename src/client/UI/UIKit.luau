--!strict
--[[
	The building blocks of every screen: colours, text, buttons, cards and lists.
	Colours are Okabe-Ito based and always paired with words or symbols.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Cleaner = require(Shared.Util.Cleaner)
local Audio = require(script.Parent.Parent.Fx.Audio)

export type Button = {
	frame: TextButton,
	setText: (text: string) -> (),
	setEnabled: (enabled: boolean) -> (),
}
export type Card = { frame: Frame, icon: Frame, title: TextLabel, detail: TextLabel, body: Frame, actions: Frame }
export type Row = { frame: GuiObject, update: (item: any) -> () }
export type Tone = "primary" | "good" | "quiet" | "danger"
export type Bar = { frame: Frame, set: (share: number) -> () }

local UIKit = {}

local rgb = Color3.fromRGB
UIKit.Colors = {
	paper = rgb(255, 250, 240),
	card = rgb(255, 255, 255),
	line = rgb(222, 212, 196),
	ink = rgb(48, 42, 58),
	soft = rgb(98, 90, 110),
	primary = rgb(0, 100, 160),
	good = rgb(0, 120, 88),
	danger = rgb(176, 72, 0),
	quiet = rgb(92, 86, 104),
	gold = rgb(230, 159, 0),
	white = Color3.new(1, 1, 1),
}

local FONT = Enum.Font.GothamMedium
local TITLE_FONT = Enum.Font.FredokaOne
local BASE_TEXT = "BaseText"
local PRESS = TweenInfo.new(0.08, Enum.EasingStyle.Quad)
local BUTTON_HEIGHT = 44
local textScale = GameConfig.Settings.textScale.default

function UIKit.make(className: string, parent: Instance?, props: { [string]: any }?): any
	local item = Instance.new(className :: any) :: any
	if item:IsA("GuiObject") then
		item.BorderSizePixel = 0
	end
	if props then
		for key, value in props do
			item[key] = value
		end
	end
	item.Parent = parent
	return item
end

function UIKit.corner(parent: Instance, radius: number)
	UIKit.make("UICorner", parent, { CornerRadius = UDim.new(0, radius) })
end

function UIKit.stroke(parent: Instance, color: Color3, thickness: number)
	UIKit.make("UIStroke", parent, { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function UIKit.pad(parent: Instance, x: number, y: number)
	UIKit.make("UIPadding", parent, {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
	})
end

function UIKit.stack(parent: Instance, horizontal: boolean, gap: number): UIListLayout
	return UIKit.make("UIListLayout", parent, {
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = if horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
	})
end

function UIKit.box(parent: Instance?, props: { [string]: any }?): Frame
	local frame = UIKit.make("Frame", nil, { BackgroundTransparency = 1 })
	for key, value in props or {} do
		frame[key] = value
	end
	frame.Parent = parent
	return frame
end

-- A full-width row that wraps its content.
function UIKit.row(parent: Instance, gap: number, order: number?): Frame
	local frame = UIKit.box(parent, {
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order or 0,
	})
	UIKit.stack(frame, true, gap).Wraps = true
	return frame
end

function UIKit.text(parent: Instance, content: string, size: number, props: { [string]: any }?): TextLabel
	local label = UIKit.make("TextLabel", nil, {
		BackgroundTransparency = 1,
		Font = FONT,
		Text = content,
		TextColor3 = UIKit.Colors.ink,
		TextSize = size * textScale,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	label:SetAttribute(BASE_TEXT, size)
	for key, value in props or {} do
		label[key] = value
	end
	label.Parent = parent
	return label
end

function UIKit.title(parent: Instance, content: string, size: number, props: { [string]: any }?): TextLabel
	local label = UIKit.text(parent, content, size, props)
	label.Font = TITLE_FONT
	return label
end

-- Applies the text size setting to everything already on screen.
function UIKit.setTextScale(scale: number)
	if scale == textScale then
		return
	end
	textScale = scale
	for _, item in Players.LocalPlayer:WaitForChild("PlayerGui"):GetDescendants() do
		local base = item:GetAttribute(BASE_TEXT)
		if type(base) == "number" then
			(item :: any).TextSize = base * scale
		end
	end
end

function UIKit.button(parent: Instance, content: string, tone: Tone, onPress: () -> ()): Button
	local color = (UIKit.Colors :: any)[tone] :: Color3
	local enabled = true
	local button = UIKit.make("TextButton", nil, {
		AutoButtonColor = true,
		BackgroundColor3 = color,
		Font = TITLE_FONT,
		Text = content,
		TextColor3 = UIKit.Colors.white,
		TextSize = 18 * textScale,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, BUTTON_HEIGHT),
	}) :: TextButton
	button:SetAttribute(BASE_TEXT, 18)
	UIKit.corner(button, 12)
	UIKit.pad(button, 14, 6)
	local scale = UIKit.make("UIScale", button, {}) :: UIScale
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, PRESS, { Scale = 0.94 }):Play()
	end)
	local function lift()
		TweenService:Create(scale, PRESS, { Scale = 1 }):Play()
	end
	button.MouseButton1Up:Connect(lift)
	button.MouseLeave:Connect(lift)
	-- Activated covers mouse, touch and gamepad alike.
	button.Activated:Connect(function()
		if enabled then
			Audio.play("click")
			onPress()
		else
			Audio.play("deny")
		end
	end)
	button.Parent = parent
	return {
		frame = button,
		setText = function(text: string)
			if button.Text ~= text then
				button.Text = text
			end
		end,
		setEnabled = function(value: boolean)
			enabled = value
			button.BackgroundColor3 = if value then color else UIKit.Colors.line
			button.TextColor3 = if value then UIKit.Colors.white else UIKit.Colors.soft
		end,
	}
end

function UIKit.bar(parent: Instance, color: Color3): Bar
	local back = UIKit.box(parent, { Size = UDim2.new(1, 0, 0, 12), BackgroundTransparency = 0, BackgroundColor3 = UIKit.Colors.line })
	UIKit.corner(back, 6)
	local fill = UIKit.box(back, { Size = UDim2.fromScale(0, 1), BackgroundTransparency = 0, BackgroundColor3 = color })
	UIKit.corner(fill, 6)
	return {
		frame = back,
		set = function(share: number)
			fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
		end,
	}
end

-- Icon on the left, words in the middle, buttons underneath.
function UIKit.card(parent: Instance, iconSize: number): Card
	local frame = UIKit.box(parent, {
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0,
		BackgroundColor3 = UIKit.Colors.card,
	})
	UIKit.corner(frame, 14)
	UIKit.stroke(frame, UIKit.Colors.line, 1)
	UIKit.pad(frame, 12, 10)
	local icon = UIKit.box(frame, { Size = UDim2.fromOffset(iconSize, iconSize) })
	local inset = if iconSize > 0 then iconSize + 12 else 0
	local column = UIKit.box(frame, {
		Position = UDim2.fromOffset(inset, 0),
		Size = UDim2.new(1, -inset, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	UIKit.stack(column, false, 5)
	local title = UIKit.title(column, "", 20, { LayoutOrder = 1 })
	local detail = UIKit.text(column, "", 16, { LayoutOrder = 2, TextColor3 = UIKit.Colors.soft })
	local body = UIKit.box(column, { Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3 })
	UIKit.stack(body, false, 5)
	local actions = UIKit.row(column, 8, 4)
	return { frame = frame, icon = icon, title = title, detail = detail, body = body, actions = actions }
end

function UIKit.symbol(parent: Instance, content: string, size: number): TextLabel
	return UIKit.make("TextLabel", parent, {
		BackgroundTransparency = 1,
		Font = TITLE_FONT,
		Size = UDim2.fromScale(1, 1),
		Text = content,
		TextColor3 = UIKit.Colors.ink,
		TextSize = size,
	})
end

function UIKit.section(parent: Instance, content: string, order: number): TextLabel
	return UIKit.title(parent, content, 22, { LayoutOrder = order })
end

-- A vertical group that grows with its content.
function UIKit.group(parent: Instance, order: number): Frame
	local frame = UIKit.box(parent, { Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order })
	UIKit.stack(frame, false, 8)
	return frame
end

--[[
	Keeps one row per item: rows are created once, updated in place and removed
	when their item goes. Gamepad focus and scroll position survive every update.
]]
function UIKit.keyed(parent: Instance, create: (item: any) -> Row): (items: { any }, keyOf: (item: any) -> string) -> ()
	local rows: { [string]: Row } = {}
	return function(items: { any }, keyOf: (item: any) -> string)
		local seen: { [string]: boolean } = {}
		for index, item in items do
			local key = keyOf(item)
			seen[key] = true
			local row = rows[key]
			if not row then
				row = create(item)
				row.frame.Parent = parent
				rows[key] = row
			end
			row.frame.LayoutOrder = index
			row.update(item)
		end
		for key, row in rows do
			if not seen[key] then
				rows[key] = nil
				row.frame:Destroy()
			end
		end
	end
end

-- Runs now and then again on a timer until the cleaner is cleaned.
function UIKit.every(cleaner: Cleaner.Cleaner, seconds: number, run: () -> ())
	cleaner.add(task.spawn(function()
		while true do
			run()
			task.wait(seconds)
		end
	end))
end

return UIKit
