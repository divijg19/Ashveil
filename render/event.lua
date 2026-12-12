local UI = require("render.ui")
local M = {}

function M.draw(state)
	local ev = state.event
	local w, h = UI.dimensions()
	local width = math.min(w-80, 760)
	local message = ev.message
	if ev.trial and ev.trial.mode=="input" then
		message=message.."   "..ev.trial.step.." / "..#ev.trial.sequence
	end
	if ev.type=="waystation" or ev.type=="outfitter" or ev.type=="wound_font" then
		message=message..("\nAvailable: %d gold · %d shards"):format(state.player.gold,state.player.veil_shards)
	end
	if ev.trial and ev.trial.mode ~= "observe" and require("core.settings").assist == "On" then
		local sequence = {}
		for _, id in ipairs(ev.trial.sequence) do sequence[#sequence+1] = ev.options[id] or "" end
		if #ev.options == 4 then message = message.."\n"..table.concat(sequence," · ") end
	end
	local head = 68 + UI.height(message,width-60,17)
	local rows = {{message,color=UI.sage}}
	local heights, height = {}, head+22
	for i,option in ipairs(ev.options) do
		if ev.type == "shrine_altar" and state.player.blessing_doubled then option = option:gsub("%+1","+2") end
		rows[i+1] = {option,key=i,selected=ev.selection==i}
		heights[i] = math.max(30,UI.height(">  "..option,width-64)+12)
		height = height + heights[i]+6
	end
	if UI.compact or height > h-140 then
		UI.page(UI.name(ev.type),rows,"[Up / Down] Select · [Enter] Confirm"..(ev.cancel_index and " · [Esc] Leave" or ""))
		return true
	end
	local x, y = math.floor((w-width)/2), math.floor((h-height)/2)
	love.graphics.setColor(0, 0, 0, 0.68)
	love.graphics.rectangle("fill", 0, 0, w, h)
	UI.box(x, y, width, height)
	UI.label(UI.name(ev.type), x+30, y+17, width-60, UI.gold, 14)
	UI.label(message, x+30, y+46, width-60, UI.text, 17)
	for i in ipairs(ev.options) do
		UI.row(rows[i+1][1], x+24, y+head, width-48, ev.selection == i, i, heights[i])
		head = head+heights[i]+6
	end
end

return M
