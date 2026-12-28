--!strict
-- Server entry point. Order matters only where a comment says so.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameConfig = require(Shared.GameConfig)
local Logger = require(Shared.Util.Logger)

local services = {
	require(script.World.ZooWorld),
	require(script.World.MapBuilder),
	require(script.Net.StateSync),
	require(script.Net.MovementGuard),
	-- PlotService comes before anything that reacts to a loaded profile, because it assigns the plot.
	require(script.Services.PlotService),
	require(script.Services.EggService),
	require(script.Services.EnclosureService),
	require(script.Services.ZooSimService),
	require(script.Services.UpgradeService),
	require(script.Services.BreedingService),
	require(script.Services.ExhibitionService),
	require(script.Services.BorrowService),
	require(script.Services.WardenService),
	require(script.Services.CosmeticService),
	require(script.Services.PurchaseService),
	require(script.Services.PlayerService),
	require(script.Services.TutorialService),
	require(script.Services.LeaderboardService),
	-- The router opens after every handler exists, and players load last.
	require(script.Net.Router),
	require(script.Data.DataService),
} :: { { start: () -> () } }

for _, service in services do
	service.start()
end

Logger.new("Server").info(`Ready, version {GameConfig.Version}`)
