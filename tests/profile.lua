local Game = require("core.game")
local Renderer = require("render.love")
local Queue = require("engine.render.queue")

local function profile(game, scene, before, name)
	local samples, draws, memory = {}, 0, 0
	collectgarbage("collect")
	for frame = 1, 140 do
		local start = love.timer.getTime()
		if before then before(frame) end
		love.graphics.clear()
		Renderer.draw(game:get_draw_data(), scene)
		love.graphics.flushBatch()
		local calls = love.graphics.getStats().drawcalls
		love.graphics.present()
		if frame > 20 then
			samples[#samples+1] = (love.timer.getTime()-start)*1000
			draws = draws + calls
			memory = memory + collectgarbage("count")
		end
	end
	table.sort(samples)
	print(("%-10s p50 %.2f ms  p95 %.2f ms  mean draw calls %.1f  mean Lua heap %.0f KiB"):format(
		name or scene, samples[60], samples[114], draws/#samples, memory/#samples))
end

return function()
	love.window.setMode(800,600,{vsync=0})
	love.math.setRandomSeed(17)
	local game = Game:new(17)
	game.messages:acknowledge()
	print("800x600, vsync off, seed 17, renderer:", love.graphics.getRendererInfo())
	print("Exploration queue entries:", #Queue.build(game:get_draw_data(), 800, 600))
	profile(game, "explore")
	local x,y=game.player.x,game.player.y
	profile(game,"explore",function(i) game.camera:center_on(x+i%8,y) end,"camera")
	game.camera:center_on(x,y)
	game.player.inventory.consumables.bandage=1
	game:update("inventory")
	profile(game,"inventory")
	game:update("close")
	game:update("map")
	profile(game,"journal",nil,"map")
	game:update("close")
	local Save=require("core.save")
	assert(love.filesystem.getIdentity()=="ashveil-tests")
	local now=love.timer.getTime()
	for _=1,10 do assert(Save.write(game)); assert(Save.load()) end
	print(("Checkpoint write + read: %.2f ms mean"):format((love.timer.getTime()-now)*100))
	love.filesystem.remove("run-a.sav")
	love.filesystem.remove("run-b.sav")
	game:start_combat(game.enemies[1])
	profile(game, "transition")
	game:update(nil, 1)
	game:update(nil, 0)
	profile(game, "combat")
end
