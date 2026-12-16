--!strict
-- RateLimiter: per-player token bucket.
--
-- Every remote a client can call needs a ceiling. Without one, a single modified
-- client can call the shop 500 times a second and the server does the work.
--
-- Buckets are keyed by user and an optional scope, so one spammed remote does not
-- use up the budget of another.

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type Bucket = { tokens: number, last: number }

function RateLimiter.new(perSecond: number, burst: number?)
	local self = setmetatable({}, RateLimiter)
	self.rate = perSecond
	self.capacity = burst or perSecond
	self.buckets = {} :: { [number]: { [string]: Bucket } }
	return self
end

function RateLimiter:allow(userId: number, scope: string?): boolean
	local now = os.clock()
	local byScope = self.buckets[userId]
	if not byScope then
		byScope = {}
		self.buckets[userId] = byScope
	end

	local key = scope or ""
	local bucket = byScope[key]
	if not bucket then
		bucket = { tokens = self.capacity, last = now }
		byScope[key] = bucket
	end

	local elapsed = now - bucket.last
	bucket.last = now
	bucket.tokens = math.min(self.capacity, bucket.tokens + elapsed * self.rate)

	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

function RateLimiter:forget(userId: number)
	self.buckets[userId] = nil
end

return RateLimiter
