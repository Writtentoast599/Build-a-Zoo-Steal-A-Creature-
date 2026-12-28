--!strict
-- Pooled confetti. Parts are made once, reused forever, and capped by graphics tier.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Build = require(Shared.Visual.Build)
local GameConfig = require(Shared.GameConfig)
local Quality = require(script.Parent.Parent.Core.Quality)
local CameraFx = require(script.Parent.CameraFx)

type Piece = { part: Part, velocity: Vector3, spin: number, left: number, live: boolean }

local Confetti = {}

local COLORS = {
	Color3.fromRGB(230, 159, 0),
	Color3.fromRGB(86, 180, 233),
	Color3.fromRGB(0, 158, 115),
	Color3.fromRGB(240, 228, 66),
	Color3.fromRGB(204, 121, 167),
}
local HIDDEN = CFrame.new(0, -90, 0)
local GRAVITY = Vector3.new(0, -26, 0)
local LIFE_SECONDS = 1.5

local pieces: { Piece } = {}
local folder: Folder
local nextPiece = 0
local liveCount = 0
local random = Random.new()

local function budget(): number
	local full = GameConfig.Graphics.particleBudget[Quality.tier()]
	return if CameraFx.isCalm() then full // 3 else full
end

local function pieceAt(index: number): Piece
	local piece = pieces[index]
	if not piece then
		piece = {
			part = Build.part(folder, { size = Vector3.new(0.45, 0.1, 0.45), cframe = HIDDEN, color = COLORS[index % #COLORS + 1] }),
			velocity = Vector3.zero,
			spin = 0,
			left = 0,
			live = false,
		}
		pieces[index] = piece
	end
	return piece
end

function Confetti.burst(position: Vector3, count: number)
	local limit = budget()
	for _ = 1, math.min(count, limit) do
		nextPiece = nextPiece % limit + 1
		local piece = pieceAt(nextPiece)
		if not piece.live then
			piece.live = true
			liveCount += 1
		end
		piece.velocity = Vector3.new(random:NextNumber(-9, 9), random:NextNumber(9, 20), random:NextNumber(-9, 9))
		piece.spin = random:NextNumber(-3, 3)
		piece.left = LIFE_SECONDS
		piece.part.CFrame = CFrame.new(position)
	end
end

function Confetti.update(seconds: number)
	if liveCount == 0 then
		return
	end
	for _, piece in pieces do
		if piece.live then
			piece.left -= seconds
			if piece.left <= 0 then
				piece.live = false
				liveCount -= 1
				piece.part.CFrame = HIDDEN
			else
				piece.velocity += GRAVITY * seconds
				piece.part.CFrame = (piece.part.CFrame + piece.velocity * seconds) * CFrame.Angles(piece.spin * seconds, 0, piece.spin * seconds)
			end
		end
	end
end

function Confetti.start()
	folder = Instance.new("Folder")
	folder.Name = "Confetti"
	folder.Parent = Workspace
end

return Confetti
