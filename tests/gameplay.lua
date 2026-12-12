local Game = require("core.game")
local Equipment = require("engine.runtime.equipment")
local Encounter = require("engine.runtime.encounter")
local Floor = require("engine.runtime.floor")
local Map = require("core.map")
local Compositions = require("world.compositions")

return function(test)
	test("acknowledged victories settle once across trials, variants and scout caches",function()
		local Entities=require("engine.runtime.entities")
		local g=Game:new(77)
		local p=g.player
		p.relics.blood_sigil,p.relics.wardens_scar=true,true
		p.discovery_flags.mark_recognized=true
		local variants={brute="veteran_brute",stalker="silent_stalker",watcher="glass_watcher",
			fanatic="zealot_fanatic",penitent="ashen_penitent",husk="pale_husk",keeper="deep_keeper",sentinel=false}
		for _,trial in ipairs({"wounds","shadows","fury",false}) do
			for arch,variant in pairs(variants) do
				while g.messages:has_active() do g.messages:acknowledge() end
				local enemy=Entities.new_enemy(p,arch)
				enemy.variant=variant
				g.props,g.enemies={},{enemy}
				p.stats.vitality,p.floor_heal_used,p.trial_mod=8,false,trial or nil
				g:start_combat(enemy)
				g:update(nil,2)
				g.combat.enemy_hp,g.combat._scout_found_stash=1,true
				g:update("attack")
				assert(g.combat.pending_exit)
				g.messages:acknowledge()
				g:update(nil)
				g:update(nil)
				assert(not g.combat and #g.enemies==0 and #g.props==2 and g.props[2].loot.gold>0)
				assert(p.stats.vitality==9 and not p.trial_mod)
			end
		end
	end)
	test("flee opens a corridor for one step, never removes the foe or grants loot",function()
		local g=Game:new(17)
		g.messages:acknowledge()
		local enemy={x=2,y=1,hp=4,archetype="watcher"}
		g.player.x,g.player.y=1,1
		g.map,g.enemies,g.props,g.exit={{".",".","."}},{enemy},{},{x=3,y=1}
		g:update("right")
		g:update(nil,1)
		g:update("flee")
		g:update("up")
		assert(enemy.withdrawn and g.progress.turns==0)
		g:update("right")
		assert(g.player.x==2 and enemy.x==1 and not enemy.withdrawn and #g.props==0)
		g:update("left")
		assert(g.scene:is("transition"))
		g:update(nil,1)
		g:update("flee")
		g:update("left")
		assert(not enemy.withdrawn and g.progress.turns==2 and g.player.x==1)
	end)
	test("regional enemies react to visible decisions and Scout spends Clarity only when readable",function()
		local g=Game:new(55)
		g.messages:acknowledge()
		local Entities=require("engine.runtime.entities")
		local Combat=require("systems.combat")
		for _,arch in ipairs({"penitent","husk","keeper"}) do
			g:start_combat(Entities.new_enemy(g.player,arch))
			g:update(nil,2)
			local c=g.combat
			assert(c.tell and c.tell~="The enemy stirs.")
			if arch=="penitent" then
				c.enemy_intent="defend"
				g:update("brace")
				assert(c.enemy_intent=="heavy_attack")
			elseif arch=="husk" then
				g:update("attack")
				g:update("attack")
				assert(c.enemy_intent=="defend")
			else
				g:update("brace")
				assert(c.enemy_intent=="recover")
				local bonus=Combat.reading(c,g.player)
				g.player.clarity=true
				assert(Combat.reading(c,g.player)==bonus+4)
				g.wound_anomaly_active=true
				g:update("scout")
				assert(g.player.clarity and c.enemy_intent=="attack")
				g.wound_anomaly_active=false
				g:update("scout")
				assert(not g.player.clarity)
			end
			g:update("flee")
		end
	end)
	test("cycle adjacent targets, inspect once and interact with the selected find", function()
		local g = Game:new()
		local x,y = g.player.x,g.player.y
		g.props = {
			{type="mural", x=x, y=y-1, poi={state="active",inspect="Faded stone."}},
			{type="torn_satchel", x=x+1, y=y, poi={state="active", inspect="Frayed.", interaction={event_type="torn_satchel"}}},
		}
		g.nearby_poi = nil
		g:update("cycle_poi")
		g:update("inspect")
		g:update("inspect")
		assert(g.nearby_count == 2 and #g.player.discovery_log == 1)
		g:update("cycle_poi")
		g:update("interact")
		assert(g.event and g.event.type == "torn_satchel")
	end)
	test("revelation exposes exactly the next two decisions, not idle frames", function()
		local g = Game:new(33)
		g.messages:acknowledge()
		g.player.stats.perception = 50
		g:start_combat(g.enemies[1])
		g:update(nil, 1)
		g:update("scout")
		for i = 2, 0, -1 do
			g:update(nil, 0.016)
			g:update(nil, 0.016)
			assert(g.combat.insight_turns == i, "expected " .. i .. " visible turns")
			if i > 0 then g:update("brace") end
		end
	end)
	test("surviving a trial victory yields its reward once and returns to exploration", function()
		local g = Game:new(88)
		g.messages:acknowledge()
		g:start_event("arena_trial")
		g:update("confirm")
		g:update(nil)
		g:update(nil, 1)
		local strength = g.player.stats.strength
		g.combat.enemy_hp = 1
		g:update("attack")
		assert(g.combat.pending_exit and g.messages:has_active())
		g.messages:acknowledge()
		g:update(nil)
		assert(g.scene:is("explore") and g.player.stats.strength == strength+1)
		assert(not g.player.trial_mod and g.nearby_poi)
		g:update(nil)
		assert(g.player.stats.strength == strength+1)
	end)
	test("a corner victory leaves accessible loot without obstructing stairs", function()
		local g = Game:new()
		g.map, g.props, g.enemies = {{".", "."}}, {}, {}
		g.player.x, g.player.y = 1, 1
		g.exit = {x=2,y=1}
		g.combat = Encounter.start(g.player, {archetype="brute",hp=1})
		g:exit_combat(true)
		assert(g.nearby_poi.type == "corpse" and g.nearby_poi.x == 1)
		g:update("interact")
		assert(g.event.type == "corpse_loot")
		g:update("cancel")
		g:update(nil)
		g:update("right")
		assert(g.scene:is("transition"))
	end)
	test("floor reward reports actual healing, consumes boost only on gain", function()
		local p = Game:new().player
		local Reward = require("engine.runtime.rewards")
		p.buff_doubled = true
		assert(Reward.vitality(p, 1):find("full") and p.buff_doubled)
		p.stats.vitality = 8
		assert(Reward.vitality(p, 1) == "+2 Vitality." and not p.buff_doubled)
		assert(p.stats.vitality == 10)
	end)
	test("only successful steps advance the world; period is unbound", function()
		local g = Game:new()
		local turns = 0
		g.world_turn = function() turns = turns + 1 end
		g.map, g.props, g.enemies = {{"#", ".", "."}}, {}, {}
		g.player.x, g.player.y = 2, 1
		g:update("left")
		assert(turns == 0)
		assert(not require("input.explore").get_action("."))
		g:update("wait")
		assert(turns == 0 and g.player.x == 2)
		g:update("right")
		assert(turns == 1 and g.player.x == 3)
	end)
	test("leave a find, return and resolve exactly once", function()
		local g = Game:new()
		local p = {x=g.player.x+1, y=g.player.y, poi={state="active", interaction={event_type="corpse_loot"}}, loot={gold=3}}
		g.props = {p}
		g.nearby_poi = p
		for _, action in ipairs({"cancel", "confirm"}) do
			g:update("interact")
			if action == "confirm" then g:update("down") end
			g:update(action)
			g:update(nil)
			assert(p.poi.state == "active" and #g.player.discovery_log == 0 and g.player.gold == 0)
		end
		g:update("interact")
		g:update("confirm")
		g:update(nil)
		g:update("interact")
		assert(g.scene:is("explore") and g.player.gold == 3 and #g.player.discovery_log == 1)
	end)
	test("Wounds starts combat and charges a single three-vitality cost", function()
		local g = Game:new()
		g.enemies = {}
		g:start_event("arena_trial")
		g:update("confirm")
		g:update(nil)
		assert(g.scene:is("transition"))
		g:update(nil, 1)
		assert(g.combat.modifier == "wounds" and g.combat.player_hp == 7)
	end)
	test("flee keeps the enemy without stacking variant bonuses", function()
		local g = Game:new()
		local enemy = {archetype="brute", variant="veteran_brute", hp=5, max_hp=5}
		g.enemies = {enemy}
		g.combat = Encounter.start(g.player, enemy)
		g:exit_combat(false)
		assert(g.enemies[1] == enemy and enemy.max_hp == 5)
		assert(Encounter.start(g.player, enemy).enemy_hp == 7)
	end)
	test("healing respects capacity, reports actual gain and preserves unused items", function()
		local g = Game:new()
		local p = g.player
		p.inventory.consumables.bandage = 1
		g:use_consumable("bandage")
		assert(p.inventory.consumables.bandage == 1)
		p.stats.vitality = 9
		assert(g:use_consumable("bandage") == 1)
		assert(p.stats.vitality == 10 and p.inventory.consumables.bandage == 0)
		local item = Equipment.grant(p, "ash_charm")
		Equipment.equip(p, "charm", item.instance_id)
		p.stats.vitality = 11
		Equipment.unequip(p, "charm")
		assert(p.stats.vitality == 10)
	end)
	test("floor 16 clears Wound and stale interaction targets", function()
		local g = Game:new()
		g.floor = 14
		Floor.next(g, Map, Compositions)
		assert(g.wound_anomaly_active)
		local old = {type="old"}
		g.nearby_poi = old
		Floor.next(g, Map, Compositions)
		assert(not g.wound_anomaly_active and g.nearby_poi ~= old)
	end)
end
