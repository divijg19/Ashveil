local M = {}

local map = {
	escape = "resume",
}

function M.get_action(key)
	return map[key]
end

return M
