--!strict
-- A tiny typed event. connect returns a function that disconnects.

export type Signal<T...> = {
	connect: (handler: (T...) -> ()) -> () -> (),
	fire: (T...) -> (),
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local handlers: { (T...) -> () } = {}
	return {
		connect = function(handler: (T...) -> ()): () -> ()
			-- Copy on write, so a handler may disconnect while the signal is firing.
			handlers = table.clone(handlers)
			table.insert(handlers, handler)
			return function()
				local index = table.find(handlers, handler)
				if index then
					handlers = table.clone(handlers)
					table.remove(handlers, index)
				end
			end
		end,
		fire = function(...: T...)
			for _, handler in handlers do
				task.spawn(handler, ...)
			end
		end,
	}
end

return Signal
