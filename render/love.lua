local UI = require("render.ui")
local Equipment = require("engine.runtime.equipment")
local explore = require("render.explore")
local combat = require("render.combat")
local transition = require("render.transition")
local event = require("render.event")
local character = require("render.character")
local Pages = require("systems.pages")
local links = require("render.pages")
local inventory = require("render.inventory")
local journal = require("render.journal")
local Archetypes = require("world.archetypes")
local Settings = require("core.settings")
local preparation = require("render.preparation")
local pause = require("render.pause")
local g = love.graphics
local M = {}

function M.diagnostics(s)
	local stats = g.getStats()
	local line = ("%d FPS  /  %.2f ms  /  %d draws  /  %.1f MiB\n%s F%d   %d visible   %d enemies   %d props"):format(
		love.timer.getFPS(),
		love.timer.getAverageDelta() * 1000,
		stats.drawcalls,
		collectgarbage("count") / 1024,
		s.scene:get(),
		s.floor,
		s.visible_entries,
		#s.enemies,
		#s.props
	)
	UI.box(14, 78, 376, 78, UI.ink)
	UI.label(line .. "\nSeed " .. s.seed, 26, 90, 352, UI.sage, 14)
end

local function header(s, w)
	local p = s.player
	g.setColor(UI.ink)
	g.rectangle("fill", 0, 0, w, 64)
	UI.label(("FLOOR %02d   /   %s"):format(s.floor, s.current_region.name), 20, 11, w / 2, UI.gold)
	if s.combat then
		UI.label("Stance · " .. UI.name(p.stance), 20, 36, w / 2, UI.sage)
	else
		UI.label(
			("Vitality %d / %d     ·     %s"):format(
				p.stats.vitality,
				Equipment.effective_max_vitality(p),
				UI.name(p.stance)
			),
			20,
			36,
			w / 2
		)
		UI.meter(20, 57, math.min(250, w / 3), p.stats.vitality, Equipment.effective_max_vitality(p))
	end
	UI.label(
		("Gold %d     ·     Shards %d"):format(p.gold, p.veil_shards),
		w / 2,
		11,
		w / 2 - 20,
		UI.text,
		15,
		"right"
	)
	local status = s.anomaly and UI.name(s.anomaly.type) .. " anomaly" or ""
	if status == "" and s.scene:is("explore") and s.room then
		local room = s.room
		local definition = Archetypes[room.type]
		status = (room.echo and "Echo · " or "") .. UI.name(room.type)
		if definition then
			status = status .. "  /  " .. definition.mood
		end
	end
	if s.wound_anomaly_active then
		status = "Wound  /  Scouting obscured"
	end
	UI.label(status, w / 2, 36, w / 2 - 20, (s.wound_anomaly_active or s.anomaly) and UI.ember or UI.sage, 14, "right")
end

function M.prompts(s)
	if s.message_panel:has_active() then
		return "[Enter / Space / Click] Continue"
	end
	if s.scene:is("combat") then
		return Settings.prompt("[A] Attack     [B] Brace     [S] Scout     [F] Flee     [J] Journal     [Esc] Pause")
	end
	if s.scene:is("event") then
		return "[Up / Down] Select     [Enter / Space] Confirm" .. (s.event.cancel_index and "     [Esc] Leave" or "")
	end
	if Settings.hints == "Off" then
		return "[F1] Help     [Esc] Pause"
	end
	local p = s.player
	local controls = "[WASD] Move   "
		.. links(p)
		.. (Pages.gear(p) and "   [P] Prepare" or "")
		.. (Pages.journal(p) and "   [J] Journal" or "")
		.. "   [M] Map   [Esc] Pause"
	return Settings.prompt((controls:gsub("   ", "  ")))
end

local function context(s)
	local prompts = {}
	for _, e in ipairs(s.enemies) do
		if e.withdrawn then
			table.insert(prompts, "Pass the retreating foe this turn")
			break
		end
	end
	local poi = s.nearby_poi and s.nearby_poi.poi
	if poi then
		table.insert(prompts, UI.name(s.nearby_poi.type))
		if poi.interaction and poi.interaction.event_type then
			table.insert(prompts, "[E] " .. poi.interaction.action)
		end
		if poi.inspect then
			table.insert(prompts, "[F] Inspect")
		end
		if s.nearby_count > 1 then
			table.insert(prompts, "[Tab] Next")
		end
	end
	if (not poi or not poi.inspect) and s.room and s.room.observation and Settings.hints == "On" then
		table.insert(prompts, "[F] Study the room")
	end
	local items = s.player.inventory.consumables
	if (items.clarity or 0) > 0 and not s.player.clarity then
		table.insert(prompts, "[3] Clarity")
	end
	if (items.salt or 0) > 0 and s.wound_anomaly_active then
		table.insert(prompts, "[4] Salt")
	end
	if s.player.stats.vitality < Equipment.effective_max_vitality(s.player) then
		if (items.bandage or 0) > 0 then
			table.insert(prompts, "[1] Bandage × " .. items.bandage)
		end
		if (items.ration or 0) > 0 then
			table.insert(prompts, "[2] Ration × " .. items.ration)
		end
	end
	return Settings.prompt(table.concat(prompts, "    "))
end

local function footer(s, w, h)
	local msg = (s.scene:is("explore") or s.message_panel:has_active()) and s.message_panel:current()
	if s.combat and s.combat.last_result and not s.message_panel:has_active() then
		msg = { text = s.combat.last_result, alpha = 1 }
	end
	local hint = s.scene:is("explore") and not s.message_panel:has_active() and context(s) or ""
	local prompt = M.prompts(s)
	local top = h - UI.height(prompt, w - 32, 14) - 27
	g.setColor(UI.ink)
	g.rectangle("fill", 0, top, w, h - top)
	UI.label(prompt, 16, top + 13, w - 32, UI.muted, 14, "center")
	if hint ~= "" then
		local height = UI.height(hint, w - 32) + 14
		top = top - height
		g.setColor(UI.slate)
		g.rectangle("fill", 0, top, w, height)
		UI.label(hint, 16, top + 7, w - 32, UI.gold, 15, "center")
	end
	if msg then
		local width = math.min(w - 64, 820)
		local font = UI.font()
		local _, lines = font:getWrap(msg.text, width)
		local height = #lines * font:getHeight() + 28
		local x, y = math.floor((w - width) / 2), top - height - 10
		UI.box(x - 12, y, width + 24, height, UI.ink)
		UI.label(msg.text, x, y + 14, width, { 0.94, 0.91, 0.84, msg.alpha }, 15, "center")
	end
end

local function summary(s)
	local title = s.at_heart and "Heart Below   /   Descent complete" or "You died in the Veil"
	local footer = (s.at_heart and "[Enter] Continue     " or "") .. "[T] Same seed     [R] New run     [Esc] Title"
	local progress = s.progress
	local stats = ("%d turns · %d encounters · %d victories · %d retreats · %d Scouts"):format(
		progress.turns,
		progress.encounters,
		progress.victories,
		progress.retreats,
		progress.scouts
	)
	if s.history_error then
		stats = stats .. "\nChronicle could not be saved."
	end
	if UI.compact then
		local last = s.combat_log[#s.combat_log]
		return UI.page(
			title,
			{
				{ "Floor " .. s.floor .. " · " .. s.current_region.name .. " · Seed " .. s.seed },
				{
					"Gold "
						.. s.player.gold
						.. " · Shards "
						.. s.player.veil_shards
						.. " · Discoveries "
						.. #s.player.discovery_log,
				},
				{ stats },
				{
					s.at_heart and require("engine.runtime.expedition").ending(s.player.discovery_flags)
						or last and last.text
						or "",
				},
			},
			footer
		)
	end
	local x, y, w = UI.panel(title, footer, 720, 488)
	UI.label(stats, x, y + 272, w, UI.muted, 14)
	UI.label(("Floor %d   /   %s"):format(s.floor, s.current_region.name), x, y, w, UI.gold, 19)
	UI.label(
		("Gold %d      Veil shards %d      Relics %d"):format(
			s.player.gold,
			s.player.veil_shards,
			require("engine.runtime.relics").count(s.player)
		),
		x,
		y + 50,
		w
	)
	UI.label(("Discoveries %d      Seed %d"):format(#s.player.discovery_log, s.seed), x, y + 84, w, UI.muted)
	local flags = s.player.discovery_flags
	if s.at_heart then
		local ending = require("engine.runtime.expedition").ending(flags)
		UI.label(ending, x, y + 146, w, UI.sage, 17)
	elseif #s.combat_log > 0 then
		local last = s.combat_log[#s.combat_log]
		UI.label("Last encounter: " .. UI.name(last.title) .. "\n" .. last.text, x, y + 146, w, UI.muted)
	end
end

local function overlay(s, focus)
	if focus == "summary" then
		return summary(s)
	end
	if focus == "preparation" then
		return preparation.draw(s)
	end
	if focus == "inventory" or focus == "equipment" then
		return inventory.draw(s)
	end
	if focus == "journal" then
		return journal.draw(s)
	end
	if focus == "character" then
		return character.draw(s)
	end
	if focus == "pause" then
		return pause.draw(s)
	end
	local w, h = UI.dimensions()
	if focus == "message" and UI.compact then
		return UI.page(s.current_region.name, { { s.message_panel:current().text } }, "PgUp / PgDn · [Enter] Continue")
	end
	if UI.compact and focus == "explore" then
		local p = s.player
		g.setColor(UI.ink)
		g.rectangle("fill", 0, 0, w, 56)
		UI.label(
			("F%d · %s     Vitality %d/%d"):format(
				s.floor,
				s.current_region.name,
				p.stats.vitality,
				Equipment.effective_max_vitality(p)
			),
			12,
			6,
			w - 24,
			UI.gold,
			14
		)
		UI.label(
			UI.name(p.stance)
				.. "  ·  "
				.. (
					s.wound_anomaly_active and "Wound"
					or s.anomaly and UI.name(s.anomaly.type)
					or "Gold " .. p.gold .. " / Shards " .. p.veil_shards
				),
			12,
			29,
			w - 24,
			UI.sage,
			14
		)
		local msg = s.message_panel:current()
		local hint = context(s)
		if Settings.hints == "On" then
			local choices = links(p) .. (Pages.journal(p) and "   [J] Journal" or "") .. "   [M] Map"
			hint = (hint ~= "" and hint .. "\n" or "") .. Settings.prompt(choices)
		elseif hint == "" then
			hint = "[F1] Help   [Esc] Pause"
		end
		if msg then
			hint = msg.text .. "\n" .. hint
		end
		local height = UI.height(hint, w - 24, 14) + 16
		g.setColor(UI.ink)
		g.rectangle("fill", 0, h - height, w, height)
		return UI.label(hint, 12, h - height + 8, w - 24, UI.text, 14, "center")
	end
	if s.scene:is("combat") then
		if combat.draw(s) then
			return
		end
	else
		if s.scene:is("event") and event.draw(s) then
			return
		end
	end
	header(s, w)
	footer(s, w, h)
end

function M.draw(s, focus, diagnostics)
	if focus == "transition" then
		explore.draw(s)
		return transition.draw(s)
	end
	if focus == "explore" or focus == "event" or (focus == "message" and not s.scene:is("combat")) then
		explore.draw(s)
	end
	UI.begin(focus)
	overlay(s, focus)
	if diagnostics then
		M.diagnostics(s)
	end
	UI.finish()
end

return M
