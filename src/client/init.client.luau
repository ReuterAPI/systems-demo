--!strict
-- Client: a small console-driven UI. The point of this repo is the server boundary,
-- not the interface, so the client stays deliberately thin.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local player = Players.LocalPlayer
local getState = Remotes.func("rf_getState")
local buy = Remotes.func("rf_buy")
local claim = Remotes.func("rf_claimDaily")

local state = getState:InvokeServer()
print(("[client] loaded: %d coins, %d owned"):format(
	state.coins, #(function()
		local keys = {}
		for id in pairs(state.owned) do
			table.insert(keys, id)
		end
		return keys
	end)()
))

-- Example call sites. Wire these to buttons and nothing else changes.
local function attemptBuy(itemId: string)
	local ok, result = buy:InvokeServer(itemId)
	if ok then
		print(("[client] bought %s, %d coins left"):format(itemId, result.coins))
	else
		print(("[client] buy failed: %s"):format(tostring(result)))
	end
end

local function attemptClaim()
	local ok, result = claim:InvokeServer()
	if ok then
		print(("[client] claimed %d coins, streak %d"):format(result.amount, result.streak))
	else
		print(("[client] claim failed: %s"):format(tostring(result)))
	end
end

attemptClaim()
attemptBuy("trail_blue")
