local Entities = require("engine.runtime.entities")
local Events = require("engine.runtime.events")
local Inspection = require("engine.runtime.inspection")
local POI = require("engine.runtime.poi")
local M = {}

function M.player_interact(game)
	local poi = game.nearby_poi or POI.near(game)
	if not poi then
		return
	end

	-- Mark of Ash chain: check in shrine rooms
	if poi.poi
		and poi.poi.interaction
		and poi.poi.interaction.event_type
	then
		local et = poi.poi.interaction.event_type
		if string.find(et, "shrine") then
			if not game.player.discovery_flags.mark_seen
				and game.floor >= 2
				and game.floor <= 4
			then
				game.player.discovery_flags.mark_seen = true
				game.messages:push(
					"A strange symbol is carved into the stone. You do not recognize it."
				)
			elseif game.player.discovery_flags.mark_seen
				and not game.player.discovery_flags.mark_recognized
				and game.floor >= 6
				and game.floor <= 8
			then
				game.player.discovery_flags.mark_recognized = true
				game.messages:push(
					"The same symbol. You've seen this before."
				)
			end
		end
	end

	local event_type = POI.activate(poi)
	if not event_type then
		return
	end

	game.active_poi = poi
	game:start_event(event_type,poi)
end

function M.player_inspect(game)
	local poi = game.nearby_poi or POI.near(game)
	if not poi or not poi.poi.inspect then
		if game.room and game.room.observation then game.messages:push(game.room.observation) end
		return
	end

	Inspection.inspect(game, poi)
end

function M.start_event(game, event_type, poi)
	game.event = assert(Events.start(event_type, poi, game.flavor,game))
	game.scene:set("event")
end

function M.update_event(game, action)
	local ev = game.event

	if not ev then
		game.scene:set("explore")
		return
	end

	if ev.done then
		local result = ev.result

		if game.active_poi and not ev.cancelled then
			POI.complete(game.active_poi)
		end
		game.active_poi = nil
		game.nearby_poi, game.nearby_count = POI.near(game)

		game.event = nil
		game.scene:set("explore")

		if result and result.combat then
			game:start_combat(Entities.new_enemy(game.player,Entities.random_archetype(game.rng.events)))
			return
		end

		if result and result.message then
			game.messages:push(result.message)
		end

		return
	end

	if not action then
		return
	end

	if action == "up" then
		if ev.selection then
			ev.selection = math.max(
				1,
				ev.selection - 1
			)
		end

	elseif action == "down" then
		if ev.selection and ev.options then
			ev.selection = math.min(
				#ev.options,
				ev.selection + 1
			)
		end

	elseif action == "confirm" then
		Events.resolve(game, ev, ev.selection)
	elseif action == "cancel" then
		if ev.cancel_index then
			Events.resolve(game, ev, ev.cancel_index)
		end
	end
end

return M
