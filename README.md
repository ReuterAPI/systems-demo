# systems-demo

[![ci](https://github.com/ReuterAPI/systems-demo/actions/workflows/ci.yml/badge.svg)](https://github.com/ReuterAPI/systems-demo/actions/workflows/ci.yml)

Inventory, shop and daily rewards for a Roblox game. Every decision is made on the server and every remote is rate limited.

## The rule

> The client sends an item id. Nothing else.

No prices, no quantities, no "I own this", no totals. The client runs on the player's machine, so the server re-derives everything from its own state and answers with `(ok, payload)`.

```luau
-- client
local ok, result = buy:InvokeServer("trail_blue")

-- server
if type(itemId) ~= "string" then return false, "bad_argument" end
local ok, reason, item = shop:quote(state, itemId)   -- price read server-side
if not ok then return false, reason end
```

## Layout

```
src/
  server/
    init.server.luau   wires the systems, owns the three remotes
    Inventory.luau     what a player owns. pure data, no APIs
    Shop.luau          validates a purchase against server-side prices
    DailyRewards.luau  streak logic on UTC day numbers
  shared/
    Remotes.luau       one place where remote names are created and looked up
    RateLimiter.luau   per-player token bucket
  client/
    init.client.luau   thin, just shows the call shape
tests/
  run.luau             game rules, tested without Roblox
```

```bash
foreman install
rojo serve
```

## Pure modules

`Inventory`, `Shop` and `DailyRewards` have no `game:GetService`, no remotes and no `task.wait`. Roblox APIs make a module untestable outside Studio, and those three are where the actual rules live.

```bash
luau tests/run.luau
# passed 21, failed 0
```

Covered:

- removing more than the player has; the key is deleted at zero instead of stored as `0`
- `snapshot` returns a copy, so callers can't mutate live state
- `restore` drops junk instead of trusting a save file
- cosmetic refused twice, consumable allowed repeatedly
- claim today, tomorrow, after a three-day gap, and past the streak cap
- token bucket refuses after the burst and refills afterwards

## Days, not timestamps

`DailyRewards` stores a UTC day number:

```luau
local today = math.floor(os.time() / 86400)
```

"Yesterday" is `last == today - 1`. No time zones, no DST, no edge case at 23:59 vs 00:01.

## Rate limiter

Every remote calls `limiter:allow(player.UserId)` before doing work. A modified client can call a remote in a loop; without this the server does the work every time.

```luau
local limiter = RateLimiter.new(10, 20)  -- 10/s sustained, 20 burst
```

## Not included

Persistence. That's [datastore-kit](https://github.com/ReuterAPI/datastore-kit). This repo stops at "the number changed correctly in memory".

## Known issue

One `RateLimiter` is shared by every remote, so spamming `rf_buy` also burns the budget for the daily reward. Per-remote buckets would fix it.

MIT.
