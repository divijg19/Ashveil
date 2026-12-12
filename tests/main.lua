-- Run with `love tests` from the repository root, using LÖVE's actual RNG.
package.path = "./?.lua;" .. package.path

function love.errorhandler(message)
	io.stderr:write(debug.traceback(message, 2), "\n")
	os.exit(1)
end

function love.load(args)
	if args[1]=="--balance" then
		require("tests.balance")()
		love.event.quit()
		return
	end
	if args[1]=="--screens" then
		require("tests.presentation")(nil,true)
		love.event.quit()
		return
	end
	if args[1] == "--profile" then
		require("tests.profile")()
		love.event.quit()
		return
	end
	local failed, passed = 0, 0
	local function test(name, run)
		love.math.setRandomSeed(17)
		local ok, err = pcall(run)
		if ok then
			passed = passed + 1
			print("PASS " .. name)
		else
			failed = failed + 1
			print("FAIL " .. name .. ": " .. tostring(err))
		end
	end
	require("tests.generation")(test)
	require("tests.gameplay")(test)
	require("tests.events")(test)
	require("tests.lifecycle")(test)
	require("tests.descent")(test)
	require("tests.presentation")(test)
	print(("%d passed, %d failed"):format(passed, failed))
	love.event.quit(failed == 0 and 0 or 1)
end
