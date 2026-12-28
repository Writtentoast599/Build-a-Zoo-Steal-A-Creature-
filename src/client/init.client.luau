--!strict
-- Client entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- The server creates these at boot; everything below depends on them.
ReplicatedStorage:WaitForChild("ZooWorld")
ReplicatedStorage:WaitForChild("Request")

local Net = require(script.Core.Net)
local Quality = require(script.Core.Quality)
local Audio = require(script.Fx.Audio)
local CameraFx = require(script.Fx.CameraFx)
local MoodMusic = require(script.Fx.MoodMusic)
local Interface = require(script.UI.Interface)
local WorldRenderer = require(script.World.WorldRenderer)

Quality.start()
Audio.start()
CameraFx.start()
MoodMusic.start()
Interface.start()
WorldRenderer.start(Interface.openPanel, Interface.openSlot)
Net.start()
