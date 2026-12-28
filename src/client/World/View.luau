--!strict
-- Where the camera is, sampled once per frame and shared by every renderer.

local Workspace = game:GetService("Workspace")

local View = {}

local focus = Vector3.zero

function View.refresh()
	local camera = Workspace.CurrentCamera
	if camera then
		focus = camera.CFrame.Position
	end
end

function View.distance(point: Vector3): number
	return (point - focus).Magnitude
end

return View
