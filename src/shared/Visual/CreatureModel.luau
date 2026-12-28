--!strict
--[[
	Builds any creature from its config entry using about a dozen primitives.
	Used in the world and inside menu previews, so both always match.
	Creatures face -Z and stand on y = 0 of their pivot.
]]

local GameConfig = require(script.Parent.Parent.GameConfig)
local CreatureRules = require(script.Parent.Parent.Rules.CreatureRules)
local Build = require(script.Parent.Build)

local CreatureModel = {}

type Proportions = { body: Vector3, head: number, headAt: Vector3, legs: number }

local PROPORTIONS: { [string]: Proportions } = {
	Round = { body = Vector3.new(2.6, 2.3, 2.9), head = 1.8, headAt = Vector3.new(0, 1.2, -1.4), legs = 0.7 },
	Long = { body = Vector3.new(1.9, 1.7, 3.6), head = 1.6, headAt = Vector3.new(0, 1, -2), legs = 0.9 },
	Tall = { body = Vector3.new(2, 2.7, 2.4), head = 1.7, headAt = Vector3.new(0, 1.9, -0.9), legs = 1.3 },
}
local EYE = Color3.fromRGB(40, 35, 45)
local BALL = Enum.PartType.Ball
local TINT_SHARE = 0.45 -- how strongly a special look recolours the coat

-- Roblox balls are always round, so a mesh stretches them into egg shapes.
local function blob(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Build.part(parent, { size = size, cframe = cframe, color = color, material = material })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function addEars(model: Model, kind: string, head: CFrame, size: number, color: Color3, inner: Color3)
	if kind == "None" then
		return
	end
	for _, side in { -1, 1 } do
		if kind == "Long" then
			blob(model, Vector3.new(0.5, 2, 0.35), head * CFrame.new(side * size * 0.27, size * 0.85, 0.1) * CFrame.Angles(0, 0, -side * 0.15), color)
			blob(model, Vector3.new(0.26, 1.5, 0.2), head * CFrame.new(side * size * 0.27, size * 0.85, -0.1) * CFrame.Angles(0, 0, -side * 0.15), inner)
		elseif kind == "Pointy" then
			Build.part(model, {
				size = Vector3.new(0.3, 0.9, 0.7),
				cframe = head * CFrame.new(side * size * 0.32, size * 0.6, 0) * CFrame.Angles(0, side * math.pi / 2, 0),
				color = color, shape = Enum.PartType.Wedge,
			})
		else
			Build.part(model, { size = Vector3.one * 0.65, cframe = head * CFrame.new(side * size * 0.38, size * 0.42, 0), color = color, shape = BALL })
		end
	end
end

local function addTail(model: Model, kind: string, at: CFrame, color: Color3)
	if kind == "Puff" then
		Build.part(model, { size = Vector3.one * 0.9, cframe = at, color = color, shape = BALL })
	elseif kind == "Long" then
		blob(model, Vector3.new(0.6, 0.6, 2.2), at * CFrame.new(0, 0.5, 0.7) * CFrame.Angles(0.6, 0, 0), color)
	elseif kind == "Fin" then
		blob(model, Vector3.new(1.5, 0.3, 1), at * CFrame.new(0, -0.3, 0.3), color)
	end
end

local function addExtra(model: Model, kind: string, body: CFrame, head: CFrame, proportions: Proportions, accent: Color3)
	local size = proportions.body
	if kind == "Spikes" then
		for index = 0, 5 do
			Build.part(model, {
				size = Vector3.new(0.35, 0.9, 0.35),
				cframe = body * CFrame.new((index % 2 - 0.5) * 0.9, size.Y * 0.48, (index // 2 - 0.7) * 0.9) * CFrame.Angles(0.35, 0, -(index % 2 - 0.5) * 0.7),
				color = accent,
			})
		end
	elseif kind == "Mane" then
		blob(model, Vector3.new(2.7, 2.7, 1), head * CFrame.new(0, 0, 0.45), accent)
	elseif kind == "Antlers" then
		for _, side in { -1, 1 } do
			Build.part(model, { size = Vector3.new(0.22, 1.3, 0.22), cframe = head * CFrame.new(side * 0.5, 1.3, 0.1) * CFrame.Angles(0, 0, -side * 0.4), color = accent })
			Build.part(model, { size = Vector3.one * 0.5, cframe = head * CFrame.new(side * 0.8, 1.95, 0.1), color = accent, shape = BALL })
		end
	elseif kind == "Shell" then
		blob(model, Vector3.new(size.X * 1.12, size.Y * 0.9, size.Z * 0.95), body * CFrame.new(0, size.Y * 0.28, 0.2), accent)
	elseif kind == "Horn" then
		Build.part(model, { size = Vector3.new(0.3, 1.1, 0.3), cframe = head * CFrame.new(0, 1, -0.5) * CFrame.Angles(-0.4, 0, 0), color = accent })
	end
end

local function addFace(model: Model, head: CFrame, size: number, belly: Color3, accent: Color3)
	for _, side in { -1, 1 } do
		Build.part(model, { size = Vector3.one * 0.3, cframe = head * CFrame.new(side * size * 0.24, size * 0.1, -size * 0.44), color = EYE, shape = BALL })
	end
	blob(model, Vector3.new(size * 0.5, size * 0.36, size * 0.4), head * CFrame.new(0, -size * 0.16, -size * 0.38), belly)
	Build.part(model, { size = Vector3.one * 0.22, cframe = head * CFrame.new(0, -size * 0.08, -size * 0.58), color = accent, shape = BALL })
end

-- Joins every part to the root so moving one part moves the whole creature.
local function weld(model: Model, root: Part)
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") and item ~= root then
			local joint = Instance.new("Weld")
			joint.Part0 = root
			joint.Part1 = item
			joint.C0 = root.CFrame:ToObjectSpace(item.CFrame)
			joint.Parent = item
			item.Massless = true
			item.Anchored = false
		end
	end
end

--[[
	stage is Baby, Juvenile or Adult and size is 0 to 1.
	Set welded to false for ViewportFrames, which do not run physics.
]]
function CreatureModel.new(speciesId: string, stage: string, size: number, morph: string, welded: boolean): Model
	local look = GameConfig.Species[speciesId].look
	local proportions = PROPORTIONS[look.shape]
	local tint = CreatureRules.morphColor(morph)
	local coat = if tint then look.body:Lerp(tint, TINT_SHARE) else look.body
	local accent = if tint then look.accent:Lerp(tint, TINT_SHARE) else look.accent
	local glossy = if morph ~= "" then Enum.Material.Glass else nil

	local model = Instance.new("Model")
	model.Name = speciesId
	local root = Build.part(model, { size = Vector3.one * 0.2, cframe = CFrame.identity, color = coat, transparency = 1, name = "Root" })
	model.PrimaryPart = root

	local body = CFrame.new(0, proportions.legs + proportions.body.Y * 0.45, 0)
	local head = body * CFrame.new(proportions.headAt)
	blob(model, proportions.body, body, coat, glossy)
	blob(model, proportions.body * Vector3.new(0.75, 0.7, 0.8), body * CFrame.new(0, -proportions.body.Y * 0.2, -0.25), look.belly)
	Build.part(model, { size = Vector3.one * proportions.head, cframe = head, color = coat, shape = BALL, material = glossy })
	addFace(model, head, proportions.head, look.belly, accent)
	addEars(model, look.ears, head, proportions.head, coat, accent)
	addTail(model, look.tail, body * CFrame.new(0, 0, proportions.body.Z * 0.5), accent)
	addExtra(model, look.extra, body, head, proportions, accent)
	for index = 0, 3 do
		local x = (index % 2 - 0.5) * proportions.body.X * 0.6
		local z = (index // 2 - 0.5) * proportions.body.Z * 0.55
		Build.part(model, { size = Vector3.new(0.55, proportions.legs + 0.5, 0.55), cframe = CFrame.new(x, (proportions.legs + 0.5) / 2, z), color = accent })
	end

	local growth = if stage == "Adult" then 1 elseif stage == "Juvenile" then GameConfig.Creatures.juvenileAt else 0
	model:ScaleTo(CreatureRules.visualScale(growth, size))
	if welded then
		weld(model, root)
	end
	return model
end

return CreatureModel
