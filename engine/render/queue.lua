local Iso = require("engine.render.isometric")
local M = {}
local halfW, halfH = Iso.TILE_WIDTH/2, Iso.TILE_HEIGHT/2

-- Each x+y diagonal is a screen row. Keep one tile of bleed for tall props.
local function terrain(state, w, h)
	local camera = state.camera
	local cache = state.terrain
	if cache and cache.map == state.map and cache.x == camera.x and cache.y == camera.y
		and cache.w == w and cache.h == h then
		return cache
	end
	local sx, sy = Iso.to_screen(camera.x, camera.y)
	local left = math.floor((sx-w/2)/halfW)-1
	local right = math.ceil((sx+w/2)/halfW)+1
	local top = math.floor((sy-h/3)/halfH)-2
	local bottom = math.ceil((sy+2*h/3)/halfH)+2
	cache = {map=state.map, x=camera.x, y=camera.y, w=w, h=h,
		left=left, right=right, top=top, bottom=bottom}
	local rows, cols = #state.map, #state.map[1]
	for depth = math.max(2, top), math.min(rows+cols, bottom) do
		local first = math.max(1, depth-rows, math.ceil((depth+left)/2))
		local last = math.min(cols, depth-1, math.floor((depth+right)/2))
		for x = first, last do
			local y = depth-x
			cache[#cache+1] = {type=state.map[y][x] == "#" and "wall" or "floor", x=x, y=y, depth=depth}
		end
	end
	state.terrain = cache
	return cache
end

local function byDepth(a, b)
	if a.depth == b.depth then return a.x < b.x end
	return a.depth < b.depth
end

function M.build(state, w, h)
	local tiles = terrain(state, w, h)
	local objects = {}
	local function add(p, kind, offset)
		local column, row = p.x-p.y, p.x+p.y
		if column >= tiles.left and column <= tiles.right and row >= tiles.top and row <= tiles.bottom then
			objects[#objects+1] = {type=kind, x=p.x, y=p.y, prop=p, depth=row+offset}
		end
	end
	for _, p in ipairs(state.props) do
		add(p, "prop", p.state == "resolved" and 0.15 or (p.poi and 0.30 or 0.20))
	end
	add(state.exit, "exit", 0.40)
	for _, enemy in ipairs(state.enemies) do add(enemy, "enemy", 0.50) end
	add(state.player, "player", 0.60)
	table.sort(objects, byDepth)

	local queue, i = {}, 1
	for _, object in ipairs(objects) do
		while tiles[i] and tiles[i].depth < object.depth do
			queue[#queue+1] = tiles[i]
			i = i + 1
		end
		queue[#queue+1] = object
	end
	for j = i, #tiles do queue[#queue+1] = tiles[j] end
	return queue
end

return M
