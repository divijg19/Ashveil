local M = {}

local function inside(room, p)
	return p.x >= room.x and p.x < room.x + room.w
		and p.y >= room.y and p.y < room.y + room.h
end

function M.add_many(props, items, room)
	for _, item in ipairs(items) do
		if inside(room, item) then table.insert(props, item) end
	end
end

function M.get_at(props, x, y)
	for _, p in ipairs(props) do
		if p.x == x
			and p.y == y
		then
			return p
		end
	end

	return nil
end

function M.find_by_type(props, prop_type, room)
	local matches = {}

	for _, p in ipairs(props) do
		if p.type == prop_type and inside(room, p) then
			table.insert(matches, p)
		end
	end

	return matches
end

return M
