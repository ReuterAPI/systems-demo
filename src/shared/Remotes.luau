--!strict
-- Remotes: created once on the server, looked up on the client.
-- Names are centralised so a typo is a compile-time miss, not a silent nil.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local function folder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "Remotes"
	created.Parent = ReplicatedStorage
	return created
end

local function make(name: string, class: string): Instance
	local root = folder()
	local existing = root:FindFirstChild(name)
	if existing then
		return existing
	end
	local created = Instance.new(class)
	created.Name = name
	created.Parent = root
	return created
end

function Remotes.get(name: string, class: string): Instance
	if RunService:IsServer() then
		return make(name, class)
	end
	local existing = folder():WaitForChild(name, 10)
	assert(existing, "remote missing: " .. name)
	return existing
end

function Remotes.event(name: string): RemoteEvent
	return Remotes.get(name, "RemoteEvent") :: RemoteEvent
end

function Remotes.func(name: string): RemoteFunction
	return Remotes.get(name, "RemoteFunction") :: RemoteFunction
end

return Remotes
