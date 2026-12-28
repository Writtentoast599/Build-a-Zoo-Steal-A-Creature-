--!strict
-- Levelled logging with a system tag. Info is silent in live servers.

local RunService = game:GetService("RunService")

export type Logger = {
	info: (message: string) -> (),
	warn: (message: string) -> (),
}

local Logger = {}

local verbose = RunService:IsStudio()

function Logger.new(tag: string): Logger
	return {
		info = function(message: string)
			if verbose then
				print(`[{tag}] {message}`)
			end
		end,
		warn = function(message: string)
			warn(`[{tag}] {message}`)
		end,
	}
end

return Logger
