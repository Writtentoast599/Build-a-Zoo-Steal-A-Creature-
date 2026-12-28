--!strict
-- Small rounded people for visitors and the warden.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Build = require(Shared.Visual.Build)

export type Person = { root: Part, shirt: Part, trousers: Part, hat: Part, brim: Part }

local PersonModel = {}

local SKIN_TONES = {
	Color3.fromRGB(255, 219, 184),
	Color3.fromRGB(224, 172, 125),
	Color3.fromRGB(176, 122, 84),
	Color3.fromRGB(112, 74, 52),
}
local EYE = Color3.fromRGB(40, 35, 45)

local function attach(root: Part, part: Part): Part
	local joint = Instance.new("Weld")
	joint.Part0 = root
	joint.Part1 = part
	joint.C0 = root.CFrame:ToObjectSpace(part.CFrame)
	joint.Parent = part
	part.Massless = true
	part.Anchored = false
	return part
end

-- The root sits on the ground, facing -Z.
function PersonModel.new(parent: Instance, index: number): Person
	local skin = SKIN_TONES[index % #SKIN_TONES + 1]
	local white = Color3.new(1, 1, 1)
	local root = Build.part(parent, { size = Vector3.one * 0.2, cframe = CFrame.identity, color = skin, transparency = 1, name = "Person" })
	local function piece(size: Vector3, offset: Vector3, color: Color3, shape: Enum.PartType?): Part
		return attach(root, Build.part(root, { size = size, cframe = CFrame.new(offset), color = color, shape = shape }))
	end
	piece(Vector3.one * 1.3, Vector3.new(0, 3.4, 0), skin, Enum.PartType.Ball)
	for _, side in { -1, 1 } do
		piece(Vector3.one * 0.18, Vector3.new(side * 0.25, 3.5, -0.6), EYE, Enum.PartType.Ball)
	end
	return {
		root = root,
		trousers = piece(Vector3.new(1.1, 1.3, 0.8), Vector3.new(0, 0.7, 0), white),
		shirt = piece(Vector3.new(1.3, 1.5, 0.95), Vector3.new(0, 2.05, 0), white),
		hat = piece(Vector3.new(0.95, 0.6, 0.95), Vector3.new(0, 4.2, 0), white),
		brim = piece(Vector3.new(1.6, 0.15, 1.6), Vector3.new(0, 3.95, 0), white),
	}
end

function PersonModel.dress(person: Person, primary: Color3, secondary: Color3)
	person.shirt.Color = primary
	person.hat.Color = primary
	person.brim.Color = secondary
	person.trousers.Color = secondary
end

return PersonModel
