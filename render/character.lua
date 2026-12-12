local UI = require("render.ui")
local Preparation = require("systems.preparation")
local Rewards = require("engine.runtime.rewards")
local links = require("render.pages")
local Pages = require("systems.pages")
local M = {}

local function overview(s,p,d)
	local stats=p.stats
	local rows=not UI.compact and {} or {
		{("Vitality %d / %d    ·    %s stance"):format(stats.vitality,d.vitality,UI.name(p.stance)),color=UI.sage,size=17},
		{Preparation.descriptions[p.stance]},
		{"ATTRIBUTES",color=UI.gold,size=13},
		{("Strength %d      Resolve %d      Perception %d"):format(stats.strength,stats.resolve,stats.perception)},
		{"COMBAT",color=UI.gold,size=13},
		{("Attack %d      Scout %+d      Variant damage %+d"):format(d.attack,d.scout,d.variant)},
		{("Veil Affinity %+d      Gold bonus %d%%"):format(d.veil,d.gold)},
	}
	if p.clarity then rows[#rows+1]={"Clarity · +4 on the next unobscured Scout.",color=UI.sage} end
	if p.buff_doubled then rows[#rows+1]={"Brazier · Next Vitality reward doubled this floor.",color=UI.sage} end
	if s.wound_anomaly_active then rows[#rows+1]={"Wound · Scout obscured.",color=UI.ember} end
	if #p.blessings>0 then
		rows[#rows+1]={"BLESSINGS",color=UI.gold,size=13}
		local counts={}
		for _,name in ipairs(p.blessings) do
			if not counts[name] then
				counts[name]={count=0}
				rows[#rows+1]=counts[name]
			end
			local row=counts[name]
			row.count=row.count+1
			row[1]=name.." × "..row.count
		end
	end
	return rows
end

local function stances(s,p)
	local rows={}
	for i,id in ipairs(Preparation.stances) do
		rows[i]={UI.name(id)..(p.stance==id and " · active" or "").."\n"..Preparation.descriptions[id],
			key=i,selected=i==s.character_sheet.selection}
	end
	return rows
end

local function details(_,p,d)
	local mods,stats=p.equipment_mods,p.stats
	local function breakdown(name,value,base,label,gear)
		return ("%s %d    ·    %s %d    Gear %+d    Stance %+d"):format(name,value,label,base,gear,value-base-gear)
	end
	return {
		{breakdown("Attack",d.attack,stats.strength,"Strength",mods.attack),color=UI.sage},
		{breakdown("Scout",d.scout,stats.perception,"Perception",mods.scout),color=UI.sage},
		{("Max Vitality %d    ·    Base %d    Gear %+d"):format(d.vitality,p.base_max_vitality,mods.vitality)},
		{("Resolve %d    ·    Tomb ambush risk %d%% before special discoveries."):format(stats.resolve,Rewards.ambush_chance(p))},
		{("Veil Affinity %+d    ·    Shards per solved seal: %d"):format(d.veil,1+d.veil)},
	}
end

local function dashboard(p,d,x,y,w)
	local col=math.floor((w-16)/2)
	local right=x+col+16
	UI.box(x,y,col,126)
	UI.box(right,y,col,126)
	UI.label("VITALITY",x+18,y+16,col-36,UI.muted,13)
	UI.label(p.stats.vitality.." / "..d.vitality,x+18,y+40,col-36,UI.sage,24)
	UI.health(x+18,y+88,col-36,p.stats.vitality,d.vitality,UI.sage)
	UI.label("ACTIVE STANCE",right+18,y+16,col-36,UI.muted,13)
	UI.label(UI.name(p.stance),right+18,y+40,col-36,UI.gold,20)
	UI.label(Preparation.descriptions[p.stance],right+18,y+74,col-36,UI.text,14)
	y=y+142
	local function column(left,title,items)
		UI.box(left,y,col,178)
		UI.label(title,left+18,y+16,col-36,UI.muted,13)
		for i,item in ipairs(items) do
			local top=y+46+(i-1)*30
			UI.label(item[1],left+18,top,col-116)
			UI.label(tostring(item[2]),left+col-94,top,76,UI.sage,15,"right")
		end
	end
	column(x,"ATTRIBUTES",{{"Strength",p.stats.strength},{"Resolve",p.stats.resolve},
		{"Perception",p.stats.perception},{"Veil Affinity",d.veil}})
	column(right,"EFFECTIVE STATS",{{"Attack",d.attack},{"Scout",("%+d"):format(d.scout)},
		{"Variant damage",("%+d"):format(d.variant)},{"Gold",d.gold.."%"}})
	return 334
end

local sections={overview,stances,details}
function M.draw(s)
	local p,section=s.player,s.character_sheet.section
	local names=Pages.sections
	local derived=Preparation.stats(p)
	local rows=sections[section](s,p,derived)
	local wide=section==1 and not UI.compact
	local function tabs(x,y,w)
		local width=math.floor(w/#names)
		for i,name in ipairs(names) do
			local left=x+(i-1)*width
			UI.hit(left,y,width,30,"section"..i)
			UI.label(name,left,y+3,width,section==i and UI.gold or UI.muted,14,"center")
			love.graphics.setColor(section==i and UI.gold or UI.line)
			love.graphics.rectangle("fill",left,y+26,width-3,2)
		end
		if wide then return 42+dashboard(p,derived,x,y+42,w) end
		return 42
	end
	local footer="[Tab] Section   "..(section==2 and "[Up / Down] Select   [Enter] Adopt   " or "")
	local nav=links(p,"character").."   [Esc] Close"
	if UI.font(13):getWidth(footer..nav)>UI.dimensions()-40 then footer=footer.."\n" end
	UI.page("Character",rows,footer..nav,tabs)
end

return M
