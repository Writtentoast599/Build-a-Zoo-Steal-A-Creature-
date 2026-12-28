--!strict
-- Moves the guide forward by looking at what the player has actually done.

local Shared = game:GetService("ReplicatedStorage").Shared
local TutorialSteps = require(Shared.TutorialSteps)
local Types = require(Shared.Types)
local DataService = require(script.Parent.Parent.Data.DataService)
local Router = require(script.Parent.Parent.Net.Router)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local Telemetry = require(script.Parent.Telemetry)

local TutorialService = {}

local function advance(player: Player, profile: Types.Profile)
	local before = profile.tutorialStep
	while profile.tutorialStep <= #TutorialSteps and TutorialSteps[profile.tutorialStep].isDone(profile) do
		Telemetry.onboarding(player, profile.tutorialStep, TutorialSteps[profile.tutorialStep].id)
		profile.tutorialStep += 1
	end
	if profile.tutorialStep ~= before then
		StateSync.mark(player, "tutorialStep")
	end
end

function TutorialService.start()
	DataService.loaded.connect(advance)
	Router.succeeded.connect(function(player, profile)
		advance(player, profile)
	end)
end

return TutorialService
