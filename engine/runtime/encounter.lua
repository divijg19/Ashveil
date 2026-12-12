local Variants = require("engine.runtime.variants")

local M = {}

function M.start(player, enemy, modifier)
	local encounter = {
		enemy = enemy,
		player_hp = player.stats.vitality,
		enemy_hp = enemy.hp,
		enemy_max_hp = enemy.max_hp or enemy.hp,
		modifier = modifier,
		variant = nil,

		enemy_intent = nil,
		brace_active = false,

		tell = nil,
		scout_bonus = player.relics.first_light and 2 or 0,
		insight_turns = 0,
		scout_observation = nil,
		scout_tier = nil,
		new_fact_text = nil,
		damage_feedback = nil,
	}

	-- Apply variant modifiers
	if enemy.variant then
		local vdef = Variants.def(enemy.variant)
		if vdef then
			encounter.variant = enemy.variant
			encounter.enemy_hp = encounter.enemy_hp + vdef.hp_mod
			encounter.enemy_max_hp = encounter.enemy_max_hp + vdef.hp_mod
		end
	end

	if modifier == "fury" then
		encounter.enemy_hp = encounter.enemy_hp + 2
		encounter.enemy_max_hp = encounter.enemy_max_hp + 2
	end

	return encounter
end

function M.finish(encounter, player, won)
	if won then
		encounter.enemy.hp = 0
	end

	player.stats.vitality =
		encounter.player_hp
end

return M
