--!nocheck
-- A virtual clock with Roblox-like task functions. Ten minutes of play run in seconds.

local Scheduler = {}

local heap = {}
local sequence = 0
local now = 0

Scheduler.errors = {}
Scheduler.peerOf = setmetatable({}, { __mode = "k" })
Scheduler.cancelled = setmetatable({}, { __mode = "k" })

local function before(a, b)
	return a.at < b.at or (a.at == b.at and a.seq < b.seq)
end

local function push(item)
	table.insert(heap, item)
	local index = #heap
	while index > 1 do
		local parent = index // 2
		if not before(heap[index], heap[parent]) then
			break
		end
		heap[index], heap[parent] = heap[parent], heap[index]
		index = parent
	end
end

local function pop()
	local top = heap[1]
	local last = table.remove(heap)
	if #heap > 0 then
		heap[1] = last
		local index = 1
		while true do
			local child = index * 2
			if child > #heap then
				break
			end
			if child < #heap and before(heap[child + 1], heap[child]) then
				child += 1
			end
			if not before(heap[child], heap[index]) then
				break
			end
			heap[index], heap[child] = heap[child], heap[index]
			index = child
		end
	end
	return top
end

function Scheduler.now()
	return now
end

function Scheduler.pending()
	return #heap
end

function Scheduler.peer()
	return Scheduler.peerOf[coroutine.running()]
end

function Scheduler.resume(thread, ...)
	if Scheduler.cancelled[thread] or coroutine.status(thread) == "dead" then
		return
	end
	local ok, problem = coroutine.resume(thread, ...)
	if not ok then
		table.insert(Scheduler.errors, `{problem}\n{debug.traceback(thread)}`)
	end
end

function Scheduler.runAs(peer, callback, ...)
	local thread = if type(callback) == "thread" then callback else coroutine.create(callback)
	if type(callback) ~= "thread" then
		Scheduler.peerOf[thread] = peer
	end
	Scheduler.resume(thread, ...)
	return thread
end

local function later(seconds, thread, ...)
	sequence += 1
	push({ at = now + math.max(0, seconds), seq = sequence, thread = thread, args = table.pack(...) })
end

local task = {}
Scheduler.task = task

function task.spawn(callback, ...)
	return Scheduler.runAs(Scheduler.peer(), callback, ...)
end

function task.delay(seconds, callback, ...)
	local thread = if type(callback) == "thread" then callback else coroutine.create(callback)
	if type(callback) ~= "thread" then
		Scheduler.peerOf[thread] = Scheduler.peer()
	end
	later(seconds or 0, thread, ...)
	return thread
end

function task.defer(callback, ...)
	return task.delay(0, callback, ...)
end

function task.wait(seconds)
	local started = now
	-- Real waits never return sooner than the next frame.
	later(math.max(seconds or 0, 1 / 60), coroutine.running())
	coroutine.yield()
	return now - started
end

function task.cancel(thread)
	Scheduler.cancelled[thread] = true
end

-- Runs everything due within the next stretch of time.
function Scheduler.advance(seconds)
	local target = now + seconds
	while heap[1] and heap[1].at <= target do
		local item = pop()
		now = math.max(now, item.at)
		Scheduler.resume(item.thread, table.unpack(item.args, 1, item.args.n))
	end
	now = target
end

return Scheduler
