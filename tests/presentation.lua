local Game = require("core.game")
local Equipment = require("engine.runtime.equipment")
local Input = require("input.love")
local Renderer = require("render.love")
local UI = require("render.ui")

local function drawScreens(capture)
	local game = Game:new(177)
	local p = game.player
	local function draw()
		love.graphics.clear()
		Renderer.draw(game:get_draw_data(), Input.focus(game))
		love.graphics.flushBatch()
		if capture then capture(Input.focus(game)) end
	end
	draw()
	game.messages:acknowledge()
	draw()
	for _, id in ipairs({"prayer_knot", "hollow_coin", "surveyors_knife", "ash_charm", "pilgrims_staff",
		"echo_talisman", "veil_hook", "wardens_blade", "rusted_machete"}) do
		Equipment.grant(p, id, 10, "Echo Chamber", "Echo Chamber Sentinel")
	end
	p.inventory.consumables = {bandage=12, ration=12}
	p.discovery_log = {{title="shrine_altar", text="Resolve fills you.", floor=1, region="Upper Veil"}}
	p.relics.forgotten_prayer = true
	p.stats.vitality = 5
	draw()
	game.explored[game.exit.y] = {[game.exit.x]=true}
	game:update("map")
	draw()
	game:update("close")
	for _, action in ipairs({"inventory","equipment","prepare","character"}) do
		game:update(action)
		game:update("down")
		draw()
		if action=="character" then
			game:update("details")
			game:update("down")
			draw()
			game:update("details")
			draw()
		end
		game:update("close")
	end
	game:start_event("arena_trial")
	if capture then
		local ids={}
		for _,defs in ipairs({require("engine.runtime.event_defs"),require("engine.runtime.expedition").defs}) do
			for id in pairs(defs) do ids[#ids+1]=id end
		end
		table.sort(ids)
		for _,id in ipairs(ids) do
			game.floor=3
			game:start_event(id)
			Renderer.draw(game:get_draw_data(),"event")
			capture(id)
		end
		game.floor=1
		game:start_event("arena_trial")
	end
	draw()
	game:update("confirm")
	game:update(nil)
	draw()
	game:update(nil, 1)
	game:update(nil, 0)
	local c = game.combat
	c.scout_observation = "The creature seems poised for violence. You notice disturbed stonework."
	for _, fact in pairs(p.knowledge[c.enemy.archetype].facts) do fact.discovered = true end
	c.insight_turns = 2
	c.scout_bonus = 4
	c.brace_active = true
	assert(not Renderer.prompts(game:get_draw_data()):find("Bandage"))
	draw()
	game:update("journal")
	for _ = 1, #require("systems.journal").tabs do
		draw()
		game:update("right")
	end
	game:update("close")
	game:update("pause")
	draw()
	game:update("resume")
	game.is_game_over = true
	draw()
	game.is_game_over,game.at_heart,game.completed=false,true,true
	game.floor,game.current_region=20,require("engine.runtime.regions").for_floor(20)
	draw()
end

local function stress()
	local game=Game:new(41)
	local p=game.player
	game.messages:acknowledge()
	game.floor=127
	game.current_region=require("engine.runtime.regions").for_floor(127)
	p.gold,p.veil_shards=1234567,45678
	p.stats.vitality,p.base_max_vitality=75,123
	p.inventory.consumables={bandage=999,ration=999,clarity=999,salt=999}
	game.wound_anomaly_active=true
	p.clarity,p.buff_doubled=true,true
	game.nearby_count=4
	game.nearby_poi={type="forgotten_shrine",poi={inspect="Stone",interaction={event_type="forgotten_shrine",action="Investigate"}}}
	for i=1,125 do
		p.discovery_log[i]={title="forgotten_shrine",text="The stone remembers.",floor=127,region="Beyond the Veil"}
	end
	for _,id in ipairs({"surveyors_knife","pilgrims_staff","veil_hook","wardens_blade","rusted_machete",
		"glass_rod","tuning_fork","echo_sickle","hollow_coin","prayer_knot","echo_talisman","ash_charm",
		"ember_ring","threaded_compass","pilgrim_bell","hearth_stone"}) do
		assert(Equipment.grant(p,id,127,"Beyond the Veil","Echo Chamber Sentinel"))
	end
	for _,name in ipairs({"Ash","Sight","Might","Discovery"}) do
		require("engine.runtime.rewards").blessing(p,"Blessing of "..name)
	end
	local function draw() Renderer.draw(game:get_draw_data(),Input.focus(game)) end
	draw()
	game:update("inventory")
	game:update("up")
	draw()
	game:update("equipment")
	game:update("up")
	draw()
	game:update("close")
	game:update("character")
	draw()
	game:update("close")
	game:update("journal")
	require("systems.journal").select(game,125)
	draw()
	game:update("close")
	game.floor=3
	game:start_event("outfitter")
	draw()
end

local function screenshots()
	local settings = require("core.settings")
	local options = require("render.options")
	local index = 0
	love.filesystem.createDirectory("screens")
	for _,scale in ipairs({100,200}) do
		settings.scale=scale
		local canvas=love.graphics.newCanvas(800,600)
		love.graphics.setCanvas(canvas)
		local function capture(name)
			index=index+1
			love.graphics.setCanvas()
			canvas:newImageData():encode("png",("screens/%02d-%s-%d.png"):format(index,name,scale))
			love.graphics.setCanvas(canvas)
		end
		UI.begin("title")
		require("render.pause").title(nil,false,false)
		UI.finish()
		capture("title")
		for _,page in ipairs({"settings","help","keys","seed"}) do
			options.open(page)
			options.draw()
			capture(page)
		end
		drawScreens(capture)
		love.graphics.setCanvas()
	end
	print(index.." screens: "..love.filesystem.getSaveDirectory().."/screens")
end

return function(test,capture)
	if capture then return screenshots() end
	test("title, checkpoint, continue, defeat and retry through LÖVE callbacks", function()
		assert(love.filesystem.getIdentity() == "ashveil-tests")
		local callbacks = {"load", "keypressed", "mousepressed", "wheelmoved","focus","update", "draw"}
		local old = {}
		for _, name in ipairs(callbacks) do old[name] = love[name] end
		local original = UI.label
		local labels = {}
		UI.label = function(text, ...)
			labels[#labels+1] = text
			original(text, ...)
		end
		local function screen(key, expected)
			labels = {}
			if key then love.keypressed(key, key, false) end
			love.update(0.016)
			love.draw()
			assert(table.concat(labels, "\n"):find(expected, 1, true), "missing " .. expected)
		end
		local ok, err = pcall(function()
			assert(loadfile("main.lua"))()
			love.load({})
			screen(nil, "Begin descent")
			local w,h=love.graphics.getDimensions()
			love.mousepressed(w/2+75,h-86,1)
			screen(nil,"Interface scale")
			screen("k", "Play bindings")
			screen("return", "Press a letter")
			screen("z", "Z    Up")
			screen("delete", "W    Up")
			screen("escape", "Settings")
			screen("escape", "Begin descent")
			screen("s", "Seeded descent")
			screen("1", "1_")
			screen("7", "17_")
			screen("return", "Welcome")
			screen("f1", "Field guide")
			screen("escape", "Welcome")
			screen("return", "Character")
			screen("c","Overview")
			screen("tab","Adopt")
			love.wheelmoved(0,-1)
			love.update(0.016)
			screen("right","Tomb ambush")
			screen("escape","Character")
			love.keypressed("right")
			love.focus(false)
			screen(nil,"Paused")
			screen("escape","Character")
			screen("escape", "Save checkpoint")
			screen("s", "Run saved")
			screen("q", "again")
			screen("q", "Continue")
			screen("return", "Run restored")
			screen("f3", "FPS")
			local g = Game:new(177)
			g.messages:acknowledge()
			g.player.stats.vitality = 1
			g.props, g.explored = {}, {}
			for x=1,3 do g.map[1][x]="." end
			g.player.x, g.player.y, g.exit = 1, 1, {x=3,y=1}
			g.enemies = {{x=2, y=1, hp=6, archetype="brute"}}
			assert(require("core.save").write(g))
			love.load({})
			screen("return", "Run restored")
			love.keypressed("right")
			love.update(0.016)
			love.update(2)
			for _ = 1, 20 do
				love.keypressed("s")
				love.update(0.016)
			end
			screen(nil, "You died in the Veil")
			screen(nil, "Last encounter")
			local records = require("core.history").entries()
			assert(#records<=20 and records[1].text:find("Seed 177 · fallen",1,true))
			screen("r", "Welcome")
			screen("return", "Character")
		end)
		UI.label = original
		for _, name in ipairs(callbacks) do love[name] = old[name] end
		love.filesystem.remove("run-a.sav")
		love.filesystem.remove("run-b.sav")
		love.filesystem.remove("chronicle.txt")
		assert(ok, err)
	end)
	test("viewport culling preserves visible tiles, depth and dynamic objects", function()
		local Queue = require("engine.render.queue")
		local Iso = require("engine.render.isometric")
		local s = Game:new():get_draw_data()
		for _, pos in ipairs({{1,1}, {40,40}, {80,1}, {80,80}, {1,80}}) do
			s.camera:center_on(pos[1],pos[2])
			for _, size in ipairs({{800,600}, {1366,768}, {2560,1080}}) do
				local w,h = unpack(size)
				local queue = Queue.build(s,w,h)
				local seen, depth = {}, 0
				for _, p in ipairs(queue) do
					assert(p.depth >= depth)
					depth = p.depth
					if p.type == "floor" or p.type == "wall" then seen[p.y*100+p.x] = true end
				end
				for y,row in ipairs(s.map) do
					for x in ipairs(row) do
						local sx, sy = Iso.to_screen(x-pos[1], y-pos[2])
						if math.abs(sx) <= w/2+32 and sy >= -h/3-32 and sy <= 2*h/3 then
							assert(seen[y*100+x], "culled visible terrain")
						end
					end
				end
			end
		end
		local cache = s.terrain
		s.enemies = {{x=1, y=79}}
		local found = false
		for _, entry in ipairs(Queue.build(s,2560,1080)) do
			if entry.type == "enemy" then found = true end
		end
		assert(found and cache == s.terrain)
	end)
	test("render populated screens at minimum, widescreen and ultrawide sizes", function()
		local label = UI.label
		local frame, boxes
		UI.label = function(text, x, y, width, color, size, align)
			local w, h = UI.dimensions()
			local font = UI.font(size)
			local glyphs = text:gsub("\n", "")
			assert(glyphs == "" or font:hasGlyphs(glyphs), "unsupported glyph in " .. text)
			local measured, lines = font:getWrap(text, width)
			if not UI.compact and (text:match("^%[") or text:match("^>  ") or text:match("^    ")) then
				assert(#lines <= 1, "wrapped action or list row: " .. text)
			end
			local clipped = love.graphics.getScissor()
			assert(x >= 0 and x+width <= w and (clipped or (y >= 0 and y+#lines*font:getHeight() <= h)),
				("outside %dx%d: %s"):format(w, h, text))
			if frame ~= UI.frame then frame,boxes = UI.frame,{} end
			if not clipped and measured>0 then
				local left = x+(align=="right" and width-measured or align=="center" and (width-measured)/2 or 0)
				local right,bottom = left+measured,y+#lines*font:getHeight()
				for _,box in ipairs(boxes) do
					assert(right<=box.left or box.right<=left or y>=box.bottom or box.top>=bottom,
						("collision %dx%d: %s / %s"):format(w,h,text,box.text))
				end
				boxes[#boxes+1]={left=left,right=right,top=y,bottom=bottom,text=text}
			end
			label(text, x, y, width, color, size, align)
		end
		local settings = require("core.settings")
		local options = require("render.options")
		local oldScale = settings.scale
		local ok, err = pcall(function()
			for _, size in ipairs({{800,600},{800,1200},{960,600},{1024,768},{1137,643},{1280,720},{1280,800},
				{1366,768},{1600,900},{1920,1080},{1920,1200},{2560,1080},{2560,1440},{3440,1440},{3840,2160}}) do
				assert(love.window.setMode(size[1], size[2]))
				for _, scale in ipairs({"Auto",125,150,175,200}) do
					settings.scale = scale
					drawScreens()
					stress()
					for _,page in ipairs({"settings","help","keys","seed"}) do
						options.open(page)
						options.draw()
					end
				end
			end
		end)
		options.page,settings.scale = nil,oldScale
		UI.label = label
		assert(ok, err)
	end)
end
