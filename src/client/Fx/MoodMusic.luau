--!strict
-- Picks the music from what is happening to this player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(script.Parent.Audio)

local MoodMusic = {}

function MoodMusic.start()
	local player = Players.LocalPlayer
	local exhibition = ReplicatedStorage:WaitForChild("ZooWorld"):WaitForChild("Exhibition")
	local function refresh()
		if player:GetAttribute("CarryEndsAt") then
			Audio.setMood("Challenge")
		elseif player:GetAttribute("ExhibitionEntry") and exhibition:GetAttribute("Phase") ~= "Open" then
			Audio.setMood("Exhibition")
		else
			Audio.setMood("Cozy")
		end
	end
	player:GetAttributeChangedSignal("CarryEndsAt"):Connect(refresh)
	player:GetAttributeChangedSignal("ExhibitionEntry"):Connect(refresh)
	exhibition:GetAttributeChangedSignal("Phase"):Connect(refresh)
	refresh()
end

return MoodMusic
