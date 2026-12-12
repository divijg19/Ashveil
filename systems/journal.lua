local Relics = require("engine.runtime.relics")
local Artifacts = require("engine.runtime.artifacts")
local Knowledge = require("systems.knowledge")
local Observation = require("world.observations")

local M = {tabs = {"Discoveries", "Bestiary", "Keepsakes", "Combat", "Map", "Mysteries"}}

local function sortedKeys(t)
	local keys = {}
	for k in pairs(t) do table.insert(keys, k) end
	table.sort(keys)
	return keys
end

function M.reveal(game)
	local p = game.player
	game.room = nil
	for _, room in ipairs(game.rooms) do
		if p.x >= room.x and p.x < room.x+room.w and p.y >= room.y and p.y < room.y+room.h then
			game.room = room
			if not room.visited then room.observation=Observation(game,room) end
			if room.echo and not room.visited then
				local text = room.observation
				game.messages:push_passive(text)
				table.insert(p.discovery_log, {
					title="Room echo", text=text, floor=game.floor, region=game.current_region.name,
				})
			end
			room.visited = true
			break
		end
	end
	for y = math.max(1,p.y-4), math.min(#game.map,p.y+4) do
		local row = game.explored[y] or {}
		game.explored[y] = row
		for x = math.max(1,p.x-4), math.min(#game.map[y],p.x+4) do
			if game.map[y][x] == "." then row[x] = true end
		end
	end
end

function M.entries(game, tab)
	local p, list = game.player, {}
	if tab == 1 or tab == 4 then
		local log = tab == 1 and p.discovery_log or game.combat_log
		for i = #log, 1, -1 do list[#list+1] = log[i] end
	elseif tab == 6 then
		local f = p.discovery_flags
		local function clue(title,visible,complete,hint,ending)
			if visible or complete then
				list[#list+1] = {title=title,text=complete and "Resolved\n\n"..ending or "Open clue\n\n"..hint}
			end
		end
		clue("Broken Prayer",f.prayer_hint,f.prayer_truth,
			f.prayer_hint_received and "A tomb in the Lower Veil holds the missing verse." or "Find an altar that remembers the prayer.",
			"The missing verse can release the watch.")
		clue("Mark of Ash",f.mark_seen,f.mark_complete,
			f.mark_recognized and "The Sentinel carries the answer. Search its remains." or "Look for the same symbol in the Deep Veil.",
			"You recovered Messorem Cinis.")
		clue("Missing Pilgrim",f.pilgrim_route,f.pilgrim_end,"Follow the river east in the Lower Veil.",
			f.pilgrim_found and "The pilgrim escaped." or "The trail ended at a sinkhole.")
		clue("Ilen",f.vow=="memory",f.echo_name,"Offer the name at the Echo Chamber lectern.","The lectern answered you.")
		clue("Last Watch",f.bell,f.watch_end,"Remember low, high, low at the buried tower.",
			f.watch_kept and "You can release the watch." or "The keeper has left.")
	elseif tab == 5 then
		local function mark(point, title)
			local row = game.explored[point.y]
			if row and row[point.x] then
				local dx, dy = point.x-p.x, point.y-p.y
				list[#list+1] = {title=title, x=point.x, y=point.y, distance=math.abs(dx)+math.abs(dy),
					adjacent=point.poi~=nil}
			end
		end
		mark(game.exit, "stairs")
		if game.pin then mark(game.pin,"pin") end
		for _, prop in ipairs(game.props) do
			local poi = prop.poi
			if poi and poi.state == "active" and (not prop.inspected or (poi.interaction and poi.interaction.event_type)) then
				mark(prop, prop.type)
			end
		end
		table.sort(list, function(a,b)
			if (a.title == "stairs") ~= (b.title == "stairs") then return a.title == "stairs" end
			if a.distance ~= b.distance then return a.distance < b.distance end
			if a.y ~= b.y then return a.y < b.y end
			if a.x ~= b.x then return a.x < b.x end
			return a.title < b.title
		end)
	elseif tab == 2 then
		for _, id in ipairs(sortedKeys(p.knowledge)) do
			local entry = p.knowledge[id]
			if entry.encounters > 0 then
				local facts = {}
				for _, fact in pairs(entry.facts) do
					if fact.discovered then table.insert(facts, fact.text) end
				end
				table.sort(facts)
				local body = #facts == 0 and "Scout this enemy to learn its habits." or table.concat(facts, "\n\n")
				list[#list+1] = {title=id, text=("%s  /  Encounters: %d\n\n%s"):format(
					Knowledge.tier(p,id), entry.encounters, body)}
			end
		end
	elseif tab == 3 then
		for _, id in ipairs(sortedKeys(p.relics)) do
			local def = Relics.def(id)
			list[#list+1] = {title=def.name, text=def.desc .. "\n\n" .. def.artifact}
		end
		for _, id in ipairs(sortedKeys(p.inventory.artifacts)) do
			local a = p.inventory.artifacts[id]
			local def = Artifacts.def(id)
			list[#list+1] = {title=def.name, text=def.desc .. "\n\n" .. (a.source or ""), floor=a.floor, region=a.region}
		end
		for _, id in ipairs(sortedKeys(p.inventory.key_items)) do
			list[#list+1] = {title=id, text="Key item"}
		end
	end
	return list
end

function M.open(game, tab)
	local tabs,contents={},{}
	for i in ipairs(M.tabs) do
		local entries=M.entries(game,i)
		if i==5 or #entries>0 then
			tabs[#tabs+1]=i
			contents[i]=entries
		end
	end
	if not contents[tab] then tab=tabs[1] end
	game.journal = {tab=tab,tabs=tabs,cursor=1,entries=contents[tab]}
end

function M.select(game,cursor)
	local j=game.journal
	j.cursor=math.max(1,math.min(#j.entries,cursor))
	j.path=nil
	if j.tab==5 and j.routing and j.entries[j.cursor] then
		j.path=require("systems.route")(game,j.entries[j.cursor],game.explored)
	end
end

function M.update(game, action)
	local journal = game.journal
	if action == "close" then
		game.journal = nil
	elseif action == "left" or action == "right" then
		for i,tab in ipairs(journal.tabs) do
			if tab==journal.tab then
				local nextIndex=(i-1+(action=="right" and 1 or -1))%#journal.tabs+1
				return M.open(game,journal.tabs[nextIndex])
			end
		end
	elseif action == "up" or action == "down" then
		local nextRow = journal.cursor + (action == "down" and 1 or -1)
		M.select(game,nextRow)
	elseif action=="route" and journal.tab==5 then
		journal.routing=not journal.routing
		M.select(game,journal.cursor)
	elseif action=="pin" and journal.tab==5 then
		if game.pin then game.pin=nil else game.pin={x=game.player.x,y=game.player.y} end
		journal.entries=M.entries(game,5)
		local cursor=1
		for i,entry in ipairs(journal.entries) do if entry.title=="pin" then cursor=i end end
		M.select(game,cursor)
	end
end

return M
