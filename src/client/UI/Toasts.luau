--!strict
-- Short messages at the top of the screen. The newest is lowest; old ones fade away.

local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local UIKit = require(script.Parent.UIKit)

local Toasts = {}

local feel = GameConfig.Feel
local SLIDE = TweenInfo.new(feel.panelSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local ICONS: { [string]: string } = { good = "✔", bad = "✖", info = "ℹ" }
local TONES: { [string]: Color3 } = {
	good = UIKit.Colors.good,
	bad = UIKit.Colors.danger,
	info = UIKit.Colors.primary,
}

local holder: Frame
local active: { Frame } = {}
local order = 0

local function remove(toast: Frame)
	local index = table.find(active, toast)
	if index then
		table.remove(active, index)
		toast:Destroy()
	end
end

function Toasts.show(message: string, tone: string?)
	if message == "" then
		return
	end
	local kind = if tone and TONES[tone] then tone else "info"
	order += 1
	local toast = UIKit.box(nil, {
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = TONES[kind],
		BackgroundTransparency = 0,
		LayoutOrder = order,
	})
	UIKit.corner(toast, 14)
	UIKit.pad(toast, 16, 8)
	UIKit.make("UISizeConstraint", toast, { MaxSize = Vector2.new(460, 200) })
	UIKit.title(toast, `{ICONS[kind]}  {message}`, 18, {
		TextColor3 = UIKit.Colors.white,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
	})
	local scale = UIKit.make("UIScale", toast, { Scale = 0.7 })
	toast.Parent = holder
	TweenService:Create(scale, SLIDE, { Scale = 1 }):Play()
	table.insert(active, toast)
	if #active > feel.maxToasts then
		remove(active[1])
	end
	task.delay(feel.toastSeconds, remove, toast)
end

-- Narrow screens need the space beside the money display.
function Toasts.resize(available: Vector2, narrow: boolean)
	holder.Position = UDim2.new(0.5, 0, 0, if narrow then 250 else 84)
	holder.Size = UDim2.fromOffset(math.min(460, available.X - 20), 0)
end

function Toasts.start(parent: Instance)
	holder = UIKit.box(parent, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 64),
		Size = UDim2.fromOffset(460, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 50,
	})
	UIKit.stack(holder, false, 6).HorizontalAlignment = Enum.HorizontalAlignment.Center
end

return Toasts
