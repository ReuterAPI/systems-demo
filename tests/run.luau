--!strict
-- The three modules that hold game rules, tested without Roblox.
--
-- Inventory, Shop and DailyRewards were written with no Roblox APIs on purpose, so
-- they run under `luau` on a CI machine. If a rule has to be trusted, it lives in
-- one of these and has a test here.

local Harness = require("./harness")

local Inventory = require("../src/server/Inventory")
local Shop = require("../src/server/Shop")
local DailyRewards = require("../src/server/DailyRewards")
local RateLimiter = require("../src/shared/RateLimiter")

local eq = Harness.eq
local truthy = Harness.truthy
local falsy = Harness.falsy

-- Inventory -----------------------------------------------------------------

Harness.section("Inventory")

Harness.test("starts empty", function()
	local inventory = Inventory.new()
	eq(inventory:count("sword"), 0)
	falsy(inventory:has("sword"))
end)

Harness.test("accepts an initial set and ignores zero counts", function()
	local inventory = Inventory.new({ sword = 2, shield = 0 })
	eq(inventory:count("sword"), 2)
	eq(inventory:count("shield"), 0)
end)

Harness.test("add accumulates", function()
	local inventory = Inventory.new()
	inventory:add("potion")
	inventory:add("potion", 3)
	eq(inventory:count("potion"), 4)
end)

Harness.test("remove refuses more than the player has", function()
	local inventory = Inventory.new({ potion = 1 })
	falsy(inventory:remove("potion", 2))
	eq(inventory:count("potion"), 1)
end)

Harness.test("remove deletes the key at zero rather than storing zero", function()
	local inventory = Inventory.new({ potion = 1 })
	truthy(inventory:remove("potion"))
	eq(inventory:count("potion"), 0)
	eq(inventory:snapshot().potion, nil)
end)

Harness.test("snapshot is a copy, not a reference", function()
	local inventory = Inventory.new({ potion = 1 })
	local snapshot = inventory:snapshot()
	snapshot.potion = 99
	eq(inventory:count("potion"), 1)
end)

Harness.test("restore drops junk instead of trusting the save file", function()
	local inventory = Inventory.new()
	inventory:restore({ potion = 2, ["bad"] = -1, [5] = 3 } :: any)
	eq(inventory:count("potion"), 2)
	eq(inventory:count("bad"), 0)
end)

-- Shop ----------------------------------------------------------------------

Harness.section("Shop")

local shop = Shop.new({
	{ id = "trail", price = 150, kind = "cosmetic" },
	{ id = "boost", price = 400, kind = "consumable" },
})

Harness.test("unknown item is refused", function()
	local ok, reason = shop:quote({ coins = 1000, owned = {} }, "nope")
	falsy(ok)
	eq(reason, "unknown_item")
end)

Harness.test("insufficient funds is refused before any deduction", function()
	local state = { coins = 100, owned = {} }
	local ok, reason = shop:quote(state, "trail")
	falsy(ok)
	eq(reason, "insufficient_funds")
	eq(state.coins, 100)
end)

Harness.test("an owned cosmetic cannot be bought twice", function()
	local ok, reason = shop:quote({ coins = 1000, owned = { trail = true } }, "trail")
	falsy(ok)
	eq(reason, "already_owned")
end)

Harness.test("a consumable can be bought repeatedly", function()
	local ok = shop:quote({ coins = 1000, owned = { boost = true } }, "boost")
	truthy(ok)
end)

Harness.test("an affordable purchase is approved and the price comes back", function()
	local ok, reason, item = shop:quote({ coins = 200, owned = {} }, "trail")
	truthy(ok)
	eq(reason, nil)
	eq(item and item.price, 150)
end)

-- DailyRewards --------------------------------------------------------------

Harness.section("DailyRewards")

local daily = DailyRewards.new(100, 25, 7)

Harness.test("first claim pays the base amount and starts a streak of 1", function()
	local state = {}
	local amount, streak, reason = daily:claim(state)
	eq(amount, 100)
	eq(streak, 1)
	eq(reason, nil)
	eq(state.streak, 1)
end)

Harness.test("a second claim on the same day pays nothing", function()
	local state = { lastDay = math.floor(os.time() / 86400), streak = 1 }
	local amount, _, reason = daily:claim(state)
	eq(amount, 0)
	eq(reason, "already_claimed_today")
end)

Harness.test("claiming on the next day extends the streak and adds the bonus", function()
	local today = math.floor(os.time() / 86400)
	local state = { lastDay = today - 1, streak = 2 }
	local amount, streak = daily:claim(state)
	eq(amount, 150)
	eq(streak, 3)
end)

Harness.test("a missed day resets the streak to 1", function()
	local today = math.floor(os.time() / 86400)
	local state = { lastDay = today - 3, streak = 5 }
	local amount, streak = daily:claim(state)
	eq(amount, 100)
	eq(streak, 1)
end)

Harness.test("the streak bonus caps at the configured maximum", function()
	local today = math.floor(os.time() / 86400)
	local state = { lastDay = today - 1, streak = 99 }
	local amount, streak = daily:claim(state)
	eq(streak, 7)
	eq(amount, 100 + 6 * 25)
end)

-- RateLimiter ---------------------------------------------------------------

Harness.section("RateLimiter")

Harness.test("allows the burst then refuses", function()
	local limiter = RateLimiter.new(5, 5)
	for index = 1, 5 do
		truthy(limiter:allow(1), ("call %d"):format(index))
	end
	falsy(limiter:allow(1), "sixth call")
end)

Harness.test("buckets are per user", function()
	local limiter = RateLimiter.new(1, 1)
	truthy(limiter:allow(1))
	falsy(limiter:allow(1))
	truthy(limiter:allow(2))
end)

Harness.test("tokens refill over time", function()
	local limiter = RateLimiter.new(1000, 1)
	truthy(limiter:allow(1))
	falsy(limiter:allow(1))
	-- 1000 tokens per second: even a 1 ms wait would refill, so yield briefly.
	local deadline = os.clock() + 0.02
	while os.clock() < deadline do
		-- busy wait; os.clock is CPU time on some platforms, keep it short
	end
	truthy(limiter:allow(1))
end)

Harness.test("forget drops the bucket", function()
	local limiter = RateLimiter.new(1, 1)
	truthy(limiter:allow(7))
	falsy(limiter:allow(7))
	limiter:forget(7)
	truthy(limiter:allow(7))
end)

Harness.test("a scope has its own budget", function()
	local limiter = RateLimiter.new(1, 1)
	truthy(limiter:allow(1, "buy"))
	falsy(limiter:allow(1, "buy"))
	truthy(limiter:allow(1, "claim"))
	falsy(limiter:allow(1, "claim"))
end)

Harness.test("forget clears every scope", function()
	local limiter = RateLimiter.new(1, 1)
	truthy(limiter:allow(1, "buy"))
	truthy(limiter:allow(1, "claim"))
	limiter:forget(1)
	truthy(limiter:allow(1, "buy"))
	truthy(limiter:allow(1, "claim"))
end)

return Harness.finish()
