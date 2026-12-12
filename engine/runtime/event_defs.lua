local Reward = require("engine.runtime.rewards")
local Relics = require("engine.runtime.relics")
local Artifacts = require("engine.runtime.artifacts")
local Consumables = require("engine.runtime.consumables")
local Equipment = require("engine.runtime.equipment")

-- LÖVE's bundled font has no geometric shape glyphs.
local SYMBOLS = {"Triangle", "Square", "Circle", "Diamond"}


local function trial_resolve(game, event, choice)
	local trial = event.trial
	local expected = trial.sequence[trial.step]

	if choice ~= expected then
		trial.mode = "done"
		event.message = "The seal falls silent. The pattern fades."
		event.options = {"Continue"}
		event.resolve = function(g, e, c)
			e.done = true
			return {message = nil, completed = true}
		end
		return {trial = true, completed = true}
	end

	trial.step = trial.step + 1

	if trial.step > #trial.sequence then
		trial.mode = "done"

		local bonus = 1
		if game.player.blessing_doubled then
			bonus = 2
		end

		event.message = "The seal accepts your understanding. Choose:"
		event.options = {
			"+" .. bonus .. " Strength",
			"+" .. bonus .. " Resolve",
			"+" .. bonus .. " Perception",
		}
		event.resolve = function(g, e, c)
			local stat = c == 1 and "strength"
				or c == 2 and "resolve"
				or "perception"
			local b = 1
			if g.player.blessing_doubled then
				b = 2
			end
			g.player.stats[stat] = g.player.stats[stat] + b
			local veil_bonus = 1
			if g.player.equipment_mods
				and g.player.equipment_mods.veil_affinity
			then
				veil_bonus = veil_bonus + g.player.equipment_mods.veil_affinity
			end
			Reward.veil_shards(g.player, veil_bonus)

			if not g.player.discovery_flags.prayer_knot_recovered then
				if Equipment.grant(g.player, "prayer_knot", g.floor, g.current_region.name, "Shrine Seal Trial") then
					g.messages:push_passive("A prayer knot forms in your hand, woven from the trial's last breath.\nRecovered\nPrayer Knot")
				end
				g.player.discovery_flags.prayer_knot_recovered = true
			else
				g.messages:push_passive("The seal resonates. The prayer is complete.")
			end

			e.done = true
			return {message = ("You feel transformed. +%d %s.\nVeil shards gained: %d."):format(
				b, stat:gsub("^%l", string.upper), veil_bonus
			), completed = true}
		end
		return {trial = true, completed = true}
	end

	return {trial = true}
end

local EVENT_DEFS = {
	shrine_altar = {
		cancel_index = 4,
		message = "The altar radiates warmth.",
		options = {
			"Blessing of Ash (+1 Resolve)",
			"Blessing of Sight (+1 Perception)",
			"Blessing of Might (+1 Strength)",
			"Leave",
		},
		resolve = function(game, event, choice)
			-- Broken Prayer chain: step 2
			if game.player.discovery_flags.prayer_hint
				and not game.player.discovery_flags.prayer_hint_received
				and Relics.has(
					game.player,
					"forgotten_prayer"
				)
			then
				game.player.discovery_flags.prayer_hint_received = true
				game.messages:push(
					"The altar hums in recognition of the prayer."
				)
			end

			local names = {"Blessing of Ash", "Blessing of Sight", "Blessing of Might"}
			local blessing = Reward.blessing(game.player, names[choice])
			return {message = blessing .. " " .. Reward.gold(game.player, 2, "shrine_altar")}
		end,
	},

	shrine_seal = {
		cancel_index = 2,
		message = "The seal bears ancient markings.",
		options = {"Investigate", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local roll = game.rng.events:random()

			if roll < 0.50 then
				return {message = "The markings tell no clear story. You move on."}

			elseif roll < 0.80 then
				local stats = {"strength", "resolve", "perception"}
				local stat = stats[game.rng.events:random(#stats)]
				local bonus = 1
				if game.player.blessing_doubled then
					bonus = 2
				end
				game.player.stats[stat] = game.player.stats[stat] + bonus
				return {message = "A faint understanding settles in your mind. +"
					.. bonus .. " "
					.. stat:gsub("^%l", string.upper) .. "."}

			else
				local sequence = {}
				for i = 1, game.rng.events:random(3, 4) do
					sequence[i] = game.rng.events:random(1, 4)
				end

				local msg_parts = {}
				for _, v in ipairs(sequence) do
					table.insert(msg_parts, SYMBOLS[v])
				end

				event.trial = {
					sequence = sequence,
					step = 1,
					mode = "observe",
				}
				event.message = "Memorize the seal: "
					.. table.concat(msg_parts, " · ")
				event.options = {"I am ready"}
				event.resolve = function(g, e, c)
					e.trial.mode = "input"
					e.trial.step = 1
					e.message = "Repeat the sequence:"
					e.options = SYMBOLS
					e.resolve = trial_resolve
					return {trial = true}
				end

				return {message = nil, trial = true}
			end
		end,
	},

	crypt_sarcophagus = {
		cancel_index = 2,
		message = "A sealed sarcophagus rests before you.",
		options = {"Open", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local player = game.player
			local msg = ""

			if Equipment.grant(player, "ash_charm", game.floor, game.current_region.name, "Crypt Sarcophagus") then
				msg = msg .. "A fragment of ash charm rests within."
				game.messages:push_passive("Recovered\nAsh Charm")
			elseif Equipment.has_id(player, "ash_charm") then
				msg = msg .. "A familiar fragment of ash charm rests within."
			end

			local roll = game.rng.events:random()
			if roll < 0.40 then
				msg = msg .. " You find preserved vitality within. " .. Reward.vitality(player, 1)
				if game.rng.events:random() < 0.50 then
					Consumables.grant(player, "ration")
					msg = msg .. " Rations, still sealed."
				end
			end

			if msg == "" then
				msg = "The sarcophagus is empty."
			end

			return {message = msg}
		end,
	},

	crypt_tomb = {
		cancel_index = 2,
		message = "The tomb has been disturbed. Claw marks scar the stone.",
		options = {"Investigate", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			-- Broken Prayer chain: step 3
			if game.floor >= 10
				and game.floor <= 14
				and game.player.discovery_flags.prayer_hint_received
				and not game.player.discovery_flags.prayer_truth
				and Relics.has(
					game.player,
					"forgotten_prayer"
				)
			then
				game.player.discovery_flags.prayer_truth = true
				return {
					message = "The tomb bears the missing verse. The prayer was never meant to end.",
				}
			end

			local roll = game.rng.events:random()
			local risk = Reward.ambush_chance(game.player)

			if roll < 0.30 then
				local stats = {"strength", "resolve", "perception"}
				local stat = stats[game.rng.events:random(#stats)]
				game.player.stats[stat] = game.player.stats[stat] + 1
				return {message = "You find remnants of power within. +1 "
					.. stat:gsub("^%l", string.upper) .. "."}

			elseif roll < 0.30 + risk/100 then
				return {message = "Something stirs within...", combat = true}

			elseif roll < 0.85 then
				return {message = "A hidden cache yields vitality. " .. Reward.vitality(game.player, 1)}

			else
				return {message = "Nothing but dust and broken stone."}
			end
		end,
	},

	arena_challenge = {
		cancel_index = 2,
		message = "The challenge stone pulses with energy.",
		options = {"Enter Arena", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			return {message = "The arena awaits...", combat = true}
		end,
	},

	arena_trial = {
		cancel_index = 4,
		message = "The blood seal offers a greater challenge.",
		options = {
			"Wounds: lose 3 Vitality (minimum 1)",
			"Shadows: hidden enemy health, -2 Scout",
			"Fury: enemy gains 2 Vitality",
			"Leave",
		},
		resolve = function(game, event, choice)
			if choice == 4 then
				return {message = nil}
			end

			if choice == 1 then
				game.player.stats.vitality =
					math.max(1, game.player.stats.vitality - 3)
				game.player.trial_mod = "wounds"
				return {message = "The seal demands blood.", combat = true}

			elseif choice == 2 then
				game.player.trial_mod = "shadows"
				return {message = "The darkness watches.", combat = true}

			elseif choice == 3 then
				game.player.trial_mod = "fury"
				return {message = "The Veil remembers the weak.", combat = true}
			end
		end,
	},

	ruin_debris = {
		cancel_index = 2,
		message = "Broken stone litters the floor.",
		options = {"Search", "Ignore"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local roll = game.rng.events:random()

			if roll < 0.30 then
				local heal = Reward.vitality(game.player, 1)
				local gold_msg = Reward.gold(game.player, 1, "ruin_debris")
				return {message = "You find a hidden vitality cache. " .. heal .. " " .. gold_msg}
			else
				return {message = "Nothing but dust and rubble."}
			end
		end,
	},

	ruin_statue = {
		cancel_index = 2,
		message = "The statue stands weathered and worn. The face has been removed.",
		options = {"Examine", "Ignore"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local roll = game.rng.events:random()

			if roll < 0.25 then
				local stats = {"strength", "resolve", "perception"}
				local stat = stats[game.rng.events:random(#stats)]
				game.player.stats[stat] = game.player.stats[stat] + 1
				local gold = game.rng.events:random(1, 2)
				local gold_msg = Reward.gold(game.player, gold, "ruin_statue")
				return {message = "A faint glyph reveals hidden knowledge. +1 "
					.. stat:gsub("^%l", string.upper)
					.. ". " .. gold_msg}

			elseif roll < 0.50 then
				return {message = "You find a concealed cache. " .. Reward.vitality(game.player, 1)}

			elseif roll < 0.75 then
				Reward.blessing(game.player, "Blessing of Discovery")
				return {message = "The statue yields a blessing."}

			else
				return {message = "The statue holds nothing of value."}
			end
		end,
	},

	hall_brazier = {
		cancel_index = 2,
		message = "The brazier flickers with ancient flame.",
		options = {"Light", "Ignore"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			game.player.buff_doubled = true
			return {message = "The flame responds. Your next Vitality reward this floor will be doubled."}
		end,
	},

	shrine_reliquary = {
		cancel_index = 2,
		message = "A forgotten reliquary reveals itself.",
		options = {"Open", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local relic_id = Relics.random_unowned(game.player,game.rng.events)
			if not relic_id then
				local gold_msg = Reward.gold(game.player, 10, "reliquary")
				return {message = "The reliquary is empty. " .. gold_msg}
			end

			Relics.grant(game.player, relic_id)
			local def = Relics.def(relic_id)
			return {message = "You find " .. def.name .. "."}
		end,
	},

	hidden_passage = {
		cancel_index = 2,
		message = "A concealed passage opens before you.",
		options = {"Enter Passage", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local roll = game.rng.events:random()

			if roll < 0.40 then
				local msg = "You find a hidden cache. " .. Reward.vitality(game.player, 1)
				if game.rng.events:random() < 0.50 then
					Consumables.grant(game.player, "bandage")
					msg = msg .. " A bandage is tucked inside."
				end
				return {message = msg}

			elseif roll < 0.70 then
				return {message = Reward.blessing(game.player, "Blessing of Discovery")}

			else
				return {message = "The passage is empty. Dust and silence remain."}
			end
		end,
	},

	side_door = {
		cancel_index = 2,
		message = "A strange door stands where no door should be.",
		options = {"Open Door", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local roll = game.rng.events:random()

			if roll < 0.35 then
				local heal = Reward.vitality(game.player, 1)
				local gold_msg = Reward.gold(game.player, 1, "side_door")
				return {message = "A small chamber holds preserved vitality. " .. heal .. " " .. gold_msg}

			elseif roll < 0.70 then
				return {message = "The room beyond is empty. Dust covers the floor."}

			else
				local blessings = {
					"Blessing of Ash",
					"Blessing of Sight",
					"Blessing of Might",
					"Blessing of Discovery",
				}
				local name = blessings[game.rng.events:random(#blessings)]
				return {message = "A forgotten shrine lies beyond. " .. Reward.blessing(game.player, name)}
			end
		end,
	},

	fallen_explorer = {
		cancel_index = 2,
		message = "A fallen explorer rests against the wall.\nTheir pack is partially open.",
		options = {"Search", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local gold = game.rng.events:random(1, 3) + math.floor(game.floor / 5)
			local gold_msg = Reward.gold(game.player, gold, "fallen_explorer")

			local msg = "The explorer did not make it further. " .. gold_msg

			if Equipment.grant(game.player, "surveyors_knife", game.floor, game.current_region.name, "Fallen Explorer") then
				msg = msg .. " A worn knife rests in their grip."
				game.messages:push_passive("Recovered\nSurveyor's Knife")
			elseif Equipment.has_id(game.player, "surveyors_knife") then
				msg = msg .. " A familiar knife rests in their grip."
			end

			if Artifacts.grant(game.player, "broken_compass", game.floor, game.current_region.name, "Fallen Explorer") then
				msg = msg .. " A broken compass lies beside them."
			end

			if game.rng.events:random() < 0.40 then
				Consumables.grant(game.player, "bandage")
				msg = msg .. " A bandage is tucked in their pack."
			end

			if game.rng.events:random() < 0.20 then
				if Artifacts.grant(game.player, "exploratoris_ephemeris", game.floor, game.current_region.name, "Fallen Explorer") then
					msg = msg .. " Their journal survives."
				end
			end

			return {message = msg}
		end,
	},

	torn_satchel = {
		cancel_index = 2,
		message = "A torn satchel lies discarded in the shadows.",
		options = {"Search", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local gold = game.rng.events:random(2, 4)
			local gold_msg = Reward.gold(game.player, gold, "torn_satchel")

			local msg = gold_msg

			if game.rng.events:random() < 0.35 then
				Consumables.grant(game.player, "ration")
				msg = msg .. " A ration remains."
			end

			return {message = msg}
		end,
	},

	pilgrim_pack = {
		cancel_index = 2,
		message = "A weathered pack rests near the shrine. Pilgrim's belongings.",
		options = {"Search", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local gold = game.rng.events:random(1, 3)
			local gold_msg = Reward.gold(game.player, gold, "pilgrim_pack")

			local msg = gold_msg

			if Equipment.grant(game.player, "pilgrims_staff", game.floor, game.current_region.name, "Pilgrim Pack") then
				msg = msg .. " A weathered staff rests beside the pack."
				game.messages:push_passive("Recovered\nPilgrim's Staff")
			elseif Equipment.has_id(game.player, "pilgrims_staff") then
				msg = msg .. " A familiar staff rests beside the pack."
			end

			if game.rng.events:random() < 0.50 then
				Consumables.grant(game.player, "ration")
				msg = msg .. " Rations, untouched."
			end

			if not Artifacts.has(game.player, "preces_fragmentum") then
				Artifacts.grant(game.player, "preces_fragmentum", game.floor, game.current_region.name, "Pilgrim Pack")
				msg = msg .. " Inside, a strip of parchment with faded words."
			end

			return {message = msg}
		end,
	},

	hidden_cache = {
		cancel_index = 2,
		message = "You notice disturbed stonework. Something is hidden here.",
		options = {"Investigate", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local gold = game.rng.events:random(8, 12)
			local gold_msg = Reward.gold(game.player, gold, "hidden_cache")

			local msg = gold_msg

			if Artifacts.grant(game.player, "melted_coin", game.floor, game.current_region.name, "Hidden Cache") then
				msg = msg .. " A melted coin is among the contents."
			end

			-- Equipment: fill-missing logic for Rusted Machete / Hollow Coin
			local player = game.player
			local owns_machete = Equipment.has_id(player, "rusted_machete")
			local owns_coin = Equipment.has_id(player, "hollow_coin")

			if owns_machete and not owns_coin then
				if Equipment.grant(player, "hollow_coin", game.floor, game.current_region.name, "Hidden Cache") then
					msg = msg .. " A coin with no center glints in the dust."
					game.messages:push_passive("Recovered\nHollow Coin")
				end
			elseif owns_coin and not owns_machete then
				if Equipment.grant(player, "rusted_machete", game.floor, game.current_region.name, "Hidden Cache") then
					msg = msg .. " A rusted machete lies wedged between stones."
					game.messages:push_passive("Recovered\nRusted Machete")
				end
			elseif not owns_machete and not owns_coin then
				local roll = game.rng.events:random()
				if roll < 0.80 then
					if Equipment.grant(player, "rusted_machete", game.floor, game.current_region.name, "Hidden Cache") then
						msg = msg .. " A rusted machete lies wedged between stones."
						game.messages:push_passive("Recovered\nRusted Machete")
					end
				else
					if Equipment.grant(player, "hollow_coin", game.floor, game.current_region.name, "Hidden Cache") then
						msg = msg .. " A coin with no center glints in the dust."
						game.messages:push_passive("Recovered\nHollow Coin")
					end
				end
			end

			local rng = game.rng.events:random()
			if rng < 0.30 then
				Consumables.grant(game.player, "bandage")
				msg = msg .. " Bandages, preserved."
			elseif rng < 0.50 then
				Consumables.grant(game.player, "ration")
				msg = msg .. " Rations, still sealed."
			end

			if game.rng.events:random() < 0.25 then
				if Artifacts.grant(game.player, "sigillum_fractum", game.floor, game.current_region.name, "Hidden Cache") then
					msg = msg .. " A broken seal lies behind loose stonework."
				end
			end

			return {message = msg}
		end,
	},

	forgotten_shrine = {
		cancel_index = 2,
		message = "A small shrine, long forgotten. Only a fractured idol remains.",
		options = {"Take the Idol", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local gold = game.rng.events:random(1, 3)
			local gold_msg = Reward.gold(game.player, gold, "forgotten_shrine")
			local msg = gold_msg

			if Equipment.grant(game.player, "echo_talisman", game.floor, game.current_region.name, "Forgotten Shrine") then
				msg = msg .. " An echo talisman hums beneath the idol."
				game.messages:push_passive("Recovered\nEcho Talisman")
			elseif Equipment.has_id(game.player, "echo_talisman") then
				msg = msg .. " A familiar talisman hums beneath the idol."
			end

			if not Artifacts.has(game.player, "cracked_idol") then
				Artifacts.grant(game.player, "cracked_idol", game.floor, game.current_region.name, "Forgotten Shrine")
				msg = msg .. " The idol feels warm to the touch."
			end

			return {message = msg}
		end,
	},

	watcher_remains = {
		cancel_index = 2,
		message = "The remains of a watcher lie curled in the shadows.",
		options = {"Search", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local gold = game.rng.events:random(1, 3)
			local gold_msg = Reward.gold(game.player, gold, "watcher_remains")
			local msg = gold_msg

			if Equipment.grant(game.player, "veil_hook", game.floor, game.current_region.name, "Watcher Remains") then
				msg = msg .. " A hooked blade rests among the bones."
				game.messages:push_passive("Recovered\nVeil Hook")
			elseif Equipment.has_id(game.player, "veil_hook") then
				msg = msg .. " A familiar hooked blade rests among the bones."
			end

			return {message = msg}
		end,
	},

	charred_remains = {
		cancel_index = 2,
		message = "Scorched remains smolder in a hollow. The fire was recent.",
		options = {"Search", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local msg = ""

			if Equipment.grant(game.player, "ash_charm", game.floor, game.current_region.name, "Charred Remains") then
				msg = msg .. " A fragment of ash charm survives the flames."
				game.messages:push_passive("Recovered\nAsh Charm")
			elseif Equipment.has_id(game.player, "ash_charm") then
				msg = msg .. " A familiar fragment of ash charm survives the flames."
			end

			if msg == "" then
				msg = "Nothing remains but ash."
			end

			return {message = msg}
		end,
	},

	hidden_cache_scout = {
		cancel_index = 2,
		message = "You noticed disturbed stonework during the fight.",
		options = {"Investigate", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local gold = game.rng.events:random(8, 12)
			local tier = (event.poi.poi and event.poi.poi.scout_tier) or "read"
			local mult = {
				glimpse = 1,
				read = 1,
				understand = 1.5,
				insight = 1.8,
				revelation = 2,
			}
			gold = math.floor(gold * (mult[tier] or 1))
			local gold_msg = Reward.gold(game.player, gold, "hidden_cache_scout")

			local msg = gold_msg

			if Artifacts.grant(game.player, "melted_coin", game.floor, game.current_region.name, "Hidden Cache") then
				msg = msg .. " A melted coin is among the contents."
			end

			local rng = game.rng.events:random()
			if rng < 0.35 then
				Consumables.grant(game.player, "bandage")
				msg = msg .. " Bandages inside."
			elseif rng < 0.60 then
				Consumables.grant(game.player, "ration")
				msg = msg .. " Rations inside."
			end

			if game.rng.events:random() < 0.20 then
				if Artifacts.grant(game.player, "sigillum_fractum", game.floor, game.current_region.name, "Hidden Cache") then
					msg = msg .. " A broken seal lies among the contents."
				end
			end

			return {message = msg}
		end,
	},

	corpse_loot = {
		cancel_index = 2,
		message = "Search the remains?",
		options = {"Search", "Leave"},
		resolve = function(game, event, choice)
			if choice == 2 then
				return {message = nil}
			end

			local prop = event.poi
			local loot = prop.loot or {}
			local items = {}

			if loot.gold and loot.gold > 0 then
				local before = game.player.gold
				Reward.gold(game.player, loot.gold, "sentinel_cache")
				table.insert(items, (game.player.gold - before) .. " gold")
			end

			if loot.veil_shards and loot.veil_shards > 0 then
				game.player.veil_shards =
					(game.player.veil_shards or 0) + loot.veil_shards
				local label = loot.veil_shards == 1
					and "Veil Shard"
					or "Veil Shards"
				table.insert(items, loot.veil_shards .. " " .. label)
			end

			if loot.consumables then
				local names = {
					bandage = "Bandage",
					ration = "Ration",
				}
				for _, item in ipairs(loot.consumables) do
					Consumables.grant(game.player, item)
					table.insert(items, names[item] or item)
				end
			end

			if loot.relics then
				for _, relic_id in ipairs(loot.relics) do
					Relics.grant(game.player, relic_id)
				end
			end

			if loot.equipment then
				for _, eq in ipairs(loot.equipment) do
					local inst = Equipment.grant(
						game.player,
						eq.id,
						eq.floor,
						eq.region,
						eq.source
					)
					if inst then
						local def = Equipment.def(eq.id)
						if def then
							game.messages:push_passive("Recovered\n" .. def.name)
						end
					elseif Equipment.has_id(game.player, eq.id) then
						local def = Equipment.def(eq.id)
						if def then
							loot.sentinel_msg = "The sentinel's remains yield nothing new — the "
								.. def.name:lower()
								.. " is already yours."
						end
					end
				end
			end

			if loot.artifacts then
				for _, art in ipairs(loot.artifacts) do
					Artifacts.grant(
						game.player,
						art.id,
						art.floor,
						art.region,
						art.source
					)
				end
			end

			if loot.relic_msg then
				game.messages:push_passive(loot.relic_msg)
			end
			if loot.sentinel_msg then
				game.messages:push_passive(loot.sentinel_msg)
			end

			local msg = #items > 0
				and table.concat(items, ", ") .. "."
				or "Nothing of value remains."
			return {message = msg}
		end,
	},
}

return EVENT_DEFS
