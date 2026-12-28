--!strict
-- Thin wrapper over DataStoreService. In Studio without API access it falls back
-- to memory, so the game always runs; live servers always use the real stores.

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Logger = require(game:GetService("ReplicatedStorage").Shared.Util.Logger)

export type Transform = (old: any) -> any?
export type Store = {
	-- Runs the transform atomically. Returning nil from it cancels the write.
	update: (key: string, transform: Transform) -> any,
}
export type Board = {
	set: (key: string, value: number) -> (),
	top: (count: number) -> { { key: string, value: number } },
}

local Storage = {}

local log = Logger.new("Storage")
local persistent: boolean? = nil

function Storage.isPersistent(): boolean
	if persistent == nil then
		if RunService:IsStudio() then
			persistent = pcall(function()
				DataStoreService:GetDataStore("StudioProbe"):GetAsync("probe")
			end)
			if not persistent then
				log.info("Studio has no data store access. Progress lasts until you press Stop.")
			end
		else
			persistent = true
		end
	end
	return persistent :: boolean
end

function Storage.memoryStore(): Store
	local values: { [string]: any } = {}
	return {
		update = function(key: string, transform: Transform): any
			local result = transform(values[key])
			if result ~= nil then
				values[key] = result
			end
			return result
		end,
	}
end

local function memoryBoard(): Board
	local values: { [string]: number } = {}
	return {
		set = function(key: string, value: number)
			values[key] = value
		end,
		top = function(count: number)
			local rows: { { key: string, value: number } } = {}
			for key, value in values do
				table.insert(rows, { key = key, value = value })
			end
			table.sort(rows, function(a: { value: number }, b: { value: number })
				return a.value > b.value
			end)
			return table.move(rows, 1, math.min(count, #rows), 1, {})
		end,
	}
end

function Storage.store(name: string): Store
	if not Storage.isPersistent() then
		return Storage.memoryStore()
	end
	local store = DataStoreService:GetDataStore(name)
	return {
		update = function(key: string, transform: Transform): any
			return (store:UpdateAsync(key, transform :: any))
		end,
	}
end

function Storage.board(name: string): Board
	if not Storage.isPersistent() then
		return memoryBoard()
	end
	local store = DataStoreService:GetOrderedDataStore(name)
	return {
		set = function(key: string, value: number)
			store:SetAsync(key, math.floor(value))
		end,
		top = function(count: number)
			local rows = {}
			for _, entry in (store:GetSortedAsync(false, count) :: any):GetCurrentPage() do
				table.insert(rows, { key = entry.key, value = entry.value })
			end
			return rows
		end,
	}
end

return Storage
