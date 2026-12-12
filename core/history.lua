local M = {}
local file = "chronicle.txt"

function M.record(game)
	local progress = game.progress
	local outcome = game.at_heart and (game.player.discovery_flags.ending or "complete")
		or game.completed and "beyond" or "fallen"
	local lines = {("%d %d %s %d %d %d %d %d %d"):format(os.time(),game.seed,outcome,
		game.floor,progress.turns,progress.encounters,progress.victories,progress.retreats,#game.player.discovery_log)}
	local previous = love.filesystem.read(file,16384) or ""
	for line in previous:gmatch("[^\n]+") do
		if #lines>=20 then break end
		lines[#lines+1]=line
	end
	return love.filesystem.write(file,table.concat(lines,"\n"))
end

function M.entries()
	local entries = {}
	local text = love.filesystem.read(file,16384) or ""
	for line in text:gmatch("[^\n]+") do
		local time,seed,outcome,floor,turns,fights,wins,fled,finds =
			line:match("^(%d+) (%d+) (%a+) (%d+) (%d+) (%d+) (%d+) (%d+) (%d+)$")
		if time and #time<=10 and #line<128 then
			entries[#entries+1] = {title=os.date("%Y-%m-%d",tonumber(time)).." · F"..floor,
				text=("Seed %s · %s\n\n%s turns · %s discoveries\n%s encounters · %s victories · %s retreats"):format(
					seed,outcome,turns,finds,fights,wins,fled)}
		end
	end
	return entries
end
return M
