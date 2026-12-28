--!strict
-- Token buckets: one per player for everything, plus one per action.

local GameConfig = require(game:GetService("ReplicatedStorage").Shared.GameConfig)

type Bucket = { tokens: number, at: number }

local RateLimiter = {}

local net = GameConfig.Net
local buckets: { [Player]: { [string]: Bucket } } = {}

local function take(own: { [string]: Bucket }, name: string, rate: number, burst: number, now: number): boolean
	local bucket = own[name]
	if not bucket then
		bucket = { tokens = burst, at = now }
		own[name] = bucket
	end
	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.at) * rate)
	bucket.at = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

-- The action must already be known, so a client cannot create endless buckets.
function RateLimiter.allow(player: Player, action: string): boolean
	local own = buckets[player]
	if not own then
		own = {}
		buckets[player] = own
	end
	local now = os.clock()
	local limit = net.rates[action]
	return take(own, "*", net.globalRate, net.globalBurst, now)
		and take(own, action, if limit then limit.rate else net.defaultRate, if limit then limit.burst else net.defaultBurst, now)
end

function RateLimiter.forget(player: Player)
	buckets[player] = nil
end

return RateLimiter
