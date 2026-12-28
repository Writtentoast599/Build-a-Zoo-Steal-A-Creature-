--!strict
-- Gentle camera shake and field of view kicks. Both respect Reduce motion.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Store = require(script.Parent.Parent.Core.Store)

local CameraFx = {}

local feel = GameConfig.Feel
local SMALLEST_SHAKE = 0.01
local strength = 0
local kick = 0

function CameraFx.isCalm(): boolean
	return Store.get().settings.reduceMotion or GuiService.ReducedMotionEnabled
end

function CameraFx.shake(amount: number)
	if not CameraFx.isCalm() then
		strength = math.max(strength, amount)
	end
end

function CameraFx.kick(degrees: number)
	if not CameraFx.isCalm() then
		kick = degrees
	end
end

local function update(seconds: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	if strength > SMALLEST_SHAKE then
		local now = os.clock()
		-- Smooth noise, not random jumps, so the view never judders.
		camera.CFrame *= CFrame.new(math.noise(now * 9, 0) * strength, math.noise(0, now * 9) * strength, 0)
		strength *= math.exp(-feel.shakeDecay * seconds)
	end
	if kick ~= 0 then
		kick *= math.exp(-seconds / feel.fovReturnSeconds * 3)
		if math.abs(kick) < 0.05 then
			kick = 0
		end
		camera.FieldOfView = feel.fovBase + kick
	end
end

function CameraFx.start()
	RunService:BindToRenderStep("ZooCameraFx", Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraFx
