local Game = require("core.game")
local Input = require("input.love")
local Route = require("systems.route")
local Consumables = require("engine.runtime.consumables")

local function play(seed,style)
	local game = Game:new(seed)
	local p,progress = game.player,game.progress
	local path,round,skipped = {},0,{}
	local function press(key)
		if key then Input.press(game,key) end
		Input.update(game,2)
	end
	for _=1,12000 do
		local focus=Input.focus(game)
		if focus=="summary" then return game end
		if focus=="message" then press("return")
		elseif focus=="preparation" then
			if style=="aggressive" and p.stance~="aggressive" then
				press("down"); press("down"); press("right")
			elseif style=="observer" and p.stance~="focused" then
				press("down"); press("down"); press("left")
			end
			press("return")
		elseif focus=="combat" then
			local c=game.combat
			round=round+1
			if c.pending_exit then press(nil)
			elseif style=="avoidant" or (style~="aggressive" and p.stats.vitality<=2) or round>30 then
				press("f")
			elseif style=="defensive" and round%3==1 then press("b")
			elseif style=="observer" and round==1 then press("s")
			else press("a") end
		elseif focus=="event" then
			if game.event.done then press(nil)
			elseif game.event.result and game.event.result.retry then
				skipped[game.active_poi]=true
				press("escape")
			else press("return") end
		elseif focus=="explore" then
			round=0
			local point=game.nearby_poi
			if style~="minimalist" and style~="avoidant" and point and not skipped[point] and
				(point.type=="waystation" or point.type=="corpse" or point.type=="outfitter"
				or (style=="collector" and require("engine.runtime.expedition").defs[point.type])) then
				press("e")
			elseif p.stats.vitality<=8 and Consumables.has(p,"bandage") then press("1")
			elseif p.stats.vitality<=9 and Consumables.has(p,"ration") then press("2")
			else
				if #path==0 then path=assert(Route(game,game.exit)) end
				local x,y=p.x,p.y
				press(path[#path].direction)
				if x~=p.x or y~=p.y then table.remove(path) end
			end
		else press(nil) end
	end
	error(("stalled: %s seed %d floor %d, %s after %d turns"):format(style,seed,game.floor,Input.focus(game),progress.turns))
end

return function()
	local count=tonumber(os.getenv("ASHVEIL_BALANCE_SEEDS")) or 8
	for _,style in ipairs({"avoidant","minimalist","aggressive","defensive","observer","collector"}) do
		local clears,floors,wins,escapes,finds=0,0,0,0,0
		for seed=1,count do
			local game=play(seed,style)
			if game.at_heart then clears=clears+1 end
			floors,wins=floors+game.floor,wins+game.progress.victories
			escapes,finds=escapes+game.progress.retreats,finds+#game.player.discovery_log
		end
		print(("%-12s %d/%d clears · means: floor %.1f, %.1f wins, %.1f retreats, %.1f discoveries"):format(
			style,clears,count,floors/count,wins/count,escapes/count,finds/count))
	end
end
