
local M = {}

function M.setup(game, room)
	local cx = room.center.x
	local cy = room.center.y

	-- Spawn Echo Chamber Sentinel at room center
	local sentinel = {
		x = cx,
		y = cy,
		archetype = "sentinel",
		hp = 6,
		max_hp = 6,
		display_name = "Echo Chamber Sentinel",
	}

	table.insert(game.enemies, sentinel)

	-- Reserve an interior tile before optional finds, even in a 4x4 room.
	table.insert(game.props, 1, {
		x = math.max(room.x + 1, cx - 3),
		y = math.min(room.y + room.h - 2, cy + 2),
		type = "veil_echo",
		poi = {
			state = "active",
			tags = {"curiosity"},
			interaction = {
				action = "Inspect",
			},
			inspect = "The Veil shudders when you speak. This place remembers.",
		},
	})
end

return M
