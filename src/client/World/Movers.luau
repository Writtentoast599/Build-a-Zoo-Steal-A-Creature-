--!strict
--[[
	Collects every part that moves this frame and hands them to the engine in one
	call. BulkMoveTo skips per-part change events, which is the largest single
	cost of moving many anchored parts. The lists are reused, so nothing is allocated.
]]

local Workspace = game:GetService("Workspace")

local Movers = {}

local parts: { BasePart } = {}
local frames: { CFrame } = {}
local count = 0

function Movers.move(part: BasePart, cframe: CFrame)
	count += 1
	parts[count] = part
	frames[count] = cframe
end

function Movers.flush()
	if count > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
		count = 0
	end
end

return Movers
