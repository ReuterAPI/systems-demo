--!strict
-- Inventory: the only thing that knows what a player owns.
-- Pure data operations, no remotes, no players, no waiting. That makes it the
-- easiest part of the game to test.

local Inventory = {}
Inventory.__index = Inventory

export type Entry = { id: string, count: number }

function Inventory.new(initial: { [string]: number }?)
	local self = setmetatable({}, Inventory)
	self.items = {} :: { [string]: number }
	for id, count in pairs(initial or {}) do
		if count > 0 then
			self.items[id] = count
		end
	end
	return self
end

function Inventory:count(id: string): number
	return self.items[id] or 0
end

function Inventory:has(id: string, amount: number?): boolean
	return self:count(id) >= (amount or 1)
end

-- Returns false when the player cannot afford the removal, so callers are forced
-- to handle the failure instead of assuming success.
function Inventory:remove(id: string, amount: number?): boolean
	local wanted = amount or 1
	if not self:has(id, wanted) then
		return false
	end
	local left = self:count(id) - wanted
	if left <= 0 then
		self.items[id] = nil
	else
		self.items[id] = left
	end
	return true
end

function Inventory:add(id: string, amount: number?)
	self.items[id] = self:count(id) + (amount or 1)
end

function Inventory:snapshot(): { [string]: number }
	local copy = {}
	for id, count in pairs(self.items) do
		copy[id] = count
	end
	return copy
end

function Inventory:restore(data: { [string]: number }?)
	self.items = {}
	for id, count in pairs(data or {}) do
		if type(id) == "string" and type(count) == "number" and count > 0 then
			self.items[id] = count
		end
	end
end

return Inventory
