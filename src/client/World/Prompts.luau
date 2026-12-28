--!strict
-- ProximityPrompts made on the client. They only ask; the server decides.

export type PromptSpec = {
	action: string,
	object: string,
	range: number,
	hold: number?,
	onTrigger: () -> (),
}

local Prompts = {}

function Prompts.add(part: BasePart, spec: PromptSpec): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = spec.action
	prompt.ObjectText = spec.object
	prompt.MaxActivationDistance = spec.range
	prompt.HoldDuration = spec.hold or 0
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function()
		spec.onTrigger()
	end)
	prompt.Parent = part
	return prompt
end

return Prompts
