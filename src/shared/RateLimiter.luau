--!strict
-- RateLimiter: per-player token bucket.
--
-- Every remote a client can call needs a ceiling. Without one, a single modified
-- client can call the shop 500 times a second and the server does the work.

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type Bucket = { tokens: number, last: number }

function RateLimiter.new(perSecond: number, burst: number?)
	local self = setmetatable({}, RateLimiter)
	self.rate = perSecond
	self.capacity = burst or perSecond
	self.buckets = {} :: { [number]: Bucket }
	return self
end

function RateLimiter:allow(userId: number): boolean
	local now = os.clock()
	local bucket = self.buckets[userId]
	if not bucket then
		bucket = { tokens = self.capacity, last = now }
		self.buckets[userId] = bucket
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
