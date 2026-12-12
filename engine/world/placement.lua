-- Room edges remain open for corridors. A new blocker is safe if all of
-- its walkable neighbours are still joined around it in the 3x3 ring.
local M = {}
local ring = {{0,-1}, {1,-1}, {1,0}, {1,1}, {0,1}, {-1,1}, {-1,0}, {-1,-1}}

function M.populate(game, rooms)
	local width = #game.map[1]
	local function key(x, y) return (y - 1) * width + x end
	local function at(p) return key(p.x, p.y) end
	local used = {[at(rooms[1].center)] = true, [at(game.exit)] = true}
	local blocked = {}
	local function safe(x, y)
		local gaps, walls, prev = 0, 0, blocked[key(x-1, y-1)]
		for i, d in ipairs(ring) do
			local occupied = blocked[key(x+d[1], y+d[2])]
			if occupied and not prev then gaps = gaps + 1 end
			if occupied and i % 2 == 1 then walls = walls + 1 end
			prev = occupied
		end
		return gaps < 2 and walls < 3
	end

	local function place(p, solid)
		local room
		for _, r in ipairs(rooms) do
			if p.x >= r.x and p.x < r.x+r.w and p.y >= r.y and p.y < r.y+r.h then
				room = r
				break
			end
		end
		if not room then return false end
		local margin = solid and 1 or 0
		local distance, bx, by = math.huge
		for y = room.y+margin, room.y+room.h-1-margin do
			for x = room.x+margin, room.x+room.w-1-margin do
				local d = math.abs(p.x-x) + math.abs(p.y-y)
				if d < distance and not used[key(x,y)] and (not solid or safe(x,y)) then
					distance, bx, by = d, x, y
				end
			end
		end
		if not bx then return false end
		p.x, p.y = bx, by
		used[at(p)] = true
		if solid then blocked[at(p)] = true end
		return true
	end

	-- Place encounters, then interactions, before expendable decoration.
	for _, e in ipairs(game.enemies) do
		assert(place(e, false), "no free enemy spawn")
	end
	local props = {}
	for _, interactive in ipairs({true, false}) do
		for _, p in ipairs(game.props) do
			if (p.poi ~= nil) == interactive and place(p, not p.walkable) then
				table.insert(props, p)
			end
		end
	end
	game.props = props
end

return M
