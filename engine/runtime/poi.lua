local M = {}

local DIRS = {
	{ 0, 0 },
	{ 0, -1 },
	{ 0, 1 },
	{ -1, 0 },
	{ 1, 0 },
}

-- Loot is walkable, even when a fight ends in a one-tile corridor.
-- Prefer an empty adjacent tile; a surrounded player can search underfoot.
function M.drop(game, prop)
	local player = game.player
	prop.x, prop.y = player.x, player.y
	prop.walkable = true
	for i = 2, #DIRS do
		local x, y = player.x + DIRS[i][1], player.y + DIRS[i][2]
		if game.map[y] and game.map[y][x] == "."
			and not (game.exit.x == x and game.exit.y == y)
			and not game:get_enemy_at(x, y)
		then
			local occupied = false
			for _, other in ipairs(game.props) do
				if other.x == x and other.y == y and other.state ~= "resolved" then
					occupied = true
					break
				end
			end
			if not occupied then
				prop.x, prop.y = x, y
				break
			end
		end
	end
	table.insert(game.props, prop)
end

function M.near(game, after)
	local px = game.player.x
	local py = game.player.y
	local first, nextOne, count, found
	count = 0

	for _, d in ipairs(DIRS) do
		local nx = px + d[1]
		local ny = py + d[2]

		for _, p in ipairs(game.props) do
			if p.x == nx
				and p.y == ny
				and p.poi
				and p.poi.state == "active"
			then
				first = first or p
				count = count + 1
				if found and not nextOne then nextOne = p end
				if p == after then found = true end
			end
		end
	end

	return nextOne or first, count
end

function M.activate(poi)
	if not poi or not poi.poi then
		return nil
	end

	return poi.poi.interaction
		and poi.poi.interaction.event_type
		or nil
end

function M.complete(prop)
	if prop then
		prop.state = "resolved"
		if prop.poi then
			prop.poi.state = "completed"
		end
	end
end

return M
