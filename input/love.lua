local bindings = {
	explore = require("input.explore"),
	combat = require("input.combat"),
	event = require("input.event"),
	character = require("input.character"),
	inventory = require("input.inventory"),
	equipment = require("input.inventory"),
	journal = require("input.journal"),
	pause = require("input.pause"),
	preparation = require("input.preparation"),
}

local M = {}

function M.focus(game)
	if game.scene:is("transition") then return "transition" end
	if game.messages:has_active() then return "message" end
	if game.is_game_over or game.at_heart then return "summary" end
	if game.journal then return "journal" end
	if game.show_pause then return "pause" end
	if game.show_character then return "character" end
	if game.show_inventory then return game.inventory_state.page end
	if game.show_preparation then return "preparation" end
	return game.scene:get()
end

-- Queue presses only for the screen that received them. Never use an old
-- movement key as a combat choice or a second press to dismiss a new prompt.
function M.press(game, key)
	local focus = M.focus(game)
	if focus == "message" then
		if key == "return" or key == "space" or key == "click" then
			game.acknowledge = true
		end
		return
	end
	local map = bindings[focus]
	local action = map and map.get_action(key)
	if focus=="character" or focus=="equipment" or focus=="inventory" then
		local page=bindings.explore.get_action(key)
		if page=="character" or page=="equipment" or page=="inventory" then
			action=focus==page and "close" or page
		end
	end
	if not action then return end
	game.presses = game.presses or {}
	table.insert(game.presses, action)
end

function M.update(game, dt)
	local focus = M.focus(game)
	if focus == "summary" then return end
	if focus == "message" then
		if game.acknowledge then game.messages:acknowledge() end
		game.presses, game.acknowledge = nil, nil
		return
	end
	if focus == "explore" then game.messages:update(dt) end
	local action = game.presses and table.remove(game.presses, 1)
	game:update(action, dt)
	if focus ~= M.focus(game) or (focus=="event" and (action=="confirm" or action=="cancel"))
		or (focus=="combat" and action) or (game.event and game.event.done) then
		game.presses = nil
	end
end

return M
