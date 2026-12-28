--!nocheck
-- Plays through the same prompts and buttons a person would use.

local Scheduler = require("./scheduler")

local Bot = {}
Bot.__index = Bot

function Bot.new(world, name, userId, options)
	local player, peer = world:join(name, userId, options)
	return setmetatable({ world = world, player = player, peer = peer }, Bot)
end

function Bot:profile()
	return self.world:module("Data/DataService").get(self.player)
end

function Bot:position()
	return self.player.Character.HumanoidRootPart.Position
end

function Bot:walkTo(point, limit)
	self.world.goals[self.player] = point
	local left = limit or 60
	while self.world.goals[self.player] and left > 0 do
		self.world:run(0.1)
		left -= 0.1
	end
	assert(left > 0, "the bot never arrived")
end

function Bot:teleport(point)
	local root = self.player.Character.HumanoidRootPart
	root.CFrame += point - root.Position
end

function Bot:findPrompt(action, object)
	local best, bestDistance
	for _, item in self.peer.services.Workspace:GetDescendants() do
		if item.ClassName == "ProximityPrompt" and item.Enabled and item.ActionText == action then
			local distance = (item.Parent.Position - self:position()).Magnitude
			if (not object or string.find(item.ObjectText, object)) and (not best or distance < bestDistance) then
				best, bestDistance = item, distance
			end
		end
	end
	return best, bestDistance
end

function Bot:prompt(action, object)
	local prompt, distance = self:findPrompt(action, object)
	assert(prompt, `no prompt "{action}"`)
	assert(distance <= prompt.MaxActivationDistance, `prompt "{action}" is {distance} studs away`)
	prompt.Triggered:Fire(self.player)
	self.world:run(0.6)
end

local function isShown(item)
	while item and item.ClassName ~= "PlayerGui" do
		if item:IsA("GuiObject") and not item.Visible then
			return false
		end
		item = item.Parent
	end
	return item ~= nil
end

function Bot:texts()
	local list = {}
	for _, item in self.player.PlayerGui:GetDescendants() do
		if (item.ClassName == "TextLabel" or item.ClassName == "TextButton") and isShown(item) then
			table.insert(list, item.Text)
		end
	end
	return list
end

function Bot:sees(pattern)
	for _, text in self:texts() do
		if string.find(text, pattern) then
			return true
		end
	end
	return false
end

function Bot:findButton(pattern)
	for _, item in self.player.PlayerGui:GetDescendants() do
		if item.ClassName == "TextButton" and string.find(item.Text, pattern) and isShown(item) then
			return item
		end
	end
	return nil
end

function Bot:press(pattern)
	local button = self:findButton(pattern)
	assert(button, `no button "{pattern}" on screen`)
	button.Activated:Fire()
	self.world:run(0.5)
end

-- Sends a raw request, the way an exploiter would.
function Bot:request(action, payload)
	local result
	Scheduler.runAs(self.peer, function()
		result = self.world.services.ReplicatedStorage.Request:InvokeServer(action, payload or {})
	end)
	self.world:run(0.2)
	return result
end

function Bot:requestQuietly(action, payload)
	Scheduler.runAs(self.peer, function()
		self.world.services.ReplicatedStorage.Request:InvokeServer(action, payload)
	end)
end

function Bot:leave()
	self.world:leave(self.player)
	self.world:run(2)
end

return Bot
