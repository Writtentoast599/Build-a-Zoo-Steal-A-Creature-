--!strict
-- Short, readable numbers and times for every screen.

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T" }

function Format.number(value: number): string
	local amount = math.max(0, value)
	if amount < 1000 then
		return tostring(math.floor(amount))
	end
	local tier = 1
	while amount >= 1000 and tier < #SUFFIXES do
		amount /= 1000
		tier += 1
	end
	-- Round down so a price never looks affordable too early.
	local shown = math.floor(amount * 10) / 10
	return string.format(if shown >= 100 then "%.0f%s" else "%.1f%s", shown, SUFFIXES[tier])
end

function Format.rate(value: number): string
	return if value < 100 then string.format("%.1f/s", value) else `{Format.number(value)}/s`
end

function Format.time(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	if whole >= 3600 then
		return string.format("%dh %02dm", whole // 3600, (whole % 3600) // 60)
	elseif whole >= 60 then
		return string.format("%d:%02d", whole // 60, whole % 60)
	end
	return `{whole}s`
end

function Format.percent(share: number): string
	return `{math.floor(share * 100 + 0.5)}%`
end

return Format
