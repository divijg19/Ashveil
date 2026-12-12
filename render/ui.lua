local g = love.graphics
local Settings = require("core.settings")
local UI = {
	ink = {0.055, 0.061, 0.081},
	slate = {0.105, 0.12, 0.145},
	line = {0.26, 0.29, 0.33},
	text = {0.94, 0.91, 0.84},
	muted = {0.73, 0.76, 0.79},
	gold = {1, 0.79, 0.49},
	sage = {0.60, 0.85, 0.76},
	ember = {1, 0.58, 0.47},
}
local fonts = {}
local scale, offset, scroll, maximum = 1, 0, 0, 0
local hits, screen, lastSelected, previousTitle = {}, nil, nil, nil
local normal = {ink=UI.ink, slate=UI.slate, line=UI.line, muted=UI.muted, text=UI.text}
local contrast = {ink={0,0,0}, slate={0.06,0.06,0.06}, line={0.7,0.7,0.7}, muted={0.94,0.94,0.94}, text={1,1,1}}

function UI.dimensions()
	local w,h = g.getDimensions()
	return math.max(400,math.floor(w/scale+0.001)), math.max(300,math.floor(h/scale+0.001))
end

function UI.begin(focus)
	local w,h = g.getDimensions()
	local desired = Settings.scale == "Auto" and math.max(1,math.floor(math.min(w/960,h/700)*4)/4)
		or Settings.scale/100
	scale = math.min(desired, 2)
	if screen ~= focus then scroll,lastSelected = 0,nil end
	UI.frame = (UI.frame or 0)+1
	local width,height = UI.dimensions()
	UI.compact = width < 800 or height < 600
	maximum = 0
	screen, hits = focus, {}
	for k,v in pairs(Settings.contrast == "On" and contrast or normal) do UI[k] = v end
	offset = math.min(scroll,maximum)
	g.push("all")
	g.scale(scale)
end

function UI.finish()
	if maximum > 0 then
		local w,h = g.getDimensions()
		g.origin()
		g.setColor(UI.sage)
		local ratio = h/(h+maximum*scale)
		g.rectangle("fill",w-5,offset*scale*ratio,4,h*ratio)
	end
	g.pop()
end

-- A single reading column for enlarged interfaces. Measure before drawing so
-- a changed selection is visible on the same frame, including after resize.
function UI.page(title,rows,footer,header)
	local w,h = UI.dimensions()
	local width = math.min(w-40,780)
	local x = math.floor((w-width)/2)
	if previousTitle~=title then scroll,lastSelected,previousTitle=0,nil,title end
	local top = UI.height(title,width,19)+22
	local bottom = h-UI.height(footer,width,13)-20
	g.setColor(UI.ink)
	g.rectangle("fill",0,0,w,h)
	if header then top=top+header(x,top,width) end
	local total, selected = 0
	for i,row in ipairs(rows) do
		row.y = total
		row.padding = row.key and 7 or 3
		row.h = UI.height(row[1],width-24,row.size or 15)+row.padding*2
		total = total+row.h+4
		if row.selected then selected = i end
	end
	maximum = math.max(0,total-(bottom-top))
	if selected and lastSelected ~= selected then
		local row = rows[selected]
		scroll = math.min(row.y,math.max(scroll,row.y+row.h-bottom+top))
	end
	lastSelected = selected
	offset = math.max(0,math.min(scroll,maximum))
	scroll = offset
	UI.label(title,x,10,width,UI.gold,19)
	if maximum>0 and UI.font(19):getWidth(title)<width-110 then
		UI.label("PgUp / PgDn",x+width-106,13,106,UI.muted,13,"right")
	end
	g.setScissor(0,math.ceil(top*scale),math.ceil(w*scale),math.floor((bottom-top)*scale))
	for _,row in ipairs(rows) do
		local y = top+row.y-offset
		if y+row.h > top and y < bottom then
			if row.selected or row.key then
				g.setColor(row.selected and UI.line or UI.slate)
				g.rectangle("fill",x,y,width,row.h,4)
				if row.selected then
					g.setColor(UI.gold)
					g.rectangle("fill",x,y+3,3,row.h-6)
				end
			end
			if row.key then
				local first = math.max(y,top)
				UI.hit(x,first,width,math.min(bottom,y+row.h)-first,row.key)
			end
			local font = UI.font(row.size)
			local _,lines = font:getWrap(row[1],width-24)
			for i,line in ipairs(lines) do
				local baseline = y+row.padding+(i-1)*font:getHeight()
				if baseline>=top and baseline+font:getHeight()<=bottom then
					UI.label(line,x+12,baseline,width-24,row.selected and UI.gold or row.color,row.size)
				end
			end
		end
	end
	g.setScissor()
	UI.label(footer,x,bottom+8,width,UI.muted,13,"center")
end

function UI.health(x,y,w,value,capacity,color)
	local count=math.min(capacity,math.floor(w/8))
	local gap=count>24 and 1 or 2
	local fill=math.max(0,math.min(count,value*count/capacity))
	for i=1,count do
		local left=math.floor((i-1)*w/count)
		local width=math.floor(i*w/count)-left-gap
		g.setColor(UI.line)
		g.rectangle("fill",x+left,y,width,10)
		local fraction=math.min(1,fill-i+1)
		if fraction>0 then
			g.setColor(color)
			g.rectangle("fill",x+left,y,math.max(1,math.floor(width*fraction)),10)
		end
	end
end

function UI.pan(delta)
	scroll = math.max(0,math.min(maximum,scroll+delta))
end

function UI.hit(x,y,w,h,key)
	hits[#hits+1] = {x=x,y=y,w=w,h=h,key=key}
end

function UI.click(focus,x,y)
	if focus ~= screen then return end
	x,y = x/scale,y/scale
	for i=#hits,1,-1 do
		local b = hits[i]
		if x>=b.x and y>=b.y and x<b.x+b.w and y<b.y+b.h then return b.key end
	end
end

local aliases = {enter="return",esc="escape",tab="tab",delete="delete"}
local function promptHits(text,x,y,width,font,align)
	local _,lines=font:getWrap(text,width)
	for lineNo,line in ipairs(lines) do
		local left=x
		if align=="center" then left=x+(width-font:getWidth(line))/2
		elseif align=="right" then left=x+width-font:getWidth(line) end
		local pos=1
		while true do
			local first,last,key=line:find("%[([%w.]+)%]",pos)
			if not first then break end
			pos=last+1
			local action=aliases[key:lower()] or (key:match("^[A-Z0-9.]$") or key:match("^F%d+$")) and key:lower()
			if action then
				local limit=(line:find("%[",pos) or #line+1)-1
				local start=left+font:getWidth(line:sub(1,first-1))
				local size=font:getWidth(line:sub(first,limit):gsub("%s+$",""))
				UI.hit(start,y+(lineNo-1)*font:getHeight()-4,size,font:getHeight()+8,action)
			end
		end
	end
end

function UI.height(text,width,size)
	local font = UI.font(size)
	local _,lines = font:getWrap(text,width)
	return math.max(1,#lines)*font:getHeight()
end

function UI.meter(x,y,w,value,max)
	g.setColor(UI.line)
	g.rectangle("fill",x,y,w,4)
	g.setColor(value*3 <= max and UI.ember or UI.sage)
	g.rectangle("fill",x,y,w*math.max(0,math.min(1,value/max)),4)
end

function UI.font(size)
	size = size or 15
	local dpi = math.max(1,math.ceil(scale*love.window.getDPIScale()))
	local key = size*100+dpi
	if not fonts[key] then fonts[key] = g.newFont(size,"normal",dpi) end
	return fonts[key]
end

function UI.label(text, x, y, width, color, size, align)
	local font = UI.font(size)
	if text:find("[",1,true) and not g.getScissor() then
		promptHits(text,x,y,width,font,align)
	end
	g.setColor(color or UI.text)
	g.printf(text, font, math.floor(x), math.floor(y), width, align or "left")
end

function UI.name(id)
	return (id:gsub("_", " "):gsub("^%l", string.upper))
end

function UI.box(x, y, w, h, fill)
	g.setColor(fill or UI.slate)
	g.rectangle("fill", x, y, w, h, 5)
	g.setColor(UI.line)
	g.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 5)
end

function UI.panel(title, footer, width, height)
	local w, h = UI.dimensions()
	local x, y = math.floor((w-width)/2), math.floor((h-height)/2)
	g.setColor(UI.ink)
	g.rectangle("fill", 0, 0, w, h)
	UI.box(x, y, width, height)
	UI.label(title, x+26, y+20, width-52, UI.gold, 23)
	g.setColor(UI.line)
	g.rectangle("fill", x+26, y+64, width-52, 1)
	g.rectangle("fill", x+26, y+height-54, width-52, 1)
	UI.label(footer, x+26, y+height-36, width-52, UI.muted, 14, "center")
	return x+26, y+82, width-52
end

function UI.row(text, x, y, w, selected, key, height)
	height = height or 30
	if key then UI.hit(x,y,w,height,key) end
	if selected then
		g.setColor(UI.ink)
		g.rectangle("fill", x, y, w, height, 3)
		g.setColor(UI.gold)
		g.rectangle("fill", x, y+3, 3, height-6)
	end
	UI.label((selected and ">  " or "    ") .. text, x+10, y+6, w-16, selected and UI.gold or UI.text)
end

return UI
