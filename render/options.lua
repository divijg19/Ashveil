local UI = require("render.ui")
local Settings = require("core.settings")
local M = {}
local keys = {"w","a","s","d","e","f","c","i","g","j","m","p","b"}
local actions = {"Up","Left / Attack","Down / Scout","Right","Interact","Inspect / Flee",
	"Character","Inventory","Equipment","Journal","Map","Prepare","Brace"}
local help = {
	{"Finding the stairs", "Move with the arrows or [WASD]. The gold > marks the stairs. Only successful steps move enemies. Browsing and inspection cost no turns."},
	{"Discoveries", "[Tab] cycles nearby targets. [F] inspects and [E] interacts. Use [M] to browse surveyed locations. The map gives grid offsets, not a safe route."},
	{"Survival", "[1] uses a bandage for 2 Vitality. [2] uses a ration for 1. [3] uses Clarity and [4] Veil Salt. [C] opens Character. Supplies and keepsakes unlock [I] Inventory. Finding gear unlocks [G] Equipment and [P] Preparation."},
	{"Reading enemies", "[B] Brace softens the next hit and improves [S] Scout. Scout reads behavior and can reveal future intent. Check [J] for learned facts and past exchanges."},
	{"Fighting", "[A] attacks. Defending foes reduce damage by 1, to a minimum of 1. [F] flees without loot. The foe survives, but your next step can pass through it."},
	{"Saving", "Esc pauses. Press S while paused in exploration to save. Continue restores the latest valid checkpoint. Starting another run does not save it automatically."},
}

function M.open(page)
	M.page, M.cursor, M.capture, M.seed = page, 1, false, ""
	if page=="history" then M.history=require("core.history").entries() end
end

function M.press(key)
	if key == "escape" then
		if M.capture then M.capture = false
		elseif M.page == "keys" then M.open("settings")
		else M.page = nil end
		return
	end
	if M.page == "seed" then
		if key == "backspace" then M.seed = M.seed:sub(1,-2)
		elseif key:match("^%d$") and #M.seed < 10 then M.seed = M.seed..key
		elseif key == "return" and tonumber(M.seed) and tonumber(M.seed) > 0 and tonumber(M.seed) < 2147483647 then
			M.page = nil
			return tonumber(M.seed)
		end
		return
	end
	if M.capture then
		if key:match("^[a-z]$") then Settings.swap(keys[M.cursor],key); M.capture = false end
		return
	end
	local count = M.page == "keys" and #keys or M.page == "help" and #help or #Settings
	if M.page=="history" then count=math.max(1,#M.history) end
	if type(key) == "number" then M.cursor = key; key = "return" end
	if key == "down" or key == "up" then
		M.cursor = (M.cursor-1+(key == "down" and 1 or -1))%count+1
	elseif M.page == "keys" then
		if key == "return" then M.capture = true end
		if key == "delete" then Settings.bindings = {}; Settings.save() end
	elseif M.page == "settings" then
		if key == "k" then M.open("keys")
		elseif key == "left" or key == "right" or key == "return" then
			Settings.change(M.cursor,key == "left" and -1 or 1)
		end
	end
end

function M.draw()
	local names = {settings="Settings", keys="Play bindings", help="Field guide", seed="Seeded descent"}
	local footers = {settings="[Arrows] Adjust    [K] Bindings    [Esc] Back", keys="[Enter] Rebind    [Delete] Defaults    [Esc] Back",
		help="[Up / Down] Browse    [Esc] Back", seed="[Enter] Start    [Backspace] Delete    [Esc] Back"}
	UI.begin(M.page)
	if M.page=="history" then
		local item = M.history[M.cursor]
		local rows = item and {{item.title,color=UI.gold},{item.text},{M.cursor.." / "..#M.history}}
			or {{"Finish a descent to record its story."}}
		UI.page("Chronicle",rows,"[Up / Down] Browse   [Esc] Back")
		return UI.finish()
	end
	if UI.compact then
		local rows = {}
		if M.page == "seed" then
			rows = {{"Enter a number from 1 to 2147483646."},{M.seed.."_",color=UI.gold}}
		elseif M.page == "help" then
			rows = {{help[M.cursor][1],color=UI.gold},{Settings.prompt(help[M.cursor][2])}}
		elseif M.page == "keys" then
			if M.capture then footers.keys = "Press a letter to swap bindings. Esc cancels." end
			for i,key in ipairs(keys) do
				rows[i] = {Settings.physical(key):upper().."    "..actions[i],key=i,selected=i==M.cursor}
			end
		else
			for i,option in ipairs(Settings) do
				rows[i] = {option.title.."   < "..Settings[option.key].." >",key=i,selected=i==M.cursor}
			end
		end
		UI.page(names[M.page],rows,footers[M.page])
		return UI.finish()
	end
	local x,y,w = UI.panel(names[M.page],footers[M.page],714,534)
	if M.page == "seed" then
		UI.label("Enter a number from 1 to 2147483646.",x,y+36,w)
		UI.label(M.seed.."_",x,y+92,w,UI.gold,26)
	elseif M.page == "help" then
		for i,entry in ipairs(help) do UI.row(entry[1],x,y+(i-1)*40,216,i==M.cursor,i) end
		UI.label(Settings.prompt(help[M.cursor][2]),x+242,y+6,w-242,UI.text,18)
	elseif M.page == "keys" then
		UI.label(M.capture and "Press a letter. Occupied bindings swap." or "Changes apply during exploration and combat.",x,y,w,UI.sage)
		for i,key in ipairs(keys) do
			UI.row(Settings.physical(key):upper().."    "..actions[i],x+math.floor((i-1)/7)*330,y+48+((i-1)%7)*43,316,i==M.cursor,i)
		end
	else
		for i,option in ipairs(Settings) do
			local ry = y+(i-1)*35
			UI.row(option.title,x,ry,w,i==M.cursor,i)
			UI.label("<   "..Settings[option.key].."   >",x+w-170,ry+6,150,UI.gold,15,"right")
		end
		UI.label("F11 toggles fullscreen. PgUp / PgDn scroll enlarged pages.",x,y+325,w,UI.muted)
	end
	if Settings.error then UI.label("Preferences could not be saved.",x,y+362,w,UI.ember) end
	UI.finish()
end
return M
