local Game = require("core.game")
local Input = require("input.love")
local renderer = require("render.love")
local Save = require("core.save")
local Menu = require("render.pause")
local Options = require("render.options")
local Settings = require("core.settings")
local UI = require("render.ui")

local game, smoke_test, diagnostics, saved, reduced, note, leaving, damaged

local function title()
	game, note, leaving = nil, nil, false
	saved, damaged = Save.load()
end

function love.load(args)
	smoke_test = args[1] == "--smoke-test"
	if smoke_test then
		game = Game:new(17)
	else
		reduced = Settings.motion == "On"
		love.window.setVSync(Settings.vsync == "On" and 1 or 0)
		local seed = args[1] == "--seed" and tonumber(args[2])
		if seed and seed >= 1 and seed <= 2147483646 and seed == math.floor(seed) then
			game = Game:new(seed)
		else
			title()
		end
	end
end

function love.keypressed(key, _, repeated)
	if repeated then return end
	if key == "pageup" or key == "pagedown" then UI.pan(key == "pageup" and -120 or 120); return end
	if Options.page then
		local seed = Options.press(key)
		reduced = Settings.motion == "On"
		if seed then game,saved = Game:new(seed), nil end
		return
	end
	if key == "f1" or key == "f4" then
		if game then game.presses,game.acknowledge = nil,nil end
		leaving,note = false,nil
		Options.open(key == "f1" and "help" or "settings")
		return
	end
	if key == "f3" then diagnostics = not diagnostics; return end
	if key == "f11" then love.window.setFullscreen(not love.window.getFullscreen()); return end
	if key == "f2" then
		Settings.change(4,1)
		reduced = Settings.motion == "On"
		return
	end
	if not game then
		if key == "return" then game = saved or Game:new()
		elseif key == "n" then game = Game:new()
		elseif key == "s" then Options.open("seed")
		elseif key == "h" then Options.open("history")
		elseif key == "escape" then love.event.quit() end
		if game then saved = nil end
		return
	end
	local focus = Input.focus(game)
	if focus == "summary" then
		if key == "return" and game.at_heart then game:update("continue") end
		if key == "r" then game = Game:new() end
		if key == "t" then game = Game:new(game.seed) end
		if key == "escape" then title() end
		return
	end
	if focus == "pause" then
		if key == "c" then love.system.setClipboardText(tostring(game.seed)); note = "Seed copied."; leaving = false; return end
		if key ~= "q" then leaving = false end
		if key == "s" then
			local _, status = Save.write(game)
			note = status
			return
		elseif key == "q" then
			if leaving then title()
			else
				leaving = true
				note = "Press Q again to discard unsaved progress."
			end
			return
		end
		note = nil
	end
	if focus == "explore" or focus == "combat" then key = Settings.bindings[key] or key end
	Input.press(game, key)
end

function love.mousepressed(x, y, button)
	if button ~= 1 then return end
	local focus = Options.page or (game and Input.focus(game) or "title")
	local target = UI.click(focus,x,y)
	if focus == "message" then Input.press(game,"click")
	elseif Options.page then
		if target and not Options.capture then love.keypressed(target) end
	elseif target and type(target) == "string" and target:match("^tab%d+$") then
		require("systems.journal").open(game,tonumber(target:sub(4)))
	elseif focus=="character" and type(target)=="string" and target:match("^section%d+$") then
		game.character_sheet.section=tonumber(target:sub(8))
	elseif type(target) == "number" then
		if focus == "event" then
			if game.event.selection==target then Input.press(game,"return") else game.event.selection=target end
		elseif focus == "character" then
			if game.character_sheet.selection==target then Input.press(game,"return") else game.character_sheet.selection=target end
		elseif focus == "inventory" or focus=="equipment" then
			game.inventory_state.cursor,game.inventory_state.note=target,nil
		elseif focus == "preparation" then
			if game.preparation.cursor==target then Input.press(game,"right") else game.preparation.cursor=target end
		elseif focus == "journal" then require("systems.journal").select(game,target) end
	elseif target then love.keypressed(target) end
end

function love.wheelmoved(_,y)
	local focus = Options.page or (game and Input.focus(game))
	if focus=="combat" or focus=="message" or focus=="summary" or focus=="pause" or focus=="title"
		or (focus=="character" and game.character_sheet.section~=2) then
		UI.pan(-y*48)
		return
	end
	if y ~= 0 and (Options.page or focus == "event" or focus == "journal" or focus == "inventory" or focus=="equipment"
		or focus == "character" or focus == "preparation") then love.keypressed(y>0 and "up" or "down") end
end

function love.update(dt)
	if not game or Options.page then return end
	if reduced and game.scene:is("transition") then dt = game.transition.duration end
	local previous = Input.focus(game)
	Input.update(game, dt)
	if previous=="explore" and Input.focus(game)=="explore" and Settings.camera=="Smooth" and not reduced then
		game.camera:follow(game.player.x,game.player.y,dt)
	else
		game.camera:center_on(game.player.x,game.player.y)
	end
	if previous ~= "summary" and Input.focus(game) == "summary" then
		game.history_error = not require("core.history").record(game)
	end
end

function love.focus(active)
	if active or not game then return end
	game.presses,game.acknowledge=nil,nil
	local focus=Input.focus(game)
	if not Options.page and (focus=="explore" or focus=="combat") then
		game.show_pause=true
	end
end

function love.draw()
	if Options.page then return Options.draw() end
	if not game then
		UI.begin("title")
		Menu.title(saved, reduced, damaged)
		return UI.finish()
	end
	local state = game:get_draw_data()
	state.history_error = game.history_error
	state.reduced, state.pause_note = reduced, note
	state.visible_entries = 0
	renderer.draw(state, Input.focus(game),diagnostics)
	if smoke_test then
		print("Ashveil smoke test passed")
		love.event.quit(0)
	end
end
