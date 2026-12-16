--!strict
-- Server: wires the systems together and exposes exactly three remote calls.
--
-- Rule for this file: every remote validates its own arguments, rate-limits, and
-- answers with (ok, payloadOrReason). The client never gets to make the server
-- assume anything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RateLimiter = require(ReplicatedStorage.Shared.RateLimiter)

local Inventory = require(script.Inventory)
local Shop = require(script.Shop)
local DailyRewards = require(script.DailyRewards)

local CATALOGUE = {
	{ id = "trail_blue", price = 150, kind = "cosmetic" },
	{ id = "trail_red", price = 150, kind = "cosmetic" },
	{ id = "speed_boost", price = 400, kind = "consumable" },
}

local STATE = {
	template = function()
		return {
			coins = 250,
			owned = {} :: { [string]: boolean },
			inventory = {} :: { [string]: number },
			daily = { lastDay = 0, streak = 0 },
		}
	end,
}

local shop = Shop.new(CATALOGUE)
local daily = DailyRewards.new(100, 25, 7)
local limiter = RateLimiter.new(10, 20)

local sessions: { [Player]: any } = {}

local function guard(player: Player, action: string): boolean
	if not limiter:allow(player.UserId, action) then
		warn(("[server] dropped %s from %s: rate limited"):format(action, player.Name))
		return false
	end
	return true
end

local getState = Remotes.func("rf_getState")
getState.OnServerInvoke = function(player: Player)
	local state = sessions[player]
	if not state then
		return false, "no_session"
	end
	return true,
		{
			coins = state.coins,
			owned = state.owned,
			inventory = state.inventory:snapshot(),
			daily = state.daily,
		}
end

local buy = Remotes.func("rf_buy")
buy.OnServerInvoke = function(player: Player, itemId: any)
	if not guard(player, "buy") then
		return false, "rate_limited"
	end
	if type(itemId) ~= "string" then
		return false, "bad_argument"
	end

	local state = sessions[player]
	if not state then
		return false, "no_session"
	end

	local ok, reason, item = shop:quote(state, itemId)
	if not ok or not item then
		return false, reason
	end

	-- single transaction: deduct then apply
	state.coins -= item.price
	if item.kind == "consumable" then
		state.inventory:add(item.id, 1)
	else
		state.owned[item.id] = true
	end

	return true, { coins = state.coins, owned = state.owned, item = item.id }
end

local claim = Remotes.func("rf_claimDaily")
claim.OnServerInvoke = function(player: Player)
	if not guard(player, "claim") then
		return false, "rate_limited"
	end

	local state = sessions[player]
	if not state then
		return false, "no_session"
	end

	local amount, streak, reason = daily:claim(state.daily)
	if amount <= 0 then
		return false, reason
	end

	state.coins += amount
	return true, { amount = amount, streak = streak, coins = state.coins }
end

Players.PlayerAdded:Connect(function(player: Player)
	local state = STATE.template()
	state.inventory = Inventory.new(state.inventory)
	sessions[player] = state
	print(("[server] %s joined with %d coins"):format(player.Name, state.coins))
end)

Players.PlayerRemoving:Connect(function(player: Player)
	-- persistence is deliberately out of scope here; datastore-kit is the sibling repo
	sessions[player] = nil
	limiter:forget(player.UserId)
end)

print("[server] systems-demo ready")
