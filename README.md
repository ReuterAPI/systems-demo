# systems-demo

[![ci](https://github.com/ReuterAPI/systems-demo/actions/workflows/ci.yml/badge.svg)](https://github.com/ReuterAPI/systems-demo/actions/workflows/ci.yml)

Inventory, shop and daily rewards, with every decision made on the server and every
remote rate limited. Small enough to read in one sitting, structured the way a live
game is actually structured.

## The rule this repo is built around

> The client sends an item id. Nothing else.

No prices, no quantities, no "I own this", no totals. Everything the client says is a
suggestion from an attacker's machine, so the server re-derives all of it from its own
state and answers with `(ok, payload)`.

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
    init.client.luau   thin. demonstrates the call shape and nothing more
tests/
  run.luau             the game rules, tested without Roblox
```

```bash
foreman install
rojo serve
```

## Why these three modules are pure

`Inventory`, `Shop` and `DailyRewards` contain no `game:GetService`, no remotes and no
`task.wait`. That is deliberate: the parts of a game that have rules are the parts that
should be testable, and Roblox APIs make a module untestable outside Studio.

```bash
luau tests/run.luau
# passed 21, failed 0
```

The suite covers the cases that actually break games:

- removing more than the player has, and the key being deleted at zero rather than stored as `0`
- `snapshot` returning a copy, so a caller cannot mutate live state by accident
- `restore` dropping junk instead of trusting a save file
- a cosmetic being refused twice, a consumable being allowed repeatedly
- a claim on the same day, the next day, after a three-day gap, and past the streak cap
- a token bucket refusing after the burst and refilling afterwards

## Time is not a timestamp

`DailyRewards` stores a UTC **day number**, not a timestamp:

```luau
local today = math.floor(os.time() / 86400)
```

"Yesterday" becomes `last == today - 1`. No time zones, no DST, no reasoning about
whether 23:59 and 00:01 are the same claim.

## The rate limiter

Every remote calls `limiter:allow(player.UserId)` before doing work. A modified client
can call a remote in a loop; without this, the server does the work every time.

```luau
local limiter = RateLimiter.new(10, 20)  -- 10/s sustained, 20 burst
```

## Not included, on purpose

Persistence. Saving is `datastore-kit`'s job — see that repo for session locking,
retries and migrations. This one stops at "the number changed correctly in memory".

## Licence

MIT.
