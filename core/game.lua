local Interactions = require("systems.interactions")
local Settlement = require("systems.settlement")
local Random = require("core.random")
local Map = require("core.map")
local Camera = require("engine.camera.camera")
local Transition = require("engine.runtime.transition")
local SceneManager = require("engine.runtime.scene_manager")
local Encounter = require("engine.runtime.encounter")
local WorldTick = require("engine.runtime.world_tick")
local Entities = require("engine.runtime.entities")
local Floor = require("engine.runtime.floor")
local Environment = require("engine.runtime.environment")
local SceneLoop = require("engine.runtime.scene_loop")
local DescentText = require("engine.runtime.descent_text")
local Anomaly = require("engine.runtime.anomaly")
local MessagePanel = require("engine.runtime.message_panel")
local POI = require("engine.runtime.poi")
local Consumables = require("engine.runtime.consumables")
local Equipment = require("engine.runtime.equipment")
local Regions = require("engine.runtime.regions")
local Combat = require("systems.combat")
local Knowledge = require("systems.knowledge")
local Journal = require("systems.journal")
local Pages = require("systems.pages")

local Preparation = require("systems.preparation")
local STANCES = Preparation.stances
local BASE_MAX_VITALITY = 10

local Compositions = require("world.compositions")
local movement = require("systems.movement")
local ai = require("systems.ai")

local Game = {}

local INITIAL_FLOOR = 1

local function initialize(self,seed)
	local messages = MessagePanel.new()
	local echo_memories = {}

	local map, rooms, exit =
		Map.create(80, 80, 1, nil, echo_memories)

	local spawn = rooms[1].center

	local obj = {
		seed = seed,
		rng = Random.new(seed),
		flavor = love.math.newRandomGenerator(seed + 1),
		messages = messages,
		draw_cache = {},
		explored = {},
		combat_log = {},
		progress = {turns=0, encounters=0, victories=0, retreats=0, scouts=0},
		map = map,
		rooms = rooms,
		exit = exit,

		echo_memories = echo_memories,

		floor = INITIAL_FLOOR,

		player = {
			messages = messages,
			x = spawn.x,
			y = spawn.y,
			stats = {
				vitality = BASE_MAX_VITALITY,
				strength = 1,
				resolve = 1,
				perception = 1,
			},
			blessings = {},
			relics = {},
			inventory = {
				artifacts = {},
				consumables = {},
				key_items = {},
				equipment = {},
			},
			gold = 0,
			veil_shards = 0,
			equipment = {
				weapon = nil,
				charm = nil,
			},
			equipment_mods = {
				attack = 0,
				scout = 0,
				veil_affinity = 0,
				vitality = 0,
				gold_mult = 0,
				variant_damage = 0,
			},
			base_max_vitality = BASE_MAX_VITALITY,
			stance = "guarded",
			floor_heal_used = false,
			blessing_doubled = false,
			trial_mod = nil,
			discovery_flags = {},
			discovery_log = {},
		},

		enemies = {},

		props = {},

		scene = SceneManager:new("explore"),

		camera = Camera:new(),

		combat = nil,

		transition = Transition:new(0.6),

		anomaly = nil,

		event = nil,

		nearby_poi = nil,

		active_poi = nil,


		current_region = Regions.for_floor(INITIAL_FLOOR),

		seen_regions = {},

		is_game_over = false,

		show_character = false,

		show_inventory = false,

		show_preparation = false,

		show_pause = false,

		character_sheet = {
			selection = 1,
			section = 1,
		},
	}

	Environment.populate(
		obj,
		rooms,
		Compositions
	)

	setmetatable(obj, self)
	self.__index = self

	obj.camera:center_on(obj.player.x, obj.player.y)
	obj.nearby_poi, obj.nearby_count = POI.near(obj)
	Journal.reveal(obj)

	messages:push(
		"Welcome to Ashveil. Move with WASD or the arrow keys. Reach the stairs (>) to descend."
	)

	Knowledge.init(obj.player)


	return obj
end

function Game:new(seed)
	seed = seed or love.math.random(1,2147483646)
	local state,game=Random.world(seed,initialize,self,seed)
	game.random_state=state
	return game
end

function Game:update(action, dt)
	if self.at_heart then
		if action == "continue" then self:descend() end
		return
	end
	if self.is_game_over then
		self.show_character = false
		self.show_pause = false
		self.show_preparation = false
		return
	end

	if self.journal then
		Journal.update(self, action)
		return
	end
	if action=="journal" and not Pages.journal(self.player) then return end
	if action == "journal" or action == "map" then
		Journal.open(self, action == "map" and 5 or (self.scene:is("combat") and 4 or 1))
		return
	end

	-- Consumable hotkeys (after character sheet / pause check, see main.lua)
	if action == "1" then
		self:use_consumable("bandage")
		return
	elseif action == "2" then
		self:use_consumable("ration")
		return
	elseif action == "3" or action == "4" then
		self:use_consumable(action=="3" and "clarity" or "salt")
		return
	end

	if (self.show_inventory or self.show_character)
		and (action=="character" or action=="inventory" or action=="equipment") then
		return self:update_explore(action)
	end
	if self.show_inventory then
		self:update_inventory(action)
		return
	end

	if self.show_character then
		self:update_character(action)
		return
	end

	if self.show_pause then
		self:update_pause(action)
		return
	end

	if self.show_preparation then
		self:update_preparation(action)
		return
	end

	if action == "pause" then
		self.show_pause = true
		return
	end

	SceneLoop.update(
		self,
		action,
		dt
	)

	if self.player.stats.vitality <= 0 then
		self.is_game_over = true
		self.show_character = false
		self.show_pause = false
	end
end

-- =========================
-- EXPLORE
-- =========================

function Game:update_explore(action)
	if not action then
		return
	end

	if action == "cycle_poi" then
		self.nearby_poi, self.nearby_count = POI.near(self, self.nearby_poi)
		return
	end
	if action == "interact" then
		self:player_interact()
		return
	end

	if action == "inspect" then
		self:player_inspect()
		return
	end

	if action == "character" then
		self.show_character = true
		self.show_inventory = false
		self.character_sheet.section=1
		for i, stance in ipairs(STANCES) do
			if stance == self.player.stance then self.character_sheet.selection = i end
		end
		return
	end
	if action == "prepare" then
		if not Pages.gear(self.player) then return end
		self.preparation = Preparation.open(self.player)
		self.show_preparation = true
		return
	end

	if action == "equipment" or action=="inventory" then
		local p=self.player
		if action=="equipment" and not Pages.gear(p) then return end
		if action=="inventory" and not Pages.inventory(p) then return end
		self.show_inventory = true
		self.show_character = false
		local view={page=action,cursor=1}
		self.inventory_state=view
		if action=="inventory" then
			view.entries={}
			for _,id in ipairs(Consumables.order) do
				if p.inventory.consumables[id]~=nil then
					table.insert(view.entries,{supply=id})
				end
			end
			for _,entry in ipairs(Journal.entries(self,3)) do table.insert(view.entries,entry) end
		end
		return
	end

	if self:player_turn(action) then
		self:world_turn()
	end
	self.nearby_poi, self.nearby_count = POI.near(self)
end

function Game:update_character(action)
	if not action then
		return
	end

	if action == "close" then
		self.show_character = false
		return
	end
	local sheet=self.character_sheet
	if action=="details" or action=="left" or action=="right" then
		sheet.section=(sheet.section-1+(action=="left" and -1 or 1))%#Pages.sections+1
		return
	end
	if sheet.section~=2 then return end

	if action == "up" then
		self.character_sheet.selection = math.max(
			1,
			self.character_sheet.selection - 1
		)
	elseif action == "down" then
		self.character_sheet.selection = math.min(
			#STANCES,
			self.character_sheet.selection + 1
		)
	elseif action == "confirm" then
		self.player.stance = STANCES[
			self.character_sheet.selection
		]
	end
end

function Game:update_inventory(action)
	if not action then return end
	local view,p = self.inventory_state,self.player
	if action == "close" then
		self.show_inventory = false
		self.inventory_state = nil
		return
	end
	view.note = nil
	local items = view.entries or p.inventory.equipment
	if #items==0 then return end
	local item = items[view.cursor]
	if action=="up" or action=="down" then
		view.cursor = (view.cursor-1+(action=="up" and -1 or 1))%#items+1
	elseif view.page=="equipment" then
		local slot = Equipment.def(item.id).kind
		if action=="equip" then
			Equipment.equip(p,slot,item.instance_id)
		elseif action=="unequip" and p.equipment[slot]==item.instance_id then
			Equipment.unequip(p,slot)
		end
	elseif item.supply and action=="use" then
		self:use_consumable(item.supply)
	end
end

function Game:update_preparation(action)
	if not action then
		return
	end

	if action == "reset" then
		self.preparation = Preparation.open(self.player)
		return
	elseif action == "confirm" then
		Equipment.apply_loadout(self.player, self.preparation)
		self.messages:push_passive("Loadout applied.")
	elseif action ~= "close" then
		Preparation.change(self.preparation, action)
		return
	end
	self.preparation = nil
	self.show_preparation = false
end

function Game:update_pause(action)
	if not action then
		return
	end

	if action == "resume" then
		self.show_pause = false
	end
end

function Game:player_turn(action)
	if not action then
		return
	end

	local nx, ny = movement.player(self, action)

	if not nx then
		return
	end

	local enemy = self:get_enemy_at(nx, ny)

	if enemy and enemy.withdrawn then
		enemy.x,enemy.y = self.player.x,self.player.y
	elseif enemy then
		self:start_combat(enemy)
		return
	end

	self.player.x = nx
	self.player.y = ny
	self.progress.turns = self.progress.turns+1
	Journal.reveal(self)

	if
		self.player.x == self.exit.x
		and
		self.player.y == self.exit.y
	then
		if self.floor == 20 and not self.completed then
			self.completed = true
			self.at_heart = true
			return
		end
		self:descend()
		return
	end
	return true
end

function Game:descend()
	self.at_heart = false
	self.scene:set("transition")
	local floor = self.floor + 1
	self.random_state,self.anomaly = Random.world(self.random_state,Anomaly.roll,floor)
	local msg = DescentText.get(self.flavor, floor, self.anomaly and self.anomaly.type)
	if self._prev_msg and self.flavor:random() < 0.05 then msg = self._prev_msg end
	self._prev_msg = msg
	local roll = self.flavor:random()
	self.transition:start({
		descent = true, next_floor = floor, msg = msg,
		duration = roll < 0.06 and 1.4 or (roll < 0.10 and 1.0 or 1.2),
		offset_x = self.flavor:random() < 0.08 and self.flavor:random(-2, 2) or 0,
	})
end

function Game:world_turn()
	WorldTick.update(
		self,
		ai
	)
end

-- =========================
-- COMBAT
-- =========================

function Game:start_combat(enemy)
	self.scene:set("transition")

	self.transition:start({
		enemy = enemy,
	})

end

function Game:update_transition(dt)
	local finished =
		self.transition:update(
			dt or (1 / 60)
		)

	if finished then
		self.transition.duration =
			0.6

		local data =
			self.transition.data

		if data and data.descent then
			local prev_region = self.current_region

			self.random_state = Random.world(self.random_state,Floor.next,
				self,
				Map,
				Compositions,
				self.anomaly
			)

			self.camera:center_on(self.player.x, self.player.y)
			self.nearby_poi, self.nearby_count = POI.near(self)
			Journal.reveal(self)

			self.messages:push(
				data.msg
			)

			self.scene:set("explore")

			if self.current_region ~= prev_region and Pages.gear(self.player) then
				self.preparation = Preparation.open(self.player)
				self.show_preparation = true
			end
		elseif data and data.enemy then
			self.scene:set("combat")
			self.progress.encounters = self.progress.encounters+1

			self.combat =
				Encounter.start(
					self.player,
					data.enemy,
					self.player.trial_mod
				)

			Knowledge.add_encounter(
				self.player,
				data.enemy.archetype
			)
			Combat.begin_turn(self)

			local recognition = Knowledge.recognize(
				self.player,
				data.enemy.archetype
			)
			if recognition then
				self.combat.last_result = recognition
			end
		else
			self.scene:set("explore")
		end
	end
end

function Game:combat_feedback(text, outcome)
	if outcome == "victory" then
		self.messages:push(text)
	end
	self.combat.last_result = text
	local enemy = self.combat.enemy
	table.insert(self.combat_log, {
		title = enemy.display_name or enemy.archetype,
		text = text, floor = self.floor, region = self.current_region.name,
	})
end

function Game:update_combat(action, dt)
	local c = self.combat
	if not c or not c.enemy then
		return
	end

	-- Decrement damage feedback timer
	if c.damage_feedback then
		c.damage_feedback.timer = c.damage_feedback.timer - (dt or (1 / 60))
		if c.damage_feedback.timer <= 0 then
			c.damage_feedback = nil
		end
	end

	-- Check pending exit (victory message awaiting acknowledgment)
	if c.pending_exit then
		if not self.messages:has_active() then
			self:exit_combat(true)
		end
		return
	end

	if not action then return end
	local text, outcome = Combat.resolve(self, action)
	if not text then return end
	if action=="scout" then self.progress.scouts = self.progress.scouts+1 end
	if outcome=="victory" then self.progress.victories = self.progress.victories+1 end
	if outcome=="flee" then self.progress.retreats = self.progress.retreats+1 end
	self:combat_feedback(text, outcome)
	if outcome == "victory" then
		c.pending_exit = true
	elseif outcome == "flee" then
		self:exit_combat(false)
	end
end

Game.exit_combat = Settlement.exit_combat

-- =========================
-- CONSUMABLES
-- =========================

function Game:use_consumable(id)
	local player = self.player
	local function feedback(text)
		if self.show_inventory then self.inventory_state.note=text
		else self.messages:push_passive(text) end
	end
	if not player.inventory.consumables[id]
		or player.inventory.consumables[id] < 1
	then
		if self.show_inventory then feedback("None remaining.") end
		return
	end

	if not self.scene:is("explore") then
		self.messages:push_passive("Use supplies while exploring.")
		return
	end
	if id=="clarity" or id=="salt" then
		if id=="salt" and not self.wound_anomaly_active then
			feedback("No Wound to clear.")
			return
		elseif id=="clarity" and player.clarity then
			feedback("Clarity already active.")
			return
		end
		if id=="salt" then self.wound_anomaly_active=false else player.clarity=true end
		player.inventory.consumables[id] = player.inventory.consumables[id]-1
		feedback(id=="salt" and "Wound cleared." or "Next Scout +4.")
		return
	end
	if player.stats.vitality >= Equipment.effective_max_vitality(player) then
		feedback("Already at full Vitality.")
		return
	end

	local def = Consumables.def(id)
	if def then
		local before = player.stats.vitality
		def.use(player)
		local restored = player.stats.vitality - before
		player.inventory.consumables[id] = player.inventory.consumables[id] - 1
		feedback(def.name .. ": +" .. restored .. " Vitality.")
		return restored
	end
end

-- =========================
-- HELPERS
-- =========================

function Game:get_enemy_at(x, y)
	return Entities.get_at(
		self.enemies,
		x,
		y
	)
end

-- =========================
-- EVENT
-- =========================

Game.player_interact = Interactions.player_interact
Game.player_inspect = Interactions.player_inspect
Game.start_event = Interactions.start_event
Game.update_event = Interactions.update_event

-- =========================
-- DRAW STATE
-- =========================


function Game:get_draw_data()
	local d = self.draw_cache
	d.seed = self.seed
	d.progress = self.progress
	d.completed = self.completed
	d.at_heart = self.at_heart
	d.combat_log = self.combat_log
	d.map = self.map
	d.explored = self.explored
	d.pin = self.pin
	d.journal = self.journal
	d.rooms = self.rooms
	d.room = self.room
	d.exit = self.exit
	d.floor = self.floor
	d.player = self.player
	d.show_inventory = self.show_inventory
	d.enemies = self.enemies
	d.props = self.props
	d.camera = self.camera
	d.combat = self.combat
	d.transition = self.transition
	d.event = self.event
	d.nearby_poi = self.nearby_poi
	d.nearby_count = self.nearby_count
	d.active_poi = self.active_poi
	d.anomaly = self.anomaly
	d.message_panel = self.messages
	d.scene = self.scene
	d.is_game_over = self.is_game_over
	d.show_character = self.show_character
	d.show_pause = self.show_pause
	d.character_sheet = self.character_sheet
	d.inventory_state = self.inventory_state
	d.wound_anomaly_active = self.wound_anomaly_active
	d.show_preparation = self.show_preparation
	d.preparation_state = self.preparation
	d.current_region = self.current_region
	return d
end

return Game
