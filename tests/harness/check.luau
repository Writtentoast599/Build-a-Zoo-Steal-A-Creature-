--!nocheck
-- A minimal test runner.

local Scheduler = require("./scheduler")

local Check = { passed = 0, failed = 0 }

function Check.test(name, run)
	Scheduler.errors = {}
	local started = os.clock()
	local ok, problem = xpcall(run, function(message)
		return `{message}\n{debug.traceback()}`
	end)
	if ok and #Scheduler.errors > 0 then
		ok, problem = false, `script error: {Scheduler.errors[1]}`
	end
	if ok then
		Check.passed += 1
	else
		Check.failed += 1
	end
	print(string.format("%s  %s (%.1fs)", if ok then "PASS" else "FAIL", name, os.clock() - started))
	if not ok then
		print(problem)
	end
end

function Check.equal(actual, expected, label)
	if actual ~= expected then
		error(`{label or "value"}: expected {expected}, got {actual}`, 2)
	end
end

function Check.clean(world)
	if #world.warnings > 0 then
		error(`warnings in the output: {world.warnings[1]}`, 2)
	end
end

function Check.finish()
	print(`\n{Check.passed} passed, {Check.failed} failed`)
	return Check.failed == 0
end

return Check
