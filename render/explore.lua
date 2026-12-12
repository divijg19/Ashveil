local Queue =
	require("engine.render.queue")

local Iso =
	require("engine.render.isometric")
local UI = require("render.ui")

local M = {}

local HALF_TILE_W = Iso.TILE_WIDTH / 2
local HALF_TILE_H = Iso.TILE_HEIGHT / 2

local _cam_sx, _cam_sy, _cx, _cy, _sw, _sh


local function world_to_camera(x, y)
	local sx, sy = Iso.to_screen(x, y)
	return sx - _cam_sx + _cx, sy - _cam_sy + _cy
end

local function draw_floor(x, y, color)
	local sx, sy = world_to_camera(x, y)
	love.graphics.setColor(color)

	love.graphics.polygon(
		"line",
		sx, sy,
		sx + HALF_TILE_W, sy + HALF_TILE_H,
		sx, sy + Iso.TILE_HEIGHT,
		sx - HALF_TILE_W, sy + HALF_TILE_H
	)
end

local function draw_wall(x, y)
	local sx, sy = world_to_camera(x, y)
	love.graphics.setColor(0.15, 0.16, 0.19)

	love.graphics.polygon(
		"fill",
		sx, sy,
		sx + HALF_TILE_W, sy + HALF_TILE_H,
		sx, sy + Iso.TILE_HEIGHT,
		sx - HALF_TILE_W, sy + HALF_TILE_H
	)
end

local PROP_RENDERERS = {
	corpse = function(sx, sy, prop)
		if prop.state == "resolved" then return end
		love.graphics.setColor(0.95, 0.76, 0.42)
		love.graphics.rectangle("line", sx - 7, sy - 7, 14, 10)
		love.graphics.line(sx - 7, sy - 4, sx + 7, sy - 4)
		love.graphics.rectangle("fill", sx - 1, sy - 5, 3, 5)
	end,
	pillar = function(sx, sy)
		love.graphics.rectangle("fill", sx - 6, sy - 18, 12, 24)
	end,
	altar = function(sx, sy)
		love.graphics.rectangle("fill", sx - 10, sy - 10, 20, 20)
	end,
	sarcophagus = function(sx, sy)
		love.graphics.rectangle("fill", sx - 8, sy - 14, 16, 28)
	end,
	rubble = function(sx, sy)
		love.graphics.rectangle("fill", sx - 10, sy - 6, 20, 12)
	end,
	obelisk = function(sx, sy)
		love.graphics.rectangle("fill", sx - 4, sy - 24, 8, 32)
	end,
	seal = function(sx, sy)
		love.graphics.circle("line", sx, sy, 10)
	end,
	remains = function(sx, sy)
		love.graphics.rectangle("fill", sx - 6, sy - 4, 12, 8)
	end,
	brazier = function(sx, sy)
		love.graphics.rectangle("fill", sx - 4, sy - 12, 8, 12)
	end,
	statue = function(sx, sy)
		love.graphics.rectangle("fill", sx - 8, sy - 24, 16, 36)
	end,
	broken_column = function(sx, sy)
		love.graphics.rectangle("fill", sx - 8, sy - 10, 16, 12)
	end,
	tomb = function(sx, sy)
		love.graphics.rectangle("fill", sx - 12, sy - 16, 24, 32)
	end,
	glyph = function(sx, sy)
		love.graphics.circle("fill", sx, sy, 4)
	end,
	blood_seal = function(sx, sy)
		love.graphics.circle("line", sx, sy, 12)
		love.graphics.circle("line", sx, sy, 6)
	end,
	reliquary = function(sx, sy)
		love.graphics.rectangle("fill", sx - 10, sy - 14, 20, 20)
	end,
	hidden_passage = function(sx, sy)
		love.graphics.rectangle("fill", sx - 8, sy - 8, 20, 20)
	end,
	side_door = function(sx, sy)
		love.graphics.rectangle("line", sx - 6, sy - 14, 12, 24)
	end,
	monolith = function(sx, sy)
		love.graphics.rectangle("fill", sx - 6, sy - 30, 12, 40)
	end,
	mural = function(sx, sy)
		love.graphics.rectangle("fill", sx - 18, sy - 12, 36, 24)
	end,
	veil_echo = function(sx, sy)
		love.graphics.circle("line", sx, sy, 8)
		love.graphics.circle("line", sx, sy, 4)
	end,
	fallen_explorer = function(sx, sy, prop)
		if prop.state == "resolved" then
			love.graphics.setColor(0.3, 0.28, 0.25, 0.5)
			love.graphics.rectangle("line", sx - 6, sy - 12, 12, 18)
		else
			love.graphics.setColor(0.4, 0.35, 0.3, 0.85)
			love.graphics.rectangle("fill", sx - 4, sy - 10, 8, 16)
			love.graphics.rectangle("fill", sx - 8, sy - 16, 8, 8)
		end
	end,
	torn_satchel = function(sx, sy, prop)
		if prop.state == "resolved" then
			love.graphics.setColor(0.4, 0.35, 0.25, 0.4)
			love.graphics.rectangle("line", sx - 5, sy - 4, 10, 8)
		else
			love.graphics.setColor(0.5, 0.4, 0.25, 0.8)
			love.graphics.polygon("fill", sx - 6, sy + 2, sx + 4, sy + 6, sx + 8, sy - 4, sx - 2, sy - 8)
		end
	end,
	pilgrim_pack = function(sx, sy, prop)
		if prop.state == "resolved" then
			love.graphics.setColor(0.35, 0.28, 0.2, 0.4)
			love.graphics.rectangle("line", sx - 5, sy - 2, 10, 8)
		else
			love.graphics.setColor(0.45, 0.35, 0.25, 0.8)
			love.graphics.rectangle("fill", sx - 5, sy - 4, 10, 12)
			love.graphics.setColor(0.5, 0.4, 0.3, 0.8)
			love.graphics.rectangle("fill", sx + 6, sy - 18, 3, 26)
		end
	end,
	forgotten_shrine = function(sx, sy, prop)
		if prop.state == "resolved" then
			love.graphics.setColor(0.3, 0.28, 0.25, 0.45)
			love.graphics.rectangle("line", sx - 6, sy - 8, 12, 12)
		else
			love.graphics.setColor(0.4, 0.35, 0.3, 0.8)
			love.graphics.rectangle("fill", sx - 6, sy - 10, 12, 14)
			love.graphics.setColor(0.5, 0.4, 0.3, 0.85)
			love.graphics.rectangle("fill", sx - 2, sy - 14, 4, 6)
		end
	end,
	hidden_cache = function(sx, sy, prop)
		if prop.state == "resolved" then
			love.graphics.setColor(0.2, 0.2, 0.18, 0.3)
			love.graphics.line(sx - 4, sy - 2, sx, sy + 2, sx + 4, sy - 1)
			love.graphics.line(sx - 2, sy + 1, sx + 1, sy + 4)
		else
			love.graphics.setColor(0.25, 0.25, 0.22, 0.35)
			love.graphics.rectangle("fill", sx - 5, sy - 3, 10, 6)
		end
	end,
}

-- ========================================
-- Main Draw
-- ========================================

local tones = {
	[1] = {0.32, 0.34, 0.37},
	[5] = {0.52, 0.39, 0.24},
	[6] = {0.28, 0.36, 0.39},
	[10] = {0.38, 0.50, 0.47},
	[11] = {0.38, 0.33, 0.44},
	[15] = {0.54, 0.25, 0.24},
	[16] = {0.32, 0.30, 0.42},
	[20] = {0.56, 0.44, 0.33},
	[21] = {0.28, 0.31, 0.38},
}

function M.draw(state)
	love.graphics.clear(UI.ink)

	_cam_sx, _cam_sy = Iso.to_screen(
		state.camera.x, state.camera.y
	)
	local zoom = require("core.settings").zoom / 100
	love.graphics.push()
	love.graphics.scale(zoom)
	_sw = love.graphics.getWidth()/zoom
	_sh = love.graphics.getHeight()/zoom
	_cx = _sw / 2
	_cy = _sh / 3

	local queue = Queue.build(state, _sw, _sh)
	local floorColor = tones[state.current_region.floor] or tones[1]

	state.visible_entries = #queue

	-- render
	for _, item in ipairs(queue) do
		if item.type == "floor" then
			draw_floor(item.x, item.y, floorColor)

		elseif item.type == "wall" then
			draw_wall(item.x, item.y)

		elseif item.type == "prop" then
			local sx, sy =
				world_to_camera(
					item.x,
					item.y
				)

			local render_fn =
				PROP_RENDERERS[
					item.prop.type
				]
			local poi = item.prop.poi
			local active = poi and poi.state == "active"
			love.graphics.setColor(active and UI.gold or UI.muted)
			if render_fn then
				render_fn(
					sx,
					sy,
					item.prop
				)
			end

			if active and not render_fn then
				love.graphics.polygon("line",sx,sy-12,sx+11,sy,sx,sy+12,sx-11,sy)
				love.graphics.print("?",sx-4,sy-8)
			end
			if active and item.prop == state.nearby_poi then
				love.graphics.setColor(UI.gold)
				love.graphics.circle("line", sx, sy, 17)
			end

		elseif item.type == "exit" then
			local sx, sy =
				world_to_camera(
					item.x,
					item.y
				)

			love.graphics.setColor(UI.gold)
			love.graphics.circle(
				"line",
				sx,
				sy,
				14
			)

			love.graphics.print(
				">",
				sx - 4,
				sy - 8
			)

		elseif item.type == "enemy" then
			local sx, sy =
				world_to_camera(
					item.x,
					item.y
				)

			love.graphics.setColor(item.prop.withdrawn and UI.muted or UI.ember)
			local arch = item.prop.archetype
			if arch=="keeper" or arch=="sentinel" then
				love.graphics.polygon("fill",sx-12,sy-12,sx,sy-5,sx+12,sy-12,sx+9,sy+10,sx-9,sy+10)
			elseif arch=="watcher" or arch=="penitent" then
				love.graphics.ellipse("fill",sx,sy,12,8)
			elseif arch=="brute" or arch=="husk" then
				love.graphics.rectangle("fill",sx-9,sy-10,18,19,3)
			else
				love.graphics.polygon("fill", sx, sy-10, sx+9, sy+8, sx-9, sy+8)
			end
			if item.prop.variant then love.graphics.circle("line",sx,sy,15) end
			love.graphics.setColor(UI.ink)
			love.graphics.print(item.prop.withdrawn and "-" or "!", sx-2, sy-6)

		elseif item.type == "player" then
			local sx, sy =
				world_to_camera(
					item.x,
					item.y
				)

			love.graphics.setColor(UI.sage)
			love.graphics.circle("fill", sx, sy, 11)
			love.graphics.setColor(UI.ink)
			love.graphics.print("@", sx-6, sy-7)
		end
	end

	-- anomaly visual overlays
	if state.anomaly then
		if state.anomaly.type == "silent" then
			local vw = 30
			love.graphics.setColor(0.1, 0.1, 0.15, 0.5)
			love.graphics.rectangle("fill", 0, 0, _sw, vw)
			love.graphics.rectangle("fill", 0, _sh - vw, _sw, vw)
			love.graphics.rectangle("fill", 0, 0, vw, _sh)
			love.graphics.rectangle("fill", _sw - vw, 0, vw, _sh)

		elseif state.anomaly.type == "dead" then
			love.graphics.setColor(0.25, 0.25, 0.25, 0.15)
			love.graphics.rectangle("fill", 0, 0, _sw, _sh)

		elseif state.anomaly.type == "echo" then
			love.graphics.setColor(0.6, 0.55, 0.8, 0.08)
			love.graphics.rectangle("fill", 0, 0, _sw, 120)
		end
	end


	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.pop()
end

return M
