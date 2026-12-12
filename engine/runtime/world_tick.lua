local M = {}

function M.update(game, ai)
	if not game.enemies then return end
	for i = #game.enemies, 1, -1 do
		local e = game.enemies[i]

		if (e.hp or 0) <= 0 then
			table.remove(
				game.enemies,
				i
			)

		elseif not e.withdrawn then
			ai.enemy_turn(game, e)

			-- Combat encounter started during enemy turn; stop processing
			if game.scene and game.scene:is("transition") then
				break
			end
		end
	end
	-- A step spends the opening even if another encounter interrupts it.
	for _,enemy in ipairs(game.enemies) do enemy.withdrawn=nil end
end

return M
