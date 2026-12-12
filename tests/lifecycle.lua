local Game = require("core.game")
local Input = require("input.love")
local Equipment = require("engine.runtime.equipment")
local Relics = require("engine.runtime.relics")

return function(test)
	test("a later room echo recalls the earlier visit and responds to the vow",function()
		local g=Game:new(7)
		local room=g.room
		local detail=g.player.room_memories[room.type].text
		g.floor=10
		g.player.discovery_flags.echo_name=true
		room.visited,room.echo=false,true
		local Journal=require("systems.journal")
		Journal.reveal(g)
		Journal.reveal(g)
		assert(room.observation:find(detail,1,true) and room.observation:find("Ilen"))
		assert(#g.player.discovery_log==1)
	end)
	test("failed generation restores the host generator",function()
		local state=love.math.getRandomState()
		local ok=pcall(require("core.random").world,17,function()
			love.math.random()
			error("failed generation")
		end)
		assert(not ok and state==love.math.getRandomState())
	end)
	test("route preview uses surveyed terrain only and stops adjacent to solid finds",function()
		local g=Game:new(9)
		g.map,g.props,g.exit={{".",".",".","."}}, {}, {x=4,y=1}
		g.player.x,g.player.y=1,1
		g.explored={{true,nil,true,true}}
		g:update("map")
		g:update("route")
		assert(not g.journal.path)
		g.explored[1][2]=true
		g:update("up")
		assert(#g.journal.path==3 and g.journal.path[3].direction=="right")
		g:update("close")
		g.props={{x=3,y=1,type="altar",poi={state="active"}}}
		g:update("map")
		g:update("route")
		assert(not g.journal.path)
		g:update("down")
		assert(#g.journal.path==1 and g.progress.turns==0)
		g:update("pin")
		assert(g.pin.x==1 and g.journal.entries[g.journal.cursor].title=="pin")
		g:update("pin")
		assert(not g.pin)
	end)
	test("inventory uses supplies once, reports limits and preserves the world turn",function()
		local g=Game:new(33)
		g.messages:acknowledge()
		g.player.inventory.consumables.bandage=1
		local state=g.random_state
		for _,key in ipairs({"i","return"}) do Input.press(g,key); Input.update(g,0.1) end
		assert(g.inventory_state.note=="Already at full Vitality." and g.player.inventory.consumables.bandage==1)
		g.player.stats.vitality=9
		Input.press(g,"return")
		Input.update(g,0.1)
		assert(g.player.stats.vitality==10 and g.player.inventory.consumables.bandage==0)
		assert(g.inventory_state.note=="Bandage: +1 Vitality." and g.random_state==state and g.progress.turns==0)
	end)
	test("map lists only surveyed, unfinished finds and prioritizes discovered stairs", function()
		local g = Game:new(17)
		g.exit = {x=1,y=1}
		g.explored = {[2]={[2]=true,[3]=true,[4]=true}}
		g.props = {
			{x=2,y=2,type="mural",inspected=true,poi={state="active"}},
			{x=3,y=2,type="corpse",inspected=true,poi={state="active",interaction={event_type="corpse_loot"}}},
			{x=4,y=2,type="altar",poi={state="completed"}},
			{x=5,y=2,type="satchel",poi={state="active"}},
		}
		g:update("map")
		assert(#g.journal.entries == 1 and g.journal.entries[1].title == "corpse")
		g:update("close")
		g.explored[1] = {true}
		g:update("map")
		assert(g.journal.entries[1].title == "stairs")
		g:update("down")
		assert(g.journal.entries[g.journal.cursor].x == 3)
	end)
	test("floor 20 ends the standard descent before optional continuation", function()
		local g = Game:new(20)
		g.messages:acknowledge()
		g.floor, g.map, g.props, g.enemies = 20, {{".","."}}, {}, {}
		g.player.x, g.player.y, g.exit = 1, 1, {x=2,y=1}
		g:update("right")
		assert(Input.focus(g) == "summary" and g.completed and g.floor == 20)
		g:update("continue")
		g:update(nil, 2)
		assert(g.floor == 21 and g.current_region.name == "Beyond the Veil")
	end)
	test("interleaving runs and flavor rolls cannot perturb gameplay RNG", function()
		local a, b = Game:new(991), Game:new(991)
		for i = 1, 12 do
			a.flavor:random()
			a.rng.loot:random()
			a.rng.events:random()
			a.rng.combat:random()
			local step=i%2==1 and "right" or "left"
			a:update(step)
			love.math.random()
			b:update(step)
			assert(a.random_state == b.random_state)
			assert(a.rng.movement:getState()==b.rng.movement:getState())
			for i, e in ipairs(a.enemies) do
				local other = b.enemies[i]
				assert(e.archetype == other.archetype and e.x == other.x and e.y == other.y)
			end
		end
	end)
	test("save resumes simulation and a truncated newer slot falls back", function()
		local Save = require("core.save")
		assert(love.filesystem.getIdentity() == "ashveil-tests")
		for _, file in ipairs({"run-a.sav", "run-b.sav"}) do love.filesystem.remove(file) end
		local g = Game:new(371)
		g.messages:acknowledge()
		local charm = Equipment.grant(g.player, "ash_charm", 1, "Upper Veil", "Satchel")
		Equipment.equip(g.player, "charm", charm.instance_id)
		g.player.gold = 42
		g:update("right")
		for _, name in ipairs({"corpse", "hidden_cache"}) do
			table.insert(g.props, {x=g.player.x, y=g.player.y, type=name, walkable=true, poi={state="active"}})
		end
		g.nearby_poi = g.props[#g.props-1]
		g:update("cycle_poi")
		assert(Save.write(g))
		local restored = assert(Save.load())
		assert(restored.nearby_poi == restored.props[#restored.props] and restored.nearby_count >= 2)
		assert(restored.seed == 371 and restored.player.gold == 42)
		assert(Equipment.effective_max_vitality(restored.player) == 11)
		assert(restored.flavor:getState() == g.flavor:getState())
		g:update("left")
		restored:update("left")
		assert(g.random_state == restored.random_state)
		restored.player.gold = 99
		assert(Save.write(restored))
		assert(Save.load().player.gold == 99)
		assert(love.filesystem.write("run-b.sav", "ASH1truncated"))
		local fallback, damaged = Save.load()
		assert(damaged and fallback.player.gold == 42)
		local valid = assert(love.filesystem.read("run-a.sav"))
		local bytes = valid:sub(37):gsub("ash_charm","bad_charm")
		assert(love.filesystem.write("run-b.sav","ASH1"..love.data.hash("sha256",bytes)..bytes))
		fallback, damaged = Save.load()
		assert(damaged and fallback.player.gold == 42)
		local invalid=assert(Save.load())
		invalid.props[#invalid.props].poi.interaction={event_type="missing_event"}
		assert(not Save.write(invalid))
		assert(Save.load().player.gold==42)
		invalid.props[#invalid.props].poi.interaction=nil
		invalid.explored[1]="invalid row"
		assert(not Save.write(invalid))
		assert(Save.load().player.gold==42)
		assert(love.filesystem.write("run-b.sav","ASH2future"))
		assert(not Save.write(g) and love.filesystem.read("run-b.sav") == "ASH2future")
		love.filesystem.remove("run-b.sav")
		assert(love.filesystem.write("run-a.sav", "ASH1truncated"))
		fallback, damaged = Save.load()
		assert(damaged and not fallback)
		love.filesystem.remove("run-a.sav")
		love.filesystem.remove("run-b.sav")
	end)
	test("journal hides unearned facts and restores the underlying turn", function()
		local g = Game:new()
		local Knowledge = require("systems.knowledge")
		g.messages:acknowledge()
		g:update("map")
		assert(g.journal.tab == 5 and g.explored[g.player.y][g.player.x])
		g:update("right")
		assert(g.journal.tab==5 and #g.journal.tabs==1)
		g:update("close")
		g:start_combat(g.enemies[1])
		g:update(nil, 1)
		g:update(nil, 0)
		local intent = g.combat.enemy_intent
		local arch = g.combat.enemy.archetype
		local key = Knowledge.undiscovered_facts(g.player, arch)[1]
		local text = Knowledge.fact_text(arch, key)
		g:update("journal")
		assert(g.journal.tab==2)
		assert(#g.journal.entries == 1 and not g.journal.entries[1].text:find(text, 1, true))
		g:update("close")
		assert(g.combat.enemy_intent == intent and Input.focus(g) == "combat")
	end)
	test("runs own their announcements, equipment IDs, and presentation state", function()
		local a, b = Game:new(), Game:new()
		assert(a:get_draw_data() ~= b:get_draw_data())
		assert(a.messages ~= b.messages)
		a.messages:acknowledge()
		assert(not a.messages:has_active() and b.messages:has_active())
		Relics.grant(a.player, "forgotten_prayer")
		assert(#a.messages.queue == 1 and #b.messages.queue == 1)
		assert(Equipment.grant(a.player, "ash_charm").instance_id == 1)
		assert(Equipment.grant(b.player, "ash_charm").instance_id == 1)
	end)
	test("a reward cannot strand a narrative or dismiss preparation", function()
		local g = Game:new()
		Equipment.grant(g.player,"ash_charm")
		g:update("prepare")
		g.messages:push_passive("Reward")
		g.messages:push("Descent")
		Input.press(g, "return")
		Input.press(g, "return")
		Input.update(g, 0.016)
		assert(g.messages:current().text == "Descent")
		Input.press(g, "click")
		Input.update(g, 0.016)
		assert(Input.focus(g) == "preparation" and g.messages:current().text == "Reward")
		Input.press(g, "escape")
		Input.update(g, 0.016)
		Input.update(g, 4)
		assert(not g.messages:current() and Input.focus(g) == "explore")
	end)
	test("loadout preview changes nothing until confirmed and cancels cleanly", function()
		local g = Game:new()
		local p = g.player
		local charm = Equipment.grant(p, "ash_charm")
		local blade = Equipment.grant(p, "wardens_blade")
		g.messages:acknowledge()
		for _, key in ipairs({"escape", "space"}) do
			for _, k in ipairs({"p", "right", "down", "right", "down", "right"}) do
				Input.press(g, k)
				Input.update(g, 0.016)
			end
			assert(g.preparation.weapon == blade.instance_id and g.preparation.charm == charm.instance_id)
			assert(p.stance == "guarded" and not p.equipment.weapon and not p.equipment.charm)
			Input.press(g, key)
			Input.update(g, 0.016)
			assert(not g.preparation and Input.focus(g) == "explore")
		end
		assert(p.stance == "aggressive" and p.equipment.weapon == blade.instance_id)
		assert(p.equipment.charm == charm.instance_id and Equipment.effective_max_vitality(p) == 11)
		g:start_combat(g.enemies[1])
		g:update(nil, 1)
		local c = g.combat
		assert(c.tell and c.enemy_intent, "first combat frame needs a tell")
		c.enemy_intent, c.enemy_hp = "attack", 10
		g:update("attack")
		assert(c.enemy_hp == 10 - p.stats.strength - 1 and p.stats.vitality == 8)
	end)
	test("movement is ordered and a queued key cannot enter another screen", function()
		local g = Game:new()
		g.messages:acknowledge()
		g.map, g.enemies, g.props = {{".", ".", "."}}, {}, {}
		g.player.x, g.player.y = 1, 1
		Input.press(g, "right")
		Input.press(g, "left")
		Input.update(g, 0.016)
		assert(g.player.x == 2)
		Input.update(g, 0.016)
		assert(g.player.x == 1)
		Input.press(g, "c")
		Input.press(g, "escape")
		Input.update(g, 0.016)
		Input.update(g, 0.016)
		assert(Input.focus(g) == "character")
	end)
	test("player pages unlock from finds and switch as siblings without spending a step",function()
		local g=Game:new(55)
		g.messages:acknowledge()
		local function key(k,focus)
			Input.press(g,k)
			Input.update(g,0.016)
			assert(Input.focus(g)==focus,k)
		end
		for _,k in ipairs({"i","g","p","j","."}) do key(k,"explore") end
		local prompts=require("render.love").prompts(g:get_draw_data())
		assert(not prompts:find("Inventory") and not prompts:find("Equipment") and not prompts:find("Wait"))
		key("c","character")
		key("g","character")
		key("tab","character")
		key("down","character")
		key("return","character")
		assert(g.player.stance=="aggressive")
		g.player.inventory.consumables.ration=1
		key("i","inventory")
		local charm=Equipment.grant(g.player,"ash_charm")
		key("g","equipment")
		key("e","equipment")
		assert(g.player.equipment.charm==charm.instance_id)
		key("c","character")
		key("escape","explore")
		assert(g.progress.turns==0)
	end)
end
