--!strict
--[[
	Opt-in borrowing challenges. Everything here lives in memory only: neither
	save ever records a borrow, so no crash can move or lose a creature.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.GameConfig)
local CreatureRules = require(Shared.Rules.CreatureRules)
local PlotLayout = require(Shared.Rules.PlotLayout)
local Types = require(Shared.Types)
local Characters = require(script.Parent.Parent.World.Characters)
local DataService = require(script.Parent.Parent.Data.DataService)
local MovementGuard = require(script.Parent.Parent.Net.MovementGuard)
local Router = require(script.Parent.Parent.Net.Router)
local StateSync = require(script.Parent.Parent.Net.StateSync)
local ZooWorld = require(script.Parent.Parent.World.ZooWorld)
local PlotService = require(script.Parent.PlotService)
local Telemetry = require(script.Parent.Telemetry)
local Wallet = require(script.Parent.Wallet)
local ZooMath = require(script.Parent.ZooMath)

type Guest = { species: string, size: number, morph: string }
type Challenge = { owner: Player?, guest: Guest, deadline: number }

local BorrowService = {}

local config = GameConfig.Borrow
local TICK_SECONDS = 0.25
local DAY = 86400

local active: { [Player]: Challenge } = {}
local borrowerReadyAt: { [Player]: number } = {}
local practiceReadyAt: { [Player]: number } = {}
local ownerReadyAt: { [Player]: number } = {}
local toggleReadyAt: { [Player]: number } = {}
local guests: { [number]: { owner: Player?, untilTime: number } } = {} -- by plot

local function setCarry(player: Player, challenge: Challenge?)
	player:SetAttribute("CarryOwner", if challenge and challenge.owner then challenge.owner.UserId else nil)
	player:SetAttribute("CarryMorph", if challenge then challenge.guest.morph else nil)
	player:SetAttribute("CarryEndsAt", if challenge then challenge.deadline else nil)
	player:SetAttribute("CarryPractice", if challenge and not challenge.owner then true else nil)
	player:SetAttribute("CarrySpecies", if challenge then challenge.guest.species else nil)
	local humanoid = Characters.humanoid(player)
	if humanoid then
		humanoid.WalkSpeed = if challenge then config.carryWalkSpeed else GameConfig.World.walkSpeed
	end
end

local function finish(player: Player): Challenge
	local challenge = active[player]
	active[player] = nil
	setCarry(player, nil)
	return challenge
end

-- Ends a challenge with the creature safely back where it belongs.
function BorrowService.fail(player: Player, message: string)
	if active[player] then
		local challenge = finish(player)
		StateSync.effect(player, "borrowFailed", message, "info")
		if challenge.owner then
			StateSync.effect(challenge.owner, "notice", "Your creature is safely back home.", "good")
		end
		Telemetry.custom(player, "BorrowFailed")
	end
end

local function clearGuest(plot: number)
	guests[plot] = nil
	local record = ZooWorld.plot(plot)
	for _, key in { "GuestSpecies", "GuestSize", "GuestMorph", "GuestFrom", "GuestUntil" } do
		record:SetAttribute(key, nil)
	end
end

local function welcomeGuest(plot: number, challenge: Challenge)
	local untilTime = Workspace:GetServerTimeNow() + config.guestSeconds
	guests[plot] = { owner = challenge.owner, untilTime = untilTime }
	ZooWorld.write(ZooWorld.Plots, `Plot{plot}`, {
		GuestSize = challenge.guest.size,
		GuestMorph = challenge.guest.morph,
		GuestFrom = if challenge.owner then challenge.owner.DisplayName else "Professor Pip",
		GuestUntil = untilTime,
		GuestSpecies = challenge.guest.species,
	})
end

local function deliver(player: Player, profile: Types.Profile, plot: number)
	local challenge = finish(player)
	local level = ZooMath.level(profile)
	local owner = challenge.owner
	local practice = owner == nil
	local ribbons = if practice then config.practiceRibbons else config.borrowerRibbons
	Wallet.addRibbons(player, profile, ribbons, "Borrow")
	Wallet.addCoins(player, profile, (if practice then config.practiceCoins else config.borrowerCoins) * level, "Borrow")
	Wallet.addXp(player, profile, GameConfig.Xp.borrow)
	welcomeGuest(plot, challenge)
	StateSync.effect(player, "borrowWon", `Your guest has arrived! +{ribbons} ribbons`, "good")
	Telemetry.custom(player, "BorrowWon")

	local ownerProfile = owner and DataService.get(owner)
	if owner and ownerProfile then
		local thanks = config.ownerCoins * ZooMath.level(ownerProfile)
		Wallet.addCoins(owner, ownerProfile, thanks, "BorrowThanks")
		StateSync.effect(
			owner,
			"notice",
			`{player.DisplayName} is hosting your creature. It is still earning for you, and they paid {thanks} coins!`,
			"good"
		)
	end
end

local function begin(player: Player, owner: Player?, guest: Guest)
	local challenge = {
		owner = owner,
		guest = guest,
		deadline = Workspace:GetServerTimeNow() + config.carrySeconds,
	}
	active[player] = challenge
	setCarry(player, challenge)
end

local function canCarry(player: Player, profile: Types.Profile): (boolean, string)
	if ZooMath.level(profile) < GameConfig.Levels.borrowLevel then
		return false, `Borrowing unlocks at zoo level {GameConfig.Levels.borrowLevel}.`
	end
	if active[player] then
		return false, "You are already carrying a creature."
	end
	return true, ""
end

local function waitText(readyAt: number?, now: number): string?
	return if readyAt and now < readyAt then `{math.ceil(readyAt - now)}s` else nil
end

local function startBorrow(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	local allowed, reason = canCarry(player, profile)
	if not allowed then
		return false, reason
	end
	local now = os.clock()
	local wait = waitText(borrowerReadyAt[player], now)
	if wait then
		return false, `Rest a little first. Ready in {wait}.`
	end
	if not profile.borrowOpen then
		return false, "Turn on borrowing in the Compete menu first. It works both ways."
	end
	local owner = Players:GetPlayerByUserId(payload.owner)
	local ownerProfile = owner and DataService.get(owner)
	local plot = owner and PlotService.plotOf(owner)
	if not owner or not ownerProfile or not plot or owner == player then
		return false, "That zoo is closed right now."
	end
	if not ownerProfile.borrowOpen then
		return false, "This zoo is not part of borrowing challenges."
	end
	if waitText(ownerReadyAt[owner], now) then
		return false, "This zoo was visited recently. Try another one."
	end
	local creature = ZooMath.creature(ownerProfile, payload.creature)
	if not creature or creature.slot == 0 then
		return false, "That creature is not on show."
	end
	if creature.locked then
		return false, "That creature is locked. Its keeper wants it to stay."
	end
	if creature.growth < 1 then
		return false, "Only adults can go on a visit."
	end
	if not Characters.isNear(player, PlotLayout.signCFrame(plot, creature.slot).Position, config.startRange) then
		return false, "Get closer to the enclosure."
	end
	ownerReadyAt[owner] = now + config.ownerCooldown
	borrowerReadyAt[player] = now + config.borrowerCooldown
	begin(player, owner, { species = creature.species, size = CreatureRules.size(creature), morph = creature.morph })
	StateSync.effect(owner, "borrowAlert", `{player.DisplayName} is borrowing your creature! Reach them to reclaim it.`, "info")
	Telemetry.custom(player, "BorrowStarted")
	return true, "Walk it home before time runs out!"
end

-- The practice zoo shows a different creature every day.
function BorrowService.practiceSpecies(): string
	local choices = {}
	for id, species in GameConfig.Species do
		if species.weight > 0 then
			table.insert(choices, id)
		end
	end
	table.sort(choices)
	return choices[os.time() // DAY % #choices + 1]
end

local function startPractice(player: Player, profile: Types.Profile): (boolean, string)
	local allowed, reason = canCarry(player, profile)
	if not allowed then
		return false, reason
	end
	local now = os.clock()
	local wait = waitText(practiceReadyAt[player], now)
	if wait then
		return false, `Professor Pip's creature is napping. Ready in {wait}.`
	end
	if not Characters.isNear(player, GameConfig.World.miniZooCenter, config.startRange) then
		return false, "Get closer to the practice enclosure."
	end
	practiceReadyAt[player] = now + config.practiceCooldown
	begin(player, nil, { species = BorrowService.practiceSpecies(), size = 0.5, morph = "" })
	return true, "Slip past the warden and walk home!"
end

local function reclaim(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	local borrower = Players:GetPlayerByUserId(payload.borrower)
	local challenge = borrower and active[borrower]
	if not borrower or not challenge or challenge.owner ~= player then
		return false, "There is nothing to reclaim."
	end
	local position = Characters.position(borrower)
	if not position or not Characters.isNear(player, position, config.reclaimRange) then
		return false, "Get closer to them."
	end
	BorrowService.fail(borrower, "The keeper caught up with you. Good try!")
	Wallet.addRibbons(player, profile, config.reclaimRibbons, "Reclaim")
	return true, `Reclaimed! +{config.reclaimRibbons} ribbons`
end

local function toggle(player: Player, profile: Types.Profile, payload: any): (boolean, string)
	if ZooMath.level(profile) < GameConfig.Levels.borrowLevel then
		return false, `Borrowing unlocks at zoo level {GameConfig.Levels.borrowLevel}.`
	end
	if active[player] then
		return false, "Finish your challenge first."
	end
	local now = os.clock()
	local wait = waitText(toggleReadyAt[player], now)
	if wait then
		return false, `You can change this again in {wait}.`
	end
	toggleReadyAt[player] = now + config.toggleCooldown
	profile.borrowOpen = payload.open
	StateSync.mark(player, "borrowOpen")
	PlotService.publishHeader(player, profile)
	return true, if payload.open then "Borrowing is on. Lock anyone who should stay home." else "Borrowing is off."
end

local function step(player: Player, challenge: Challenge, now: number)
	local profile = DataService.get(player)
	local plot = PlotService.plotOf(player)
	if not profile or not plot or not Characters.position(player) then
		BorrowService.fail(player, "The creature wandered back home.")
	elseif now >= challenge.deadline then
		BorrowService.fail(player, "Time is up. The creature wandered back home.")
	elseif Characters.isNear(player, PlotLayout.point(plot, PlotLayout.Gate), config.deliverRange) then
		deliver(player, profile, plot)
	end
end

local function forget(player: Player)
	if active[player] then
		finish(player)
	end
	for borrower, challenge in table.clone(active) do
		if challenge.owner == player then
			challenge.owner = nil
			BorrowService.fail(borrower, "The keeper left, so the creature went home.")
		end
	end
	for plot, guest in table.clone(guests) do
		if guest.owner == player or player:GetAttribute("Plot") == plot then
			clearGuest(plot)
		end
	end
	borrowerReadyAt[player] = nil
	practiceReadyAt[player] = nil
	ownerReadyAt[player] = nil
	toggleReadyAt[player] = nil
end

-- Everyone carrying the practice creature, for the warden.
function BorrowService.practiceCarriers(): { Player }
	local carriers = {}
	for player, challenge in active do
		if not challenge.owner then
			table.insert(carriers, player)
		end
	end
	return carriers
end

function BorrowService.start()
	Router.on("BorrowToggle", {}, toggle)
	Router.on("BorrowStart", { physical = true }, startBorrow)
	Router.on("PracticeStart", { physical = true }, startPractice)
	Router.on("Reclaim", { physical = true }, reclaim)
	Players.PlayerRemoving:Connect(forget)
	MovementGuard.jumped.connect(function(player)
		BorrowService.fail(player, "You moved too fast and the creature got dizzy.")
	end)
	task.spawn(function()
		while true do
			task.wait(TICK_SECONDS)
			local now = Workspace:GetServerTimeNow()
			for player, challenge in table.clone(active) do
				step(player, challenge, now)
			end
			for plot, guest in table.clone(guests) do
				if now >= guest.untilTime then
					clearGuest(plot)
				end
			end
		end
	end)
end

return BorrowService
