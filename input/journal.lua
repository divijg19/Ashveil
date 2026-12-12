local M = {}
local keys = {j="close", m="close", escape="close", left="left", right="right", up="up", down="down",r="route",p="pin"}

function M.get_action(key)
	return keys[key]
end

return M
