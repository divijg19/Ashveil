
local M = {}

function M.setup(game)
	game.wound_anomaly_active = true
	game.messages:push("The Veil is bleeding. Something has wounded it.")
end

return M
