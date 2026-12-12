local Equipment = require("engine.runtime.equipment")
local Preparation = require("systems.preparation")
local UI = require("render.ui")
local M = {}

function M.draw(state)
	local p, prep = state.player, state.preparation_state
	local comparison, stats = Preparation.compare(p,prep)
	local footer = "[Arrows] Edit   [R] Reset   [Enter] Apply   [Esc] Back"
	local rows = {}
	local x,y,w
	if not UI.compact then
		x, y, w = UI.panel("Preparation",footer,math.min(960,UI.dimensions()-56),540)
		UI.label(state.current_region.name .. "  /  Floor " .. state.floor, x, y, w, UI.sage, 17)
		UI.label(state.current_region.desc, x, y+26, w, UI.muted)
	end
	local detail
	for i, slot in ipairs({"weapon", "charm", "stance"}) do
		local item = Equipment.find_instance(p, prep[slot])
		local def = item and Equipment.def(item.id)
		local value = def and def.name or "Empty"
		local desc = def and def.desc or "Nothing equipped in this slot."
		if slot == "stance" then
			value, desc = UI.name(prep.stance), Preparation.descriptions[prep.stance]
		end
		local selected = prep.cursor == i
		if selected then detail = desc end
		if selected and #prep.choices[slot] > 1 then value = "<   " .. value .. "   >" end
		rows[i] = {UI.name(slot)..":  "..value,key=i,selected=selected}
		if not UI.compact then
			local ry = y + 67 + (i-1)*35
			UI.row(UI.name(slot), x, ry, w, selected,i)
			UI.label(value, x+210, ry+6, w-232, selected and UI.gold or UI.text)
		end
	end
	local preview = ("Max Vitality %d    Attack %d    Scout %+d    Veil %+d    Gold +%d%%    Variant %+d"):format(
		stats.vitality,stats.attack,stats.scout,stats.veil,stats.gold,stats.variant)
	local color = p.stats.vitality > stats.vitality and UI.ember or UI.gold
	if UI.compact then
		rows[4],rows[5],rows[6] = {detail},{comparison,color=color},{preview,color=UI.sage}
		return UI.page("Preparation · "..state.current_region.name,rows,footer)
	end
	UI.label(detail, x, y+183, w, UI.muted)
	UI.label("LOADOUT PREVIEW", x, y+238, w, UI.sage, 13)
	UI.label(preview,x,y+266,w)
	UI.label(comparison,x,y+318,w,color)
end

return M
