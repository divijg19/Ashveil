local Game = require("core.game")
local Events = require("engine.runtime.events")
local Relics = require("engine.runtime.relics")
local Encounter = require("engine.runtime.encounter")
local Artifacts = require("engine.runtime.artifacts")
local Regions = require("engine.runtime.regions")

return function(test)
	test("all authored landing choices are reversible before commitment and settle at most once",function()
		for id,def in pairs(require("engine.runtime.expedition").defs) do
			local g=Game:new(9)
			g.floor=3
			g.player.gold,g.player.veil_shards=20,10
			local ev=Events.start(id,nil,g.flavor,g)
			assert(ev.options[def.cancel_index]=="Leave",id)
			Events.resolve(g,ev,ev.cancel_index)
			assert(ev.cancelled and #g.player.discovery_log==0,id)
			for choice=1,#ev.options-1 do
				local event=Events.start(id,nil,g.flavor,g)
				local before=#g.player.discovery_log
				Events.resolve(g,event,choice)
				if event.done then
					local gold,shards=g.player.gold,g.player.veil_shards
					Events.resolve(g,event,choice)
					assert(#g.player.discovery_log==before+1 and gold==g.player.gold and shards==g.player.veil_shards,id)
				else
					assert(event.result.retry and #g.player.discovery_log==before,id)
					Events.resolve(g,event,event.cancel_index)
					assert(event.cancelled,id)
				end
			end
		end
	end)
	test("landing choices link the Threshold, bell, river and Heart without locking the exit", function()
		local g=Game:new(16)
		local function choose(id,c)
			local ev=Events.start(id,nil,g.flavor,g)
			Events.resolve(g,ev,c)
			return ev
		end
		assert(not choose("heart_choice",2).done)
		assert(not choose("waystation",2).done and g.player.gold==0)
		assert(choose("pilgrim_note",1).done)
		assert(choose("pilgrim_rest",1).done and g.player.discovery_flags.pilgrim_found)
		assert(choose("threshold_vow",1).done)
		assert(choose("echo_record",1).done and g.player.veil_shards==2)
		g.wound_anomaly_active=true
		assert(choose("wound_font",1).done and not g.wound_anomaly_active and g.player.veil_shards==0)
		assert(choose("keeper_bell",1).done and choose("last_watch",2).done)
		assert(choose("heart_choice",3).done and g.player.discovery_flags.ending=="release")
		g.floor=7
		g.player.gold=5
		assert(choose("outfitter",2).done and g.player.gold==0)
		assert(not choose("outfitter",2).done)
		assert(choose("resonator",2).done and g.player.veil_shards==1)
	end)
	test("small gold awards accumulate coin fractions without rounding each award away",function()
		local g=Game:new(7)
		local p=g.player
		p.equipment_mods.gold_mult=0.1
		for _=1,10 do require("engine.runtime.rewards").gold(p,1) end
		assert(p.gold==11)
	end)
	test("each event supports backing out and each first choice settles exactly once", function()
		local types = {
			"shrine_altar", "shrine_seal", "crypt_sarcophagus", "crypt_tomb", "arena_challenge",
			"arena_trial", "ruin_debris", "ruin_statue", "hall_brazier", "shrine_reliquary",
			"hidden_passage", "side_door", "fallen_explorer", "torn_satchel", "pilgrim_pack",
			"hidden_cache", "forgotten_shrine", "watcher_remains", "charred_remains",
			"hidden_cache_scout", "corpse_loot",
		}
		for _, id in ipairs(types) do
			local g = Game:new(411)
			local function start()
				return assert(Events.start(id,{poi={scout_tier="insight"}, loot={gold=5}},g.flavor))
			end
			local ev = start()
			Events.resolve(g, ev, ev.cancel_index)
			assert(ev.cancelled and #g.player.discovery_log == 0 and g.player.gold == 0, id)
			for _ = 1, 16 do
				ev = start()
				local before = #g.player.discovery_log
				for _ = 1, 8 do
					if ev.done then break end
					Events.resolve(g, ev, 1)
				end
				assert(ev.done, id)
				local gold = g.player.gold
				Events.resolve(g, ev, 1)
				assert(gold == g.player.gold and #g.player.discovery_log == before+1, id)
			end
		end
	end)
	test("shrine puzzle never treats Escape as a symbol or reward", function()
		local g = Game:new(171)
		for _ = 1, 100 do
			g:start_event("shrine_seal")
			g:update("confirm")
			if g.event.trial then break end
		end
		local ev = g.event
		assert(ev.trial)
		local font = require("render.ui").font()
		assert(font:hasGlyphs(ev.message))
		g:update("cancel")
		assert(ev.trial.mode == "observe")
		g:update("confirm")
		for _, label in ipairs(ev.options) do assert(font:hasGlyphs(label), label) end
		for step, answer in ipairs(ev.trial.sequence) do
			g:update("cancel")
			assert(ev.trial.step == step)
			for _ = 2, answer do g:update("down") end
			g:update("confirm")
		end
		local before = g.player.stats.resolve
		g:update("cancel")
		assert(not ev.done and g.player.stats.resolve == before)
		g:update("down")
		g:update("confirm")
		assert(ev.done and g.player.stats.resolve == before+1)
	end)
	test("Forgotten Prayer doubles blessings once and resolves at the lower tomb", function()
		local g = Game:new()
		local p = g.player
		assert(Relics.grant(p,"forgotten_prayer"))
		assert(not Relics.grant(p,"forgotten_prayer"))
		g:start_event("shrine_altar")
		g:update("confirm")
		assert(p.discovery_flags.prayer_hint_received and p.stats.resolve == 3 and #p.blessings == 1)
		g.floor, g.current_region = 11, Regions.for_floor(11)
		g:start_event("crypt_tomb")
		g:update("confirm")
		assert(p.discovery_flags.prayer_truth)
	end)
	test("Mark of Ash resolves when the sentinel artifact is actually recovered", function()
		local g = Game:new()
		local p = g.player
		g.props, g.enemies, g.nearby_poi = {}, {}, nil
		for _, floor in ipairs({3,7}) do
			g.floor, g.current_region = floor, Regions.for_floor(floor)
			g.props = {{x=p.x+1,y=p.y,poi={state="active",interaction={event_type="shrine_altar"}}}}
			g:player_interact()
			g:update("confirm")
			g:update(nil)
		end
		assert(p.discovery_flags.mark_recognized)
		g.floor, g.current_region = 10, Regions.for_floor(10)
		g.props = {}
		g.combat = Encounter.start(p, {archetype="sentinel", hp=6})
		g:exit_combat(true)
		assert(not p.discovery_flags.mark_complete)
		g:update("interact")
		g:update("confirm")
		assert(p.discovery_flags.mark_complete and Artifacts.has(p,"messorem_cinis"))
	end)
end
