--!strict
-- Composable checks for untrusted values. A check returns true only for exactly what it allows.

export type Check = (value: any) -> boolean

local Schema = {}

function Schema.integer(minimum: number, maximum: number): Check
	return function(value: any): boolean
		return type(value) == "number"
			and value == value
			and value >= minimum
			and value <= maximum
			and value % 1 == 0
	end
end

function Schema.number(minimum: number, maximum: number): Check
	return function(value: any): boolean
		return type(value) == "number" and value == value and value >= minimum and value <= maximum
	end
end

function Schema.boolean(value: any): boolean
	return type(value) == "boolean"
end

function Schema.text(maxLength: number): Check
	return function(value: any): boolean
		return type(value) == "string" and #value > 0 and #value <= maxLength and utf8.len(value) ~= nil
	end
end

function Schema.keyOf(source: { [string]: any }): Check
	return function(value: any): boolean
		return type(value) == "string" and source[value] ~= nil
	end
end

function Schema.oneOf(options: { string }): Check
	return function(value: any): boolean
		return type(value) == "string" and table.find(options, value) ~= nil
	end
end

-- The table must hold every listed field and nothing else.
function Schema.shape(fields: { [string]: Check }): Check
	return function(value: any): boolean
		if type(value) ~= "table" then
			return false
		end
		for key in value do
			if type(key) ~= "string" or not fields[key] then
				return false
			end
		end
		for key, check in fields do
			if not check(value[key]) then
				return false
			end
		end
		return true
	end
end

return Schema
