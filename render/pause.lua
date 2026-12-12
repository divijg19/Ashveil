local UI = require("render.ui")
local M = {}

function M.title(saved, reduced, damaged)
	local g = love.graphics
	local w, h = UI.dimensions()
	g.clear(UI.ink)
	if UI.compact then
		local rows = {}
		if damaged then rows[#rows+1] = {damaged=="newer" and "Newer checkpoint. Saving disabled." or "Unreadable checkpoint skipped.",color=UI.ember} end
		if saved then rows[#rows+1] = {"[Enter] Continue · Floor "..saved.floor.." · Seed "..saved.seed,key="return"} end
		rows[#rows+1] = {saved and "[N] New descent" or "[Enter] Begin descent",key=saved and "n" or "return"}
		rows[#rows+1] = {"[S] Enter seed",key="s"}
		rows[#rows+1] = {"[F1] Field guide",key="f1"}
		rows[#rows+1] = {"[F4] Settings",key="f4"}
		rows[#rows+1] = {"[H] Chronicle",key="h"}
		return UI.page("A S H V E I L",rows,"PgUp / PgDn · [Esc] Quit")
	end
	local cx, cy = w/2, h/2
	g.setColor(UI.line)
	for i = 1, 6 do
		local y = cy-208+i*9
		g.polygon("line", cx-48,y, cx,y-24, cx+48,y, cx,y+24)
	end
	UI.label("A S H V E I L", 0, cy-96, w, UI.gold, 38, "center")
	UI.label("Descend twenty floors. Remember what you learn.", 0, cy-28, w, UI.muted, 16, "center")
	if saved then
		UI.label(("Seed %d    Vitality %d    %s"):format(saved.seed,saved.player.stats.vitality,
			saved.saved_at and os.date("%Y-%m-%d %H:%M",saved.saved_at) or ""),0,cy+15,w,UI.muted,14,"center")
		UI.hit(cx-220,cy+40,440,36,"return")
		UI.label(("[Enter] Continue     /     Floor %d · %s"):format(saved.floor, saved.current_region.name),
			0, cy+48, w, UI.sage, 18, "center")
	end
	UI.label(saved and "[N] New descent" or "[Enter] Begin descent", 0, cy+94, w, UI.text, 18, "center")
	UI.hit(cx-160,cy+86,320,38,saved and "n" or "return")
	for i,item in ipairs({{"[S] Enter seed","s"},{"[F1] Field guide","f1"},{"[F4] Settings","f4"},{"[H] Chronicle","h"}}) do
		local left = cx-300+(i-1)*150
		UI.label(item[1],left,h-94,150,UI.gold,15,"center")
		UI.hit(left,h-100,150,32,item[2])
	end
	if damaged then
		local status = saved and "One checkpoint is unreadable. Continue uses the last valid save."
			or "No readable checkpoint found. Start a new descent to play."
		if damaged == "newer" then status = "Newer checkpoint detected. Saving disabled to protect it." end
		UI.label(status, 0, cy+146, w, UI.ember, 15, "center")
	end
	UI.label("[F11] Fullscreen       [F2] Reduced motion: " .. (reduced and "On" or "Off") .. "       [Esc] Quit",
		0, h-55, w, UI.muted, 14, "center")
end

function M.draw(s)
	if UI.compact then
		return UI.page("Paused · Seed "..s.seed,{
			{s.pause_note or "Unsaved progress is lost on return to title.",color=UI.gold},
			{s.scene:is("explore") and "[S] Save checkpoint" or "Save while exploring.",key="s"},
			{"[C] Copy seed",key="c"},{"[F1] Field guide",key="f1"},{"[F4] Settings",key="f4"},
		},"PgUp / PgDn · [Esc] Resume · [Q] Title")
	end
	local x, y, w = UI.panel("Paused", "[Esc] Resume        [Q] Return to title", 620, 442)
	UI.label(("Floor %d  /  %s      Seed %d"):format(s.floor, s.current_region.name, s.seed), x, y, w, UI.gold)
	UI.label("[F1] Field guide     [F4] Settings     [C] Copy seed", x, y+48, w)
	UI.label("Use Page Up / Down to scroll enlarged pages.", x, y+81, w)
	UI.label("[F11] Fullscreen      [F2] Reduced motion: " .. (s.reduced and "On" or "Off"), x, y+135, w, UI.sage)
	local hint = s.scene:is("explore") and "[S] Save checkpoint" or "Return to exploration to save."
	UI.label(hint, x, y+193, w)
	if s.scene:is("explore") then UI.hit(x,y+185,w,34,"s") end
	UI.label(s.pause_note or "Returning to the title discards unsaved progress.", x, y+244, w, UI.muted)
end

return M
