--!strict
-- A creature portrait in a ViewportFrame.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local CreatureModel = require(Shared.Visual.CreatureModel)
local UIKit = require(script.Parent.UIKit)

local Thumbnail = {}

local SHADOW = Color3.fromRGB(70, 64, 82)
-- Taller bodies need the camera higher and further away.
local FRAMING: { [string]: { height: number, zoom: number } } = {
	Round = { height = 2.5, zoom = 1.2 },
	Long = { height = 2.1, zoom = 1.1 },
	Tall = { height = 3.2, zoom = 1.45 },
}

local function cameraFor(speciesId: string): CFrame
	local framing = FRAMING[GameConfig.Species[speciesId].look.shape]
	local focus = Vector3.new(0, framing.height, 0)
	return CFrame.lookAt(focus + Vector3.new(3.4, 1.7, -7.4) * framing.zoom, focus)
end

export type Options = { stage: string?, size: number?, morph: string?, hidden: boolean? }

-- Returns the frame and the model, so a caller may spin it.
function Thumbnail.new(parent: Instance, speciesId: string, options: Options): (ViewportFrame, Model)
	local frame = UIKit.make("ViewportFrame", nil, {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Ambient = Color3.fromRGB(190, 190, 200),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-0.5, -1, 0.7),
	}) :: ViewportFrame
	local camera = UIKit.make("Camera", frame, { FieldOfView = 40, CFrame = cameraFor(speciesId) })
	frame.CurrentCamera = camera
	local model = CreatureModel.new(speciesId, options.stage or "Adult", options.size or 0.5, options.morph or "", false)
	if options.hidden then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Color = SHADOW
				part.Material = Enum.Material.SmoothPlastic
			end
		end
	end
	model.Parent = frame
	frame.Parent = parent
	return frame, model
end

return Thumbnail
