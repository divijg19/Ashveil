local Movement = require("systems.movement")
local directions = {"left","right","up","down"}

-- Ignore moving enemies. A preview describes terrain, not a safe path.
return function(game,target,surveyed)
	local p=game.player
	local probe={map=game.map,props=game.props}
	local queue,seen,i={{x=p.x,y=p.y}},{[p.y]={[p.x]=true}},1
	while queue[i] do
		local pos=queue[i]
		i=i+1
		if math.abs(pos.x-target.x)+math.abs(pos.y-target.y) <= (target.adjacent and 1 or 0) then
			local path={}
			while pos.parent do
				path[#path+1]={x=pos.x,y=pos.y,direction=pos.direction}
				pos=pos.parent
			end
			return path
		end
		probe.player=pos
		for _,dir in ipairs(directions) do
			local x,y=Movement.player(probe,dir)
			if x and (not surveyed or (surveyed[y] and surveyed[y][x])) and not (seen[y] and seen[y][x]) then
				seen[y]=seen[y] or {}
				seen[y][x]=true
				queue[#queue+1]={x=x,y=y,direction=dir,parent=pos}
			end
		end
	end
end
