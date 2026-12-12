local M = {}

function M.roll(game, room)
	local chance = 5

	if room.landmark then
		chance = chance + 10
	end

	chance = chance + math.min(game.floor, 10)

	chance = chance + game.player.stats.perception

	local anomaly = game.anomaly
	if anomaly
		and (anomaly.type == "silent" or anomaly.type == "dead")
	then
		chance = math.floor(chance / 2)
	end

	return love.math.random() * 100 < chance
end

function M.spawn(game, room, config)
	local x = config.x or room.center.x
	local y = config.y or room.center.y

	-- Keep the requested position in its own room. Placement handles occupancy.
	x = math.max(room.x, math.min(x, room.x + room.w - 1))
	y = math.max(room.y, math.min(y, room.y + room.h - 1))

	local prop = {
		x = x,
		y = y,
		type = config.type,
		state = "active",
		poi = {
			state = "active",
			tags = config.tags or {"discovery"},
			interaction = {
				action = config.action or "Open",
				event_type = config.event_type,
			},
			inspect = config.inspect or "You notice something unusual.",
		},
	}

	table.insert(game.props, prop)

	return prop
end

return M
