--!strict
-- Analytics events. A failed event never affects the game.

local AnalyticsService = game:GetService("AnalyticsService")
local RunService = game:GetService("RunService")

local Telemetry = {}

-- Roblox only records events from live servers.
local enabled = not RunService:IsStudio()

local function send(call: () -> ())
	if enabled then
		task.spawn(pcall, call)
	end
end

function Telemetry.custom(player: Player, name: string, value: number?)
	send(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1)
	end)
end

function Telemetry.onboarding(player: Player, step: number, name: string)
	send(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

function Telemetry.level(player: Player, level: number)
	send(function()
		AnalyticsService:LogProgressionCompleteEvent(player, "ZooLevel", level)
	end)
end

function Telemetry.economy(player: Player, earned: boolean, currency: string, amount: number, balance: number, reason: string)
	if amount <= 0 then
		return
	end
	send(function()
		AnalyticsService:LogEconomyEvent(
			player,
			if earned then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink,
			currency,
			amount,
			balance,
			Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
			reason
		)
	end)
end

return Telemetry
