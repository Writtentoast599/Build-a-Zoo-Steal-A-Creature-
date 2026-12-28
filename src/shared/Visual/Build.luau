--!strict
-- One way to make a primitive part, so every part is anchored, quiet and cheap.

export type PartSpec = {
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	collide: boolean?,
	transparency: number?,
	shadow: boolean?,
	name: string?,
}

local Build = {}

function Build.part(parent: Instance?, spec: PartSpec): Part
	local part = Instance.new("Part")
	part.Name = spec.name or "Part"
	part.Anchored = true
	part.CanCollide = spec.collide == true
	part.CanTouch = false
	part.CanQuery = spec.collide == true
	part.CastShadow = spec.shadow == true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Shape = spec.shape or Enum.PartType.Block
	part.Material = spec.material or Enum.Material.SmoothPlastic
	part.Color = spec.color
	part.Transparency = spec.transparency or 0
	part.Size = spec.size
	part.CFrame = spec.cframe
	part.Parent = parent
	return part
end

-- A flat sign with one line of text. Returns the label so the text can change.
function Build.sign(parent: Instance, spec: PartSpec, face: Enum.NormalId, text: string, textColor: Color3): TextLabel
	local board = Build.part(parent, spec)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.MaxDistance = 160
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = textColor
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
	gui.Parent = board
	return label
end

return Build
