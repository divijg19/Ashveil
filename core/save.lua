local Game = require("core.game")
local POI = require("engine.runtime.poi")
local Regions = require("engine.runtime.regions")
local Equipment = require("engine.runtime.equipment")
local Journal = require("systems.journal")
local Entities = require("engine.runtime.entities")
local Variants = require("engine.runtime.variants")
local Route = require("systems.route")
local Random = require("core.random")
local Events = require("engine.runtime.events")
local M = {}

-- Only primitive values and sparse tables. Save files are never executed.
local function encode(value, out)
	local kind = type(value)
	if kind == "table" then
		out[#out+1] = "{"
		for k, v in pairs(value) do
			encode(k, out)
			encode(v, out)
		end
		out[#out+1] = "}"
	elseif kind == "number" then
		out[#out+1] = "n" .. love.data.pack("string", "<d", value)
	elseif kind == "boolean" then
		out[#out+1] = value and "t" or "f"
	else
		assert(kind == "string", "unexpected save field: " .. kind)
		out[#out+1] = "s" .. love.data.pack("string", "<s4", value)
	end
end

local function decode(data, pos, depth)
	assert(depth < 20 and pos <= #data, "invalid save structure")
	local tag = data:sub(pos,pos)
	pos = pos + 1
	if tag == "s" then return love.data.unpack("<s4", data, pos) end
	if tag == "n" then return love.data.unpack("<d", data, pos) end
	if tag == "t" or tag == "f" then return tag == "t", pos end
	assert(tag == "{", "invalid save data")
	local t = {}
	while data:sub(pos,pos) ~= "}" do
		local key, value
		key, pos = decode(data, pos, depth+1)
		assert(type(key) == "number" or type(key) == "string")
		value, pos = decode(data, pos, depth+1)
		t[key] = value
	end
	return t, pos+1
end

local fields = {"seed", "random_state", "floor", "map", "rooms", "exit", "echo_memories",
	"enemies", "props", "anomaly", "wound_anomaly_active", "seen_regions", "explored",
	"combat_log", "_prev_msg", "completed", "progress", "pin"}

local function snapshot(game, revision)
	local data = {schema=2, saved_at=os.time(), revision=revision, flavor=game.flavor:getState(),
		streams=Random.snapshot(game.rng),player={}}
	for _, name in ipairs(fields) do data[name] = game[name] end
	for i, prop in ipairs(game.props) do
		if prop == game.nearby_poi then data.selected_prop = i; break end
	end
	for k, v in pairs(game.player) do
		if k ~= "messages" then data.player[k] = v end
	end
	local out = {}
	encode(data, out)
	local bytes = table.concat(out)
	return "ASH1" .. love.data.hash("sha256", bytes) .. bytes
end

local function integer(n, min)
	return type(n) == "number" and n >= min and n <= 2147483647 and n == math.floor(n)
end

local function validate(data)
	local p = data.player
	assert(data.schema==nil or integer(data.schema,1))
	assert(not data.saved_at or integer(data.saved_at,0))
	assert(#data.map==80)
	for y=1,80 do
		local row=data.map[y]
		assert(#row==80)
		for x=1,80 do assert(row[x]=="." or row[x]=="#") end
	end
	for y,row in pairs(data.explored) do
		assert(integer(y,1) and y<=80)
		for x,seen in pairs(row) do
			assert(integer(x,1) and data.map[y][x]=="." and seen==true)
		end
	end
	data.progress = data.progress or {turns=0,encounters=0,victories=0,retreats=0,scouts=0}
	for _,key in ipairs({"turns","encounters","victories","retreats","scouts"}) do
		assert(integer(data.progress[key],0))
	end
	require("systems.knowledge").init(p)
	for _,entry in pairs(p.knowledge) do assert(integer(entry.encounters,0)) end
	for _, field in ipairs({"rooms","explored","echo_memories","seen_regions","combat_log"}) do
		assert(type(data[field]) == "table")
	end
	for _, field in ipairs({"discovery_flags","discovery_log","knowledge","blessings","inventory"}) do
		assert(type(p[field]) == "table")
	end
	for _, room in ipairs(data.rooms) do
		assert(integer(room.x,1) and integer(room.y,1) and integer(room.w,1) and integer(room.h,1))
		assert(type(room.type) == "string")
	end
	assert(integer(data.revision,1) and integer(data.floor,1) and integer(data.seed,1))
	for kind,memory in pairs(p.room_memories or {}) do
		assert(type(kind)=="string" and type(memory.text)=="string")
		assert(integer(memory.floor,1) and memory.floor<=data.floor)
	end
	assert(integer(p.gold_remainder or 0,0) and (p.gold_remainder or 0)<100)
	local rng = love.math.newRandomGenerator()
	rng:setState(data.random_state)
	rng:setState(data.flavor)
	if data.schema==2 then assert(data.streams) end
	Random.restore(Random.new(data.seed),data.streams)
	local function on_floor(point)
		return integer(point.x,1) and integer(point.y,1) and data.map[point.y][point.x] == "."
	end
	assert(on_floor(p) and on_floor(data.exit))
	if data.pin then assert(on_floor(data.pin)) end
	assert(integer(p.gold,0) and integer(p.veil_shards,0) and integer(p.base_max_vitality,1))
	assert(p.stance == "guarded" or p.stance == "focused" or p.stance == "aggressive")
	for _, stat in ipairs({"strength","resolve","perception","vitality"}) do
		assert(integer(p.stats[stat],1))
	end
	local ids = {}
	for _, item in ipairs(p.inventory.equipment) do
		assert(integer(item.instance_id,1) and not ids[item.instance_id] and item.instance_id <= p.next_equipment_id)
		ids[item.instance_id] = assert(Equipment.def(item.id)).kind
	end
	for slot,id in pairs(p.equipment) do assert(ids[id] == slot) end
	assert(p.stats.vitality <= p.base_max_vitality + Equipment.modifiers(p,p.equipment).vitality)
	for id in pairs(p.relics) do assert(require("engine.runtime.relics").def(id)) end
	for id in pairs(p.inventory.artifacts) do assert(require("engine.runtime.artifacts").def(id)) end
	for id,n in pairs(p.inventory.consumables) do
		assert(require("engine.runtime.consumables").def(id) and integer(n,0))
	end
	for _, log in ipairs({p.discovery_log,data.combat_log}) do
		for _, entry in ipairs(log) do
			assert(type(entry.title) == "string" and type(entry.text) == "string" and integer(entry.floor,1))
		end
	end
	for _, enemy in ipairs(data.enemies) do
		assert(on_floor(enemy) and integer(enemy.hp,1) and Entities.archetype_def(enemy.archetype))
		assert(not enemy.variant or Variants.def(enemy.variant).base == enemy.archetype)
	end
	for _, prop in ipairs(data.props) do
		assert(on_floor(prop) and type(prop.type)=="string")
		local interaction=prop.poi and prop.poi.interaction
		if interaction and interaction.event_type then assert(Events.definition(interaction.event_type)) end
	end
	if data.selected_prop then
		local target = data.props[data.selected_prop]
		assert(target.poi.state == "active" and math.abs(p.x-target.x)+math.abs(p.y-target.y) <= 1)
	end
	-- Verify the route using the same collision policy as normal movement.
	assert(Route(data,{x=data.exit.x,y=data.exit.y}),"unreachable stairs")
end

local function read(path)
	local info = love.filesystem.getInfo(path, "file")
	if not info then return end
	assert(info.size <= 16*1024*1024, "checkpoint too large")
	local raw = assert(love.filesystem.read(path))
	if raw:sub(1,4):match("^ASH[2-9]") then return nil, "newer" end
	assert(raw:sub(1,4) == "ASH1", "unknown save version")
	local bytes = raw:sub(37)
	assert(love.data.hash("sha256", bytes) == raw:sub(5,36), "save damaged")
	local data, pos = decode(bytes, 1, 0)
	assert(pos == #bytes+1)
	if data.schema and data.schema > 2 then return nil, "newer" end
	validate(data)
	return data
end

-- Alternate slots so an interrupted write cannot replace the last good run.
local function latest()
	local best, target, damaged, newer = nil, "run-a.sav", false, false
	for _, path in ipairs({"run-a.sav", "run-b.sav"}) do
		local ok, data, status = pcall(read, path)
		if status == "newer" then newer = true end
		if not ok then damaged = true end
		if ok and data and (not best or data.revision > best.revision) then
			best = data
			target = path == "run-a.sav" and "run-b.sav" or "run-a.sav"
		end
	end
	return best, target, newer and "newer" or damaged
end

function M.write(game)
	if not game.scene:is("explore") or game.is_game_over or game.at_heart or game.messages:has_active()
		or game.show_preparation or game.journal or game.show_inventory or game.show_character then
		return false, "Save while exploring."
	end
	local previous, path, status = latest()
	if status == "newer" then return false, "Newer checkpoint detected. Saving disabled." end
	local revision = previous and previous.revision + 1 or 1
	local encoded, data = pcall(snapshot, game, revision)
	if not encoded or #data > 16*1024*1024 then return false, "Cannot encode checkpoint." end
	if not love.filesystem.write(path, data) then return false, "Unable to write checkpoint." end
	local ok, check = pcall(read, path)
	if not ok or not check or check.revision ~= revision then return false, "Checkpoint verification failed." end
	return true, "Run saved."
end

function M.load()
	local data, _, damaged = latest()
	if not data then return nil, damaged end
	local game = Game:new(data.seed)
	game.saved_at = data.saved_at
	for _, name in ipairs(fields) do game[name] = data[name] end
	game.flavor:setState(data.flavor)
	Random.restore(game.rng,data.streams)
	game.player = data.player
	game.messages:acknowledge()
	game.player.messages = game.messages
	Equipment.apply_loadout(game.player, {
		weapon=game.player.equipment.weapon, charm=game.player.equipment.charm, stance=game.player.stance,
	})
	game.current_region = Regions.for_floor(game.floor)
	game.camera:center_on(game.player.x, game.player.y)
	local selected = game.props[data.selected_prop]
	game.nearby_poi, game.nearby_count = POI.near(game)
	if selected then game.nearby_poi = selected end
	Journal.reveal(game)
	game.messages:push_passive("Run restored.")
	return game, damaged
end

return M
