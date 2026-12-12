local M = {}

local map = {
	w = "up",
	s = "down",
	a = "left",
	d = "right",

	up = "up",
	down = "down",
	left = "left",
	right = "right",

	e = "interact",
	tab = "cycle_poi",
	f = "inspect",
	c = "character",
	i = "inventory",
	g = "equipment",
	p = "prepare",
	j = "journal",
	m = "map",
	["1"] = "1",
	["2"] = "2",
	["3"] = "3",
	["4"] = "4",
	escape = "pause",
}

function M.get_action(key)
	return map[key]
end

return M
