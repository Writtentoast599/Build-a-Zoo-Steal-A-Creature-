--!strict
-- Safe reads of player characters.

local Characters = {}

function Characters.root(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function Characters.humanoid(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

function Characters.position(player: Player): Vector3?
	local humanoid = Characters.humanoid(player)
	local root = Characters.root(player)
	return if root and humanoid and humanoid.Health > 0 then root.Position else nil
end

function Characters.walkSpeed(player: Player): number
	local humanoid = Characters.humanoid(player)
	return if humanoid then humanoid.WalkSpeed else 0
end

function Characters.isNear(player: Player, point: Vector3, range: number): boolean
	local position = Characters.position(player)
	return position ~= nil and (position - point).Magnitude <= range
end

return Characters
