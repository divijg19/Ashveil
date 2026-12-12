local Game = require("core.game")
local Input = require("input.love")
local Movement = require("systems.movement")
local Save = require("core.save")

-- Find a route independently, then play it through the normal input path.
local function route(game)
	local probe = {map=game.map, props=game.props}
	local queue = {{x=game.player.x, y=game.player.y}}
	local seen, i = {}, 1
	while queue[i] do
		local p = queue[i]
		if p.x == game.exit.x and p.y == game.exit.y then
			local path = {}
			while p.parent do
				table.insert(path, p.direction)
				p = p.parent
			end
			return path
		end
		probe.player = p
		for _, dir in ipairs({"up","down","left","right"}) do
			local x,y = Movement.player(probe, dir)
			if x and not seen[y*100+x] then
				seen[y*100+x] = true
				queue[#queue+1] = {x=x,y=y,parent=p,direction=dir}
			end
		end
		i = i + 1
	end
	error("no route on floor " .. game.floor)
end

return function(test)
	test("mixed descent collects supplies, learns, wins fights and replays every decision", function()
		local g = Game:new(177)
		local path,actions = {},{}
		local function step(key)
			actions[#actions+1] = key or false
			if key then Input.press(g,key) end
			Input.update(g,2)
		end
		for _=1,12000 do
			local focus=Input.focus(g)
			if focus=="summary" then break end
			if focus=="explore" then
				local target=g.nearby_poi
				local supplies=g.player.inventory.consumables
				if target and (target.type=="waystation" or target.type=="corpse" or target.type=="outfitter") then
					step("e")
				elseif g.player.stats.vitality<=8 and (supplies.bandage or 0)>0 then step("1")
				elseif g.player.stats.vitality<=9 and (supplies.ration or 0)>0 then step("2")
				else
					if #path==0 then path=route(g) end
					local x,y=g.player.x,g.player.y
					step(path[#path])
					if x~=g.player.x or y~=g.player.y then table.remove(path) end
				end
			elseif focus=="combat" then
				if g.player.stats.vitality<=2 then step("f")
				elseif g.progress.scouts==0 then step("s")
				else step("a") end
			elseif focus=="event" then
				if g.event.done then step(nil) else step("return") end
			elseif focus=="preparation" or focus=="message" then step("return")
			else step(nil) end
		end
		local p=g.progress
		print(("Mixed route: floor %d, %d victories, %d retreats, %d discoveries, %d inputs/frames"):format(
			g.floor,p.victories,p.retreats,#g.player.discovery_log,#actions))
		assert(g.at_heart and p.victories>0 and p.scouts>0 and #g.player.discovery_log>0)
		local replay=Game:new(g.seed)
		for _,key in ipairs(actions) do
			if key then Input.press(replay,key) end
			Input.update(replay,2)
		end
		assert(replay.at_heart and replay.random_state==g.random_state and replay.player.gold==g.player.gold)
		assert(replay.progress.turns==p.turns and replay.progress.victories==p.victories)
		for key,rng in pairs(g.rng) do assert(replay.rng[key]:getState()==rng:getState(),key) end
	end)
	test("keyboard descent from spawn to Heart Below with moving enemies", function()
		local g = Game:new(177)
		local resumed
		local path, steps, fights, preps = {}, 0, 0, 0
		for _ = 1, 12000 do
			local focus = Input.focus(g)
			assert(not g:get_enemy_at(g.exit.x, g.exit.y), "enemy on stairs, floor " .. g.floor)
			if not resumed and g.floor == 10 and focus == "explore" then
				assert(love.filesystem.getIdentity() == "ashveil-tests")
				assert(Save.write(g))
				resumed = assert(Save.load())
				love.filesystem.remove("run-a.sav")
				love.filesystem.remove("run-b.sav")
			end
			if focus == "summary" then break end
			local key
			if focus == "explore" then
				if #path == 0 then path = route(g) end
				key = path[#path]
			elseif focus == "combat" then
				key = "f"
				fights = fights + 1
			elseif focus == "preparation" then
				key, preps = "return", preps+1
			elseif focus == "message" then
				key = "space"
			else
				assert(focus == "transition", focus)
			end
			local x,y = g.player.x,g.player.y
			if key then Input.press(g, key) end
			Input.update(g, 2)
			if resumed then
				if key then Input.press(resumed, key) end
				Input.update(resumed, 2)
				assert(Input.focus(resumed) == Input.focus(g) and resumed.floor == g.floor
					and resumed.player.x == g.player.x and resumed.player.y == g.player.y
					and resumed.random_state == g.random_state and resumed.flavor:getState() == g.flavor:getState(),
					"restored route diverged on floor " .. g.floor)
			end
			if focus == "explore" and (x ~= g.player.x or y ~= g.player.y) then
				table.remove(path)
				steps = steps+1
			end
		end
		print(("Seed %d: floor %d, %d moves, %d encounters, %d preparations"):format(
			g.seed, g.floor, steps, fights, preps))
		assert(g.completed and g.at_heart and g.floor == 20 and fights > 0 and preps == 0)
		assert(resumed.at_heart and #resumed.combat_log == fights)
		for key,rng in pairs(g.rng) do assert(resumed.rng[key]:getState()==rng:getState(),key) end
	end)
end
