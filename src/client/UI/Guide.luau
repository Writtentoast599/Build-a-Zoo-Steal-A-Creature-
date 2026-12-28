--!strict
-- The first-session guide: one sentence, one arrow, one thing to do.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local PlotLayout = require(Shared.Rules.PlotLayout)
local TutorialSteps = require(Shared.TutorialSteps)
local Build = require(Shared.Visual.Build)
local Store = require(script.Parent.Parent.Core.Store)
local Audio = require(script.Parent.Parent.Fx.Audio)
local Hud = require(script.Parent.Hud)
local UIKit = require(script.Parent.UIKit)

local Guide = {}

local GOLD = Color3.fromRGB(230, 159, 0)
local banner: Frame
local label: TextLabel
local marker: Part
local beam: Beam
local targetAttachment: Attachment
local shownStep = 0

local function slotPoint(): Vector3
	local state = Store.get()
	for slot in state.enclosures do
		return PlotLayout.signCFrame(state.plot, tonumber(slot) :: number).Position
	end
	return PlotLayout.signCFrame(state.plot, 1).Position
end

local function targetPoint(target: string): Vector3?
	local plot = Store.get().plot
	if plot == 0 then
		return nil
	elseif target == "StarterEgg" then
		return PlotLayout.point(plot, PlotLayout.StarterEgg)
	elseif target == "Incubator" then
		return PlotLayout.point(plot, PlotLayout.Incubator)
	elseif target == "Booth" then
		return PlotLayout.point(plot, PlotLayout.Booth)
	elseif target == "Slot" then
		return slotPoint()
	elseif target == "Meadow" then
		return GameConfig.Biomes.Meadow.zoneCenter
	end
	return nil
end

local function attachBeam()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local existing = root:FindFirstChild("GuideStart")
	if existing and existing:IsA("Attachment") then
		beam.Attachment0 = existing
		return
	end
	local start = Instance.new("Attachment")
	start.Name = "GuideStart"
	start.Parent = root
	beam.Attachment0 = start
end

local function refresh()
	local index = Store.get().tutorialStep
	local step = TutorialSteps[index]
	banner.Visible = step ~= nil
	local point = if step then targetPoint(step.target) else nil
	beam.Enabled = point ~= nil
	marker.Transparency = if point then 0.15 else 1
	Hud.setMenuHint(step ~= nil and step.target == "None")
	if point then
		marker.CFrame = CFrame.new(point + Vector3.new(0, 9, 0)) * CFrame.Angles(math.pi, 0, 0)
		attachBeam()
	end
	if step then
		label.Text = `{index}/{#TutorialSteps}  {step.text}`
	end
	if shownStep > 0 and index > shownStep then
		Audio.play("good")
		if not step then
			Hud.banner("You are a zookeeper!", "Fill the Book, tune your habitats, and have fun.")
		end
	end
	shownStep = index
end

function Guide.resize(available: Vector2)
	banner.Size = UDim2.fromOffset(math.min(420, available.X - 24), 0)
end

function Guide.start(parent: Instance)
	banner = UIKit.box(parent, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(420, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = UIKit.Colors.paper,
		BackgroundTransparency = 0,
		Visible = false,
	})
	UIKit.corner(banner, 16)
	UIKit.stroke(banner, GOLD, 3)
	UIKit.pad(banner, 16, 10)
	label = UIKit.title(banner, "", 19, { TextXAlignment = Enum.TextXAlignment.Center })

	marker = Build.part(Workspace, {
		size = Vector3.new(2, 3, 2), cframe = CFrame.new(0, -90, 0), color = GOLD, transparency = 1, name = "GuideMarker",
	})
	local cone = Instance.new("SpecialMesh")
	cone.MeshType = Enum.MeshType.Sphere
	cone.Parent = marker
	targetAttachment = Instance.new("Attachment")
	targetAttachment.Position = Vector3.new(0, 6, 0) -- the marker is upside down, so this is below it
	targetAttachment.Parent = marker
	beam = Instance.new("Beam")
	beam.Attachment1 = targetAttachment
	beam.Color = ColorSequence.new(GOLD)
	beam.Transparency = NumberSequence.new(0.35)
	beam.Width0 = 0.6
	beam.Width1 = 0.6
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Enabled = false
	beam.Parent = marker

	Store.watch({ "tutorialStep", "plot", "enclosures" }, refresh)
	Players.LocalPlayer.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart")
		refresh()
	end)
	refresh()
end

return Guide
