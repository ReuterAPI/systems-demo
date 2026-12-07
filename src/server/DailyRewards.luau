--!strict
-- DailyRewards: streak-aware daily claim.
--
-- Stored as a UTC day number, not a timestamp, so "yesterday" is an integer
-- comparison and nobody has to reason about time zones again.

local DailyRewards = {}
DailyRewards.__index = DailyRewards

local SECONDS_PER_DAY = 86400

local function today(): number
	return math.floor(os.time() / SECONDS_PER_DAY)
end

function DailyRewards.new(base: number, streakBonus: number, maxStreak: number)
	local self = setmetatable({}, DailyRewards)
	self.base = base
	self.bonus = streakBonus
	self.maxStreak = maxStreak
	return self
end

-- Returns (amount, newStreak, reason). amount 0 means no claim available.
function DailyRewards:claim(state: { lastDay: number?, streak: number? }): (number, number, string?)
	local now = today()
	local last = state.lastDay or 0
	local streak = state.streak or 0

	if last == now then
		return 0, streak, "already_claimed_today"
	end

	if last == now - 1 then
		streak = math.min(streak + 1, self.maxStreak)
	else
		streak = 1
	end

	local amount = self.base + (streak - 1) * self.bonus
	state.lastDay = now
	state.streak = streak
	return amount, streak, nil
end

return DailyRewards
