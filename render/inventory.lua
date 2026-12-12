local Equipment = require("engine.runtime.equipment")
local UI = require("render.ui")
local Preparation = require("systems.preparation")
local Consumables = require("engine.runtime.consumables")
local links = require("render.pages")
local M = {}

function M.draw(state)
	local p, selected = state.player, state.inventory_state.cursor
	local bag = p.inventory
	local view = state.inventory_state
	local nav=links(p,view.page).."   [Esc] Close"
	if view.page=="inventory" then
		local rows = {}
		local footer=nav
		for i,entry in ipairs(view.entries) do
			local id=entry.supply
			local text=entry.title
			if id then
				local def=Consumables.def(id)
				text=("%s × %d   ·   %s"):format(def.name,Consumables.count(p,id),def.desc)
				if i==selected then
					footer="[Enter] Use   "..footer
					if view.note then text=text.."\n"..view.note end
				end
			elseif i==selected then
				text=text.."\n"..entry.text
			end
			rows[i]={text,selected=i==selected,key=i}
		end
		if #rows>1 then
			local browse="[Up / Down] Browse"
			footer=browse..(UI.font(13):getWidth(browse.."   "..footer)>UI.dimensions()-40 and "\n" or "   ")..footer
		end
		table.insert(rows,1,{("Gold %d    ·    Veil shards %d"):format(p.gold,p.veil_shards),color=UI.sage})
		return UI.page("Inventory · Vitality "..p.stats.vitality.." / "..Equipment.effective_max_vitality(p),rows,footer)
	end
	local item = bag.equipment[selected]
	local def = Equipment.def(item.id)
	local current = Equipment.equipped_instance(p, def.kind)
	local footer = "[Up / Down] Browse   "..(current==item and "[U] Unequip" or "[E] Equip").."   "..nav
	local draft = {weapon=p.equipment.weapon,charm=p.equipment.charm,stance=p.stance}
	draft[def.kind] = current ~= item and item.instance_id or nil
	local comparison,stats = Preparation.compare(p,draft)
	local function worn(slot)
		local inst=Equipment.equipped_instance(p,slot)
		return inst and Equipment.def(inst.id).name or "Empty"
	end
	local slots="Weapon: "..worn("weapon").."    ·    Charm: "..worn("charm")
	if UI.compact then
		return UI.page(("Equipment · %d / %d"):format(selected,#bag.equipment),{
			{def.name..(current==item and " · worn" or ""),color=UI.gold},
			{comparison,color=stats.vitality<p.stats.vitality and UI.ember or UI.sage},
			{def.desc},{slots},{def.inspect.."\n"..(item.source or ""),color=UI.muted}},footer)
	end
	local x, y, w = UI.panel("Equipment",footer,math.min(960,UI.dimensions()-56),550)
	UI.label(slots,x,y,w,UI.sage)
	UI.label("OWNED", x, y+48, w, UI.muted, 13)
	local first = math.max(1, selected-8)
	for i = first, math.min(first+8, #bag.equipment) do
		local inst = bag.equipment[i]
		local def = Equipment.def(inst.id)
		local worn = p.equipment[def.kind] == inst.instance_id
		UI.row(def.name .. (worn and "  ·  worn" or ""), x, y+76+(i-first)*32, 280, i == selected,i)
	end
	local rx, rw = x+310, w-310
	UI.label(UI.name(def.kind) .. "  /  " .. def.name, rx, y+48, rw, UI.gold, 17)
	UI.label(def.desc, rx, y+86, rw)
	UI.label(def.inspect, rx, y+144, rw, UI.muted)
	UI.label(("Floor %s · %s\n%s"):format(item.floor or "?", item.region or "Unknown", item.source or ""), rx, y+205, rw)
	UI.label("Equipped: " .. (current and Equipment.def(current.id).name or "Empty"), rx, y+268, rw, UI.gold)
	UI.label(comparison,rx,y+314,rw,stats.vitality<p.stats.vitality and UI.ember or UI.sage)
	UI.label(("%d / %d"):format(selected,#bag.equipment),x,y+376,270,UI.muted,14)
end

return M
