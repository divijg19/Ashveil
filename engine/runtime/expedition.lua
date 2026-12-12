local Equipment = require("engine.runtime.equipment")
local Artifacts = require("engine.runtime.artifacts")
local Consumables = require("engine.runtime.consumables")
local Rewards = require("engine.runtime.rewards")
local M = {}

-- One optional encounter near each landing. No currency or clue gates stairs.
local route = {
	"waystation","pilgrim_note","outfitter","resonator","threshold_vow",
	"waystation","outfitter","keeper_bell","resonator","echo_record",
	"waystation","outfitter","pilgrim_rest","resonator","wound_font",
	"waystation","outfitter","last_watch","resonator","heart_choice",
}
local stock = {
	[3]={"pilgrims_staff","surveyors_knife","ash_charm"},
	[7]={"glass_rod","ember_ring","threaded_compass"},
	[12]={"tuning_fork","pilgrim_bell","hearth_stone"},
	[17]={"echo_sickle","ember_ring","hearth_stone"},
}

function M.place(game,room)
	local id = route[game.floor] or (game.floor%2==0 and "waystation" or "resonator")
	local point = {
		x=room.center.x+1,y=room.center.y,type=id,walkable=true,
		poi={state="active",interaction={event_type=id,action="Examine"},inspect=M.defs[id].message},
	}
	table.insert(game.props,1,point)
end

local function result(message) return {message=message} end

local function retry(event,text)
	event.message = text
	return {retry=true}
end

local function pay(game,event,kind,cost)
	local p = game.player
	if p[kind]<cost then
		event.message = ("Need %d %s. You have %d. Choose again or leave."):format(
			cost,kind:gsub("_"," "),p[kind])
		return false
	end
	p[kind] = p[kind]-cost
	return true
end

local function artifact(g,id,source)
	Artifacts.grant(g.player,id,g.floor,g.current_region.name,source)
end

M.defs = {
	waystation = {
		message="A lantern burns above a sealed medicine case. Take one parcel.",
		options={"Free ration · restore 1","Two bandages · 4 gold","Clarity · 3 gold","Veil salt · 1 shard","Leave"},
		cancel_index=5,
		resolve=function(g,e,c)
			local id = ({"ration","bandage","clarity","salt"})[c]
			local count = c==2 and 2 or 1
			if not pay(g,e,c==4 and "veil_shards" or "gold",({0,4,3,1})[c]) then return {retry=true} end
			Consumables.grant(g.player,id,count)
			return result(("%s × %d added to supplies. %s"):format(Consumables.def(id).name,count,Consumables.def(id).desc))
		end,
	},
	outfitter = {
		message="An outfitter's last display. Choose one piece. Equipment is added to inventory.",
		options={},cancel_index=4,
		prepare=function(g,e)
			e.options={}
			for i,id in ipairs(stock[g.floor]) do
				local def = Equipment.def(id)
				local effect=def.desc:match("^.-%.") or def.desc
				local price=i==1 and "Free" or "5 gold"
				if Equipment.has_id(g.player,id) then price="Already owned" end
				e.options[i]=def.name.." · "..price.." · "..effect
			end
			e.options[4]="Leave"
		end,
		resolve=function(g,e,c)
			local id = stock[g.floor][c]
			if Equipment.has_id(g.player,id) then return retry(e,"Already owned. Choose again or leave.") end
			if not pay(g,e,"gold",c==1 and 0 or 5) then return {retry=true} end
			Equipment.grant(g.player,id,g.floor,g.current_region.name,"Outfitter")
			return result(Equipment.def(id).name.." recovered. Equip it in inventory or preparation.")
		end,
	},
	pilgrim_note = {
		message="A pilgrim has scratched a route into the stair. Three steps east, then follow the river.",
		options={"Copy the route","Leave"},cancel_index=2,
		resolve=function(g)
			g.player.discovery_flags.pilgrim_route=true
			artifact(g,"route_scrap","Pilgrim's note")
			return result("A river runs beneath the Lower Veil. The pilgrim went east.")
		end,
	},
	pilgrim_rest = {
		message="A dry riverbed forks under an empty bedroll. Only one branch carries a trail.",
		options={"Follow the eastern branch","Follow the western branch","Leave"},cancel_index=3,
		resolve=function(g,e,c)
			local f=g.player.discovery_flags
			f.pilgrim_end=true
			if c==1 then
				f.pilgrim_found=true
				artifact(g,"reed_flute","Dry river")
				Consumables.grant(g.player,"bandage",2)
				return result("The pilgrim made it out. Two bandages and a reed flute remain.")
			end
			return result("The western bank ends in a sinkhole. "..Rewards.gold(g.player,4))
		end,
	},
	threshold_vow = {
		message="A figure in the mural offers a memory. The monolith offers warmth. Only one can travel with you.",
		options={"Remember the figure's name","Take warmth · gain 3 bandages","Leave"},cancel_index=3,
		resolve=function(g,e,c)
			g.player.discovery_flags.vow=c==1 and "memory" or "warmth"
			if c==1 then
				artifact(g,"name_stone","Threshold")
				return result("You hold the name Ilen. Speak it where the halls repeat.")
			end
			Consumables.grant(g.player,"bandage",3)
			return result("Three bandages warm your hands. The face fades.")
		end,
	},
	keeper_bell = {
		message="The watch bell rings low, high, then low again. Someone once stood here every night.",
		options={"Record the watch call","Leave"},cancel_index=2,
		resolve=function(g)
			g.player.discovery_flags.bell=true
			return result("The keeper's call: low, high, low. A tower waits in the Abyssal Veil.")
		end,
	},
	echo_record = {
		message="An empty lectern repeats every voice but yours. The Sentinel guards the next chamber.",
		options={"Offer the name from the Threshold","Listen to the Sentinel","Leave"},cancel_index=3,
		resolve=function(g,e,c)
			local f=g.player.discovery_flags
			if c==1 then
				if f.vow~="memory" then return retry(e,"The name was lost at the Threshold. You can still listen.") end
				f.echo_name=true
				Rewards.veil_shards(g.player,2)
				return result("Ilen answers from below. Two Veil shards settle on the lectern.")
			end
			return result("The Sentinel favors no single intent. Its stillness can hide recovery.")
		end,
	},
	resonator = {
		message="Three rings must total seven. The first bears two marks, the second three. Set the final ring.",
		options={"One mark","Two marks","Three marks","Leave"},cancel_index=4,
		prepare=function(g,e)
			e.answer=1+(g.floor%3)
			e.message=("The outer ring reads %d. The middle reads 3. Tune the last ring so all three total 7."):format(4-e.answer)
			if g.player.equipment_mods.veil_affinity>0 then e.message=e.message.." Your gear hums at "..e.answer.."." end
		end,
		resolve=function(g,e,c)
			if c~=e.answer then return result("The stone cracks. The chord falls silent.") end
			Rewards.veil_shards(g.player,1)
			return result("The rings settle into one note. +1 Veil shard.")
		end,
	},
	wound_font = {
		message="Crimson threads cloud your sight. Bind them to restore Scout for this floor, or accept the Wound.",
		options={"Bind the threads · 2 shards","Draw a bandage from the font","Leave"},cancel_index=3,
		resolve=function(g,e,c)
			if c==2 then
				Consumables.grant(g.player,"bandage")
				return result("One bandage recovered. The Wound remains.")
			end
			if not pay(g,e,"veil_shards",2) then return {retry=true} end
			g.wound_anomaly_active=false
			g.player.discovery_flags.bound_wound=true
			return result("The bleeding stops. Scout works again.")
		end,
	},
	last_watch = {
		message="A bell tower stands below the earth. Reconstruct the keeper's call.",
		options={"Low, low, high","Low, high, low","High, low, high","Leave"},cancel_index=4,
		resolve=function(g,e,c)
			local f=g.player.discovery_flags
			f.watch_end=true
			if c~=2 then return result("Footsteps leave the tower. The watch is over.") end
			f.watch_kept=true
			Consumables.grant(g.player,"clarity")
			return result("A second bell answers. The keeper leaves you a dose of Clarity.")
		end,
	},
	heart_choice = {
		message="A heartbeat sounds behind the final door. Choose what the Veil will remember before taking the stairs.",
		options={"Return with what you carry","Keep Ilen's memory","Release the last watch","Leave"},cancel_index=4,
		resolve=function(g,e,c)
			local f=g.player.discovery_flags
			if c==2 and not f.echo_name then return retry(e,"The lectern never answered. Return is always possible.") end
			if c==3 and not (f.watch_kept or f.prayer_truth) then return retry(e,"The watch call or the missing verse could release it.") end
			f.ending=({"return","remember","release"})[c]
			return result("The door opens. Take the stairs to finish your descent.")
		end,
	},
}

function M.ending(flags)
	local text = "A heartbeat answers your own. The stair behind you fills with light."
	if flags.ending=="remember" then text="Ilen steps down from the mural. Together you carry the names of the forgotten home."
	elseif flags.ending=="release" then text="The last bell rings. With no one left to keep watch, the Veil falls quiet."
	elseif flags.ending=="return" then text="Dawn spills over the threshold. You return with everything you chose to carry." end
	if flags.mark_complete then text=text.." The Mark of Ash glows beneath your feet." end
	if flags.prayer_truth then text=text.." The missing verse is whole." end
	return text
end

return M
