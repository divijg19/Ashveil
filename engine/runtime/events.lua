local EVENT_DEFS = require("engine.runtime.event_defs")
local M = {}

local FIND_VARIANTS = {
	fallen_explorer = {
		"A fallen explorer rests against the wall.\nTheir pack is partially open.",
		"Bones and cloth — someone did not make it out.",
		"A body lies tucked in a corner.\nA small bag rests nearby.",
	},
	pilgrim_pack = {
		"A weathered pack rests near the shrine. Pilgrim's belongings.",
		"A pack lies abandoned at the shrine's base.",
	},
	torn_satchel = {
		"A torn satchel lies discarded in the shadows.",
		"A satchel, torn and forgotten, spills its contents.",
	},
	hidden_cache = {
		"You notice disturbed stonework. Something is hidden here.",
		"A section of the wall seems loose. There may be something behind it.",
	},
	forgotten_shrine = {
		"A small shrine, long forgotten. Only a fractured idol remains.",
		"Crumbled stone marks where a shrine once stood. An idol lies in the rubble.",
	},
}

local Expedition = require("engine.runtime.expedition")
function M.definition(event_type)
	return EVENT_DEFS[event_type] or Expedition.defs[event_type]
end

function M.start(event_type, poi, flavor, game)
	local def = M.definition(event_type)
	if not def then
		return nil
	end

	local message = def.message
	local variants = FIND_VARIANTS[event_type]
	if variants then
		message = variants[flavor:random(#variants)]
	end

	local event = {
		type = event_type,
		message = message,
		options = def.options,
		resolve = def.resolve,
		selection = 1,
		result = nil,
		done = false,
		poi = poi,
		cancel_index = def.cancel_index,
	}
	if def.prepare then def.prepare(game,event) end
	return event
end

function M.resolve(game, event, choice)
	if event.done or not event.resolve or not event.options[choice] then
		return
	end
	if choice == event.cancel_index then
		event.cancelled = true
		event.done = true
		return
	end

	local result = event.resolve(game, event, choice)
	event.result = result

	if not result or result.retry then
		return
	end

	if result.trial then
		-- The initial "Leave" index is not a puzzle answer or a stat choice.
		event.cancel_index = nil
		event.selection = 1
		return
	end

	event.done = true

	table.insert(game.player.discovery_log, {
		title = event.type, text = result.message or event.message,
		floor = game.floor, region = game.current_region.name,
	})
end

return M
