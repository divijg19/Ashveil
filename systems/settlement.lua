local Encounter = require("engine.runtime.encounter")
local Equipment = require("engine.runtime.equipment")
local POI = require("engine.runtime.poi")
local Relics = require("engine.runtime.relics")
local Variants = require("engine.runtime.variants")
local M = {}

function M.exit_combat(game, player_won)
	local c = game.combat
	if not c then
		return
	end

	Encounter.finish(
		c,
		game.player,
		player_won
	)

	-- Remove dead enemy from active enemies
	if player_won and c.enemy then
		for i, e in ipairs(game.enemies) do
			if e == c.enemy then
				table.remove(game.enemies, i)
				break
			end
		end
	end

	game.combat = nil
	game.scene:set("explore")

	-- Scout-revealed hidden cache: spawn after combat
	if player_won and c._scout_found_stash then
		POI.drop(game, {
			type = "hidden_cache",
			poi = {
				state = "active",
				tags = {"treasure"},
				interaction = {
					action = "Search",
					event_type = "hidden_cache_scout",
				},
				inspect = "You noticed this during the fight. Disturbed stonework.",
				scout_tier = c._scout_tier_for_stash,
			},
		})
	end

	if not player_won then
		c.enemy.withdrawn = true
		game.player.trial_mod = nil
		return
	end

	-- Blood Sigil: heal 1 on first combat victory each floor
	if Relics.has(game.player, "blood_sigil")
		and not game.player.floor_heal_used
	then
		game.player.floor_heal_used = true
		if game.player.stats.vitality < Equipment.effective_max_vitality(game.player) then
			game.player.stats.vitality = game.player.stats.vitality + 1
			game.messages:push("The sigil pulses. +1 Vitality.")
		end
	end

	local trial_mod = game.player.trial_mod

	if trial_mod then
		game.player.trial_mod = nil

		local rewarded_stat

		if trial_mod == "wounds" then
			game.player.stats.strength =
				game.player.stats.strength + 1
			game.messages:push(
				"You endure the wound. Strength grows."
			)
			rewarded_stat = "strength"

		elseif trial_mod == "fury" then
			game.player.stats.resolve =
				game.player.stats.resolve + 1
			game.messages:push(
				"You overcome fury. Resolve deepens."
			)
			rewarded_stat = "resolve"

		elseif trial_mod == "shadows" then
			game.player.stats.perception =
				game.player.stats.perception + 1
			game.messages:push(
				"You navigate the darkness. Perception sharpens."
			)
			rewarded_stat = "perception"
		end

		-- Warden's Scar: +1 to a random remaining stat after trial reward
		if rewarded_stat
			and Relics.has(
				game.player,
				"wardens_scar"
			)
		then
			local pool = {
				"strength",
				"resolve",
				"perception",
			}

			local remaining = {}

			for _, s in ipairs(pool) do
				if s ~= rewarded_stat then
					table.insert(remaining, s)
				end
			end

			local bonus =
				remaining[
					game.rng.loot:random(
						#remaining
					)
				]

			game.player.stats[bonus] =
				game.player.stats[bonus] + 1

			game.messages:push(
				"The scar pulses. +1 "
					.. bonus:gsub("^%l", string.upper)
					.. "."
			)
		end
	end

	-- Build corpse loot from combat rewards
	local corpse_loot = {}
	local ename = c.enemy and c.enemy.display_name or "enemy"

	-- Base gold by archetype
	local arch_gold = { brute = 2, stalker = 3, watcher = 2, fanatic = 2 }
	local gold = arch_gold[c.enemy and c.enemy.archetype] or 2
	if gold > 0 then
		corpse_loot.gold = gold + game.rng.loot:random(0, 1)
	end

	-- Consumable chance
	if game.rng.loot:random() < 0.25 then
		corpse_loot.consumables = {"bandage"}
	end
	if c.enemy and c.enemy.archetype == "fanatic" and game.rng.loot:random() < 0.5 then
		corpse_loot.consumables = corpse_loot.consumables or {}
		table.insert(corpse_loot.consumables, "ration")
	end

	-- Variant bonuses
	if c.variant then
		corpse_loot.veil_shards = (corpse_loot.veil_shards or 0) + game.rng.loot:random(1, 2)
		corpse_loot.gold = (corpse_loot.gold or 0) + 1
		if game.rng.loot:random() < 0.05 then
			local relic_id = Relics.random_unowned(game.player,game.rng.loot)
			if relic_id then
				corpse_loot.relics = {relic_id}
				local vdef = Variants.def(c.variant)
				corpse_loot.relic_msg = "The "
					.. (vdef and vdef.name or "elite")
					.. " carried a relic."
			end
		end
	end

	-- Sentinel rewards
	if c.enemy
		and c.enemy.archetype == "sentinel"
	then
		corpse_loot.equipment = corpse_loot.equipment or {}
		table.insert(corpse_loot.equipment, {
			id = "wardens_blade",
			source = "Echo Chamber Sentinel",
			floor = game.floor,
			region = game.current_region.name,
		})

		if game.rng.loot:random() < 0.50 then
			local relic_id = Relics.random_unowned(game.player,game.rng.loot)
			if relic_id then
				corpse_loot.relics = corpse_loot.relics or {}
				table.insert(corpse_loot.relics, relic_id)
				corpse_loot.sentinel_msg = "The sentinel's remains yield a relic."
			else
				corpse_loot.gold = (corpse_loot.gold or 0) + 10
				corpse_loot.sentinel_msg = "Scattered gold surrounds the sentinel's remains."
			end
		else
			corpse_loot.gold = (corpse_loot.gold or 0) + 12
			corpse_loot.sentinel_msg = "A cache of gold survives beneath the sentinel's chamber."
		end

		corpse_loot.veil_shards = (corpse_loot.veil_shards or 0) + 2

		if game.player.discovery_flags.mark_recognized
			and not game.player.discovery_flags.mark_complete
		then
			corpse_loot.artifacts = corpse_loot.artifacts or {}
			table.insert(corpse_loot.artifacts, {
				id = "messorem_cinis",
				floor = game.floor,
				region = game.current_region.name,
				source = "Echo Chamber",
			})
		end
	end

	-- Spawn corpse prop
	POI.drop(game, {
		type = "corpse",
		poi = {
			state = "active",
			tags = {"corpse"},
			interaction = {
				action = "Search",
				event_type = "corpse_loot",
			},
			inspect = "The remains of " .. ename .. ".",
		},
		loot = corpse_loot,
		enemy_name = ename,
	})
	game.nearby_poi, game.nearby_count = POI.near(game)
end

return M
