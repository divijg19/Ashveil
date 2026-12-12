local UI = require("render.ui")
local Variants = require("engine.runtime.variants")
local Knowledge = require("systems.knowledge")
local Combat = require("systems.combat")
local Settings = require("core.settings")
local Equipment = require("engine.runtime.equipment")
local g = love.graphics
local M = {}

function M.draw(state)
	local c = state.combat
	local w, h = UI.dimensions()
	g.setColor(UI.ink)
	g.rectangle("fill", 0, 0, w, h)
	local width = math.min(w-64, 900)
	local x, y = math.floor((w-width)/2), math.floor((h-404)/2)-12
	local arch = c.enemy.archetype
	local variant = c.variant and Variants.def(c.variant)
	local name = variant and variant.name or c.enemy.display_name or UI.name(arch)
	local tier = UI.name(Knowledge.tier(state.player, arch))
	local trial = c.modifier and ("Trial: " .. UI.name(c.modifier) .. "    /    ") or ""
	local hidden = c.modifier == "shadows"
	local health = hidden and "Unknown" or ("%d / %d"):format(math.max(0,c.enemy_hp), c.enemy_max_hp)
	if not hidden and c.damage_feedback then health = health .. "   (" .. c.damage_feedback.text .. ")" end
	local p = state.player
	local capacity=Equipment.effective_max_vitality(p)
	local function bars(left,top,space)
		local col=math.floor((space-20)/2)
		local right=left+space-col
		local hero=("You   %d / %d"):format(c.player_hp,capacity)
		local foe="Enemy   "..health
		UI.label(hero,left,top,col,UI.sage,14)
		UI.label(foe,right,top,col,UI.ember,14,"right")
		local height=math.max(UI.height(hero,col,14),UI.height(foe,col,14))+4
		UI.health(left,top+height,col,c.player_hp,capacity,UI.sage)
		if not hidden then UI.health(right,top+height,col,c.enemy_hp,c.enemy_max_hp,UI.ember) end
		return height+20
	end
	local base = Combat.attack(p.stats,p.equipment_mods,p.stance)+(variant and p.equipment_mods.variant_damage or 0)
	local preview = ("Strike %d   ·   Block 1   ·   %s"):format(base,
		state.wound_anomaly_active and "Scout obscured" or ("Scout %+d"):format(Combat.reading(c,p)))
	local confirmed = c.insight_turns > 0 and c.enemy_intent
	local label = confirmed and ("Confirmed intent: " .. UI.name(confirmed) .. "   ·   Insight " .. c.insight_turns) or "Intent uncertain"
	if UI.compact then
		local rows = {
			{label,color=UI.sage},{c.tell or ""},{preview,color=UI.gold,size=14},
		}
		if c.last_result then rows[#rows+1] = {c.last_result} end
		rows[#rows+1]={trial..tier.." · "..UI.name(p.stance),color=UI.muted}
		if c.scout_observation then rows[#rows+1] = {c.scout_observation} end
		UI.page(name,rows,Settings.prompt("[A] Hit  [B] Brace  [S] Scout  [F] Flee  [J] Log"),bars)
		return true
	end
	UI.box(x,y,width,374)
	x,width=x+24,width-48
	UI.label(name,x,y+18,width/2,UI.gold,22)
	UI.label(trial..tier,x+width/2,y+23,width/2,UI.muted,15,"right")
	bars(x,y+53,width)
	local effects = {}
	if c.brace_active then table.insert(effects, "Braced") end
	if c.scout_bonus > 0 then table.insert(effects, "Scout +" .. c.scout_bonus) end
	UI.label(table.concat(effects, "   ·   "), x+width/2, y+98, width/2, UI.sage, 14, "right")
	UI.label("TELL", x, y+98, width, UI.sage, 13)
	UI.label(c.tell or "Watching for movement…", x, y+120, width)
	UI.label(label, x, y+164, width, confirmed and UI.gold or UI.muted)
	local column = math.floor(width*0.48)
	UI.label("LAST SCOUT", x, y+210, column, UI.sage, 13)
	UI.label(c.scout_observation or "Scout to study this enemy. Brace first to improve your next reading.",
		x, y+235, column)
	UI.label("LEARNED FACTS", x+width-column, y+210, column, UI.sage, 13)
	local facts = {}
	local entry = state.player.knowledge[arch]
	for _, fact in pairs(entry.facts) do
		if fact.discovered then table.insert(facts, fact.text) end
	end
	table.sort(facts)
	UI.label(#facts == 0 and "None recorded." or table.concat(facts, "\n"), x+width-column, y+235, column)
	UI.label(preview,x,y+341,width,UI.sage,14)
end

return M
