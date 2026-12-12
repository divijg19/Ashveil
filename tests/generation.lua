local Game = require("core.game")
local Environment = require("engine.runtime.environment")
local Variants = require("engine.runtime.variants")
local Movement = require("systems.movement")

local function key(p)
	return p.y * 1000 + p.x
end

local function verify(g, context)
	local function check(ok, reason)
		assert(ok, context .. ": " .. reason)
	end
	local spawn, exit = key(g.player), key(g.exit)
	local landing = g.props[1]
	check(landing and landing.walkable and require("engine.runtime.expedition").defs[landing.type],
		"missing landing mechanism")
	check(math.abs(landing.x-g.player.x)+math.abs(landing.y-g.player.y)==1,"landing out of reach")
	local occupied = {[spawn] = true, [exit] = true}
	local sentinels, landmarks = 0, {}
	for _, e in ipairs(g.enemies) do
		if e.archetype == "sentinel" then sentinels = sentinels + 1 end
		check(not occupied[key(e)], "enemy overlaps spawn, exit or enemy")
		occupied[key(e)] = true
		check(not e.variant or Variants.def(e.variant).base == e.archetype, "wrong variant")
	end
	for _, p in ipairs(g.props) do
		if p.poi then landmarks[p.type] = true end
		check(not occupied[key(p)], p.type .. " overlaps reserved tile")
		check(g.map[p.y] and g.map[p.y][p.x] == ".", p.type .. " off terrain")
		occupied[key(p)] = true
	end
	if g.floor == 5 then check(landmarks.monolith and landmarks.mural, "missing Threshold landmarks") end
	if g.floor == 10 then check(sentinels == 1 and landmarks.veil_echo, "incomplete Echo Chamber") end
	local queue, seen = {g.player}, {[spawn] = true}
	local probe = {map = g.map, props = g.props}
	local i = 1
	while i <= #queue do
		probe.player = queue[i]
		for _, dir in ipairs({"up", "down", "left", "right"}) do
			local x, y = Movement.player(probe, dir)
			if x then
				local tile = {x = x, y = y}
				if not seen[key(tile)] then
					seen[key(tile)] = true
					queue[#queue + 1] = tile
				end
			end
		end
		i = i + 1
	end
	check(seen[exit], "unreachable exit")
	for _, p in ipairs(g.props) do
		if p.poi then
			local k = key(p)
			check(seen[k-1] or seen[k+1] or seen[k-1000] or seen[k+1000], "unreachable " .. p.type)
		end
	end
end

return function(test)
	test("shrine and arena interactions belong to their own rooms", function()
		local rooms = {{}, {type="shrine", x=1,y=1,w=5,h=5}, {type="arena", x=12,y=12,w=5,h=5}}
		local g = {floor=1, props={{type="seal",x=3,y=3}, {type="seal",x=14,y=14}}}
		Environment.tag_pois(g, rooms)
		assert(g.props[1].poi.interaction.event_type == "shrine_seal")
		assert(g.props[2].poi.interaction.event_type == "arena_challenge")
	end)
	test("populated floors: reachable exits and POIs, valid occupancy and variants", function()
		local count = tonumber(os.getenv("ASHVEIL_TEST_SEEDS")) or 8
		for seed = 1, count do
			love.math.setRandomSeed(seed)
			local g = Game:new(seed)
			verify(g, "seed " .. seed .. " floor 1")
			for floor = 2, 21 do
				local kind = ({"geometry", "silent", "echo", "dead"})[(seed+floor)%9]
				g.anomaly = kind and {type=kind}
				g.scene:set("transition")
				g.transition:start({descent=true})
				g:update(nil, 2)
				if g.show_preparation then g:update("close") end
				verify(g, ("seed %d floor %d %s"):format(seed, floor, kind or "ordinary"))
			end
		end
		print(("Verified %d generated floors"):format(21 * count))
	end)
end
