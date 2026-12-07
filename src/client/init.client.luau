--!strict
-- Client: deliberately thin. The interesting decisions in this repo are on the
-- server side of the boundary, so this file only demonstrates how to call it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local getState = Remotes.func("rf_getState")
local buy = Remotes.func("rf_buy")
local claim = Remotes.func("rf_claimDaily")

local ok, state = getState:InvokeServer()
if not ok then
	warn(("[client] could not load state: %s"):format(tostring(state)))
	return
end

local owned = 0
for _ in pairs(state.owned) do
	owned += 1
end
print(("[client] %s: %d coins, %d owned"):format(player.Name, state.coins, owned))

local function attemptBuy(itemId: string)
	local bought, result = buy:InvokeServer(itemId)
	if bought then
		print(("[client] bought %s, %d coins left"):format(itemId, result.coins))
	else
		print(("[client] buy failed: %s"):format(tostring(result)))
	end
end

local function attemptClaim()
	local claimed, result = claim:InvokeServer()
	if claimed then
		print(("[client] claimed %d coins, streak %d"):format(result.amount, result.streak))
	else
		print(("[client] claim failed: %s"):format(tostring(result)))
	end
end

attemptClaim()
attemptBuy("trail_blue")
