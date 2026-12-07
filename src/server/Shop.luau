--!strict
-- Shop: validates a purchase against server-side price data.
--
-- The client sends an item id and nothing else. Price, ownership and balance are
-- all read here, because anything the client sends is a suggestion.

local Shop = {}
Shop.__index = Shop

export type Item = { id: string, price: number, kind: string }

function Shop.new(catalogue: { Item })
	local self = setmetatable({}, Shop)
	self.items = {} :: { [string]: Item }
	for _, item in ipairs(catalogue) do
		self.items[item.id] = item
	end
	return self
end

function Shop:get(id: string): Item?
	return self.items[id]
end

-- Returns (ok, reason). No side effects: the caller applies the result, which keeps
-- currency and inventory in one transaction instead of two and a half.
function Shop:quote(player: any, id: string): (boolean, string?, Item?)
	local item = self.items[id]
	if not item then
		return false, "unknown_item", nil
	end
	if player.owned[id] and item.kind ~= "consumable" then
		return false, "already_owned", item
	end
	if player.coins < item.price then
		return false, "insufficient_funds", item
	end
	return true, nil, item
end

return Shop
