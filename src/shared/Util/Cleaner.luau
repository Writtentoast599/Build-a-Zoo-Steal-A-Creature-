--!strict
-- Collects connections, instances and functions, then releases them together.

export type Cleaner = {
	add: <T>(item: T) -> T,
	clean: () -> (),
}

local Cleaner = {}

local function release(item: any)
	local kind = typeof(item)
	if kind == "RBXScriptConnection" then
		item:Disconnect()
	elseif kind == "Instance" then
		item:Destroy()
	elseif kind == "function" then
		item()
	elseif kind == "thread" then
		if coroutine.status(item) ~= "dead" and item ~= coroutine.running() then
			task.cancel(item)
		end
	end
end

function Cleaner.new(): Cleaner
	local items: { any } = {}
	return {
		add = function<T>(item: T): T
			table.insert(items, item)
			return item
		end,
		clean = function()
			local pending = items
			items = {}
			for index = #pending, 1, -1 do
				release(pending[index])
			end
		end,
	}
end

return Cleaner
