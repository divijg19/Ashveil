local Journal = require("systems.journal")
local UI = require("render.ui")
local g = love.graphics
local M = {}

local function routeLabel(j)
	if not j.routing then return "[R] Trace route" end
	if not j.path then return "No surveyed route" end
	if #j.path==0 then return "In reach" end
	return ("%d steps · %s first"):format(#j.path,UI.name(j.path[#j.path].direction))
end

local function terrain(s,left,y,scale)
	local function dot(tx, ty, color, size)
		g.setColor(color)
		g.circle("fill", left+(tx-0.5)*scale, y+(ty-0.5)*scale, size)
	end
	g.setColor(UI.muted)
	for ty, row in pairs(s.explored) do
		for tx in pairs(row) do
			g.rectangle("fill", left+(tx-1)*scale, y+(ty-1)*scale, scale*0.8, scale*0.8)
		end
	end
	local j = s.journal
	local target = j.entries[j.cursor]
	for _,tile in ipairs(j.path or {}) do dot(tile.x,tile.y,UI.sage,2) end
	for i, item in ipairs(j.entries) do
		UI.hit(left+(item.x-0.5)*scale-5,y+(item.y-0.5)*scale-5,10,10,i)
		if item.title == "stairs" then
			local cx, cy = left+(item.x-0.5)*scale, y+(item.y-0.5)*scale
			g.setColor(UI.gold)
			g.polygon("fill", cx-6,cy, cx,cy-6, cx+6,cy, cx,cy+6)
		elseif item.title=="pin" then
			dot(item.x,item.y,UI.text,8)
		else
			dot(item.x, item.y, UI.ember, 3)
		end
	end
	dot(s.player.x, s.player.y, UI.ink, 7)
	dot(s.player.x, s.player.y, UI.sage, 5)
	if target then
		g.setColor(UI.text)
		g.circle("line", left+(target.x-0.5)*scale, y+(target.y-0.5)*scale, 10)
	end
end

local function map(s,x,y,w)
	local scale = math.min(4,math.floor(320 / #s.map))
	terrain(s,x+math.floor((w-#s.map[1]*scale)/2),y,scale)
	local j=s.journal
	local target=j.entries[j.cursor]
	local stairs = j.entries[1] and j.entries[1].title == "stairs"
	UI.label("YOU", x, y+24, 136, UI.sage, 14)
	UI.label(stairs and "STAIRS" or "Stairs not found", x, y+52, 150, stairs and UI.gold or UI.muted, 14)
	UI.label("OPEN FINDS", x, y+80, 136, UI.ember, 14)
	UI.label(("Floor %d\n%s"):format(s.floor, s.current_region.name), x, y+108, 144, UI.text)
	UI.label("Only surveyed passages are shown.", x, y+212, 140, UI.muted)
	UI.label(s.pin and "[P] Clear pin" or "[P] Pin here",x,y+280,148,UI.sage,14)
	if target then
		local rx = x+w-156
		UI.label(("TARGET   %d / %d"):format(j.cursor, #j.entries), rx, y+24, 156, UI.muted, 14)
		UI.label(UI.name(target.title), rx, y+54, 156, UI.gold)
		local dx, dy = target.x-s.player.x, target.y-s.player.y
		local offsets = {}
		if dx ~= 0 then table.insert(offsets, (dx < 0 and "Left " or "Right ") .. math.abs(dx)) end
		if dy ~= 0 then table.insert(offsets, (dy < 0 and "Up " or "Down ") .. math.abs(dy)) end
		UI.label(#offsets == 0 and "Underfoot" or "Grid offset\n" .. table.concat(offsets, "\n"), rx, y+120, 156)
		UI.label(routeLabel(j),rx,y+214,156,UI.sage)
		UI.label("Moving enemies are not shown.",rx,y+265,156,UI.muted,13)
	end
end

function M.draw(s)
	local j = s.journal
	if UI.compact then
		local item = j.entries[j.cursor]
		local rows = {}
		if j.tab==5 then
			local w,h=UI.dimensions()
			local scale=math.min(4,math.floor((h-88)/#s.map),math.floor((w-188)/#s.map[1]))
			local left=12
			local top=48
			love.graphics.clear(UI.ink)
			UI.label(("Map · Floor %d"):format(s.floor),left,10,w-24,UI.gold,19)
			terrain(s,left,top,scale)
			local rx=left+#s.map[1]*scale+14
			local rw=w-rx-12
			UI.label(item and UI.name(item.title) or "No surveyed finds",rx,top,rw,UI.gold)
			UI.label(("Target %d / %d"):format(item and j.cursor or 0,#j.entries),rx,top+40,rw,UI.muted,13)
			if item then UI.label(routeLabel(j),rx,top+64,rw,UI.sage,14) end
			UI.label("You · green dot\nStairs · diamond\nFinds · red dots",rx,top+115,rw,UI.muted,13)
			UI.label("[Arrows] Browse   [R] Route   [P] Pin   [Esc] Close",12,h-28,w-24,UI.muted,13)
			return
		end
		if item then
			rows[1] = {("%d / %d    %s"):format(j.cursor,#j.entries,UI.name(item.title)),color=UI.gold}
			rows[2] = {item.text}
		else rows[1] = {"Nothing recorded yet."} end
		return UI.page("Journal · "..Journal.tabs[j.tab],rows,"[Left / Right] Section   [Up / Down] Browse   [Esc] Close")
	end
	local footer=#j.tabs>1 and "[Left / Right] Section      [Up / Down] Browse      [Esc] Close" or "[Up / Down] Browse      [Esc] Close"
	local x, y, w = UI.panel(#j.tabs>1 and "Run journal" or "Survey",footer,744,530)
	local span = math.floor(w/#j.tabs)
	for index, i in ipairs(j.tabs) do
		local title=Journal.tabs[i]
		local left = x+(index-1)*span
		UI.hit(left,y,span-2,30,"tab"..i)
		if j.tab==i then
			g.setColor(UI.gold)
			g.rectangle("fill",left+8,y+28,span-18,2)
		end
		UI.label(title,left,y+6,span-2,j.tab==i and UI.gold or UI.muted,14,"center")
	end
	y = y+52
	if j.tab == 5 then return map(s, x, y, w) end
	local item = j.entries[j.cursor]
	if not item then
		UI.label("Nothing recorded yet.", x, y+50, w, UI.muted, 16, "center")
		return
	end
	local first = math.max(1, j.cursor-8)
	for i = first, math.min(#j.entries, first+8) do
		UI.row(UI.name(j.entries[i].title), x, y+(i-first)*32, 254, j.cursor == i,i)
	end
	UI.label(("%d / %d"):format(j.cursor, #j.entries), x, y+300, 250, UI.muted, 14)
	x, w = x+288, w-288
	UI.label(UI.name(item.title), x, y+6, w, UI.gold, 19)
	if item.floor then
		UI.label(("Floor %d  /  %s"):format(item.floor, item.region or ""), x, y+42, w, UI.sage)
	end
	UI.label(item.text, x, y+80, w)
end

return M
