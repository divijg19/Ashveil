
local WEAPON_DEFS = {
	glass_rod = {id="glass_rod",kind="weapon",name="Glass Rod",desc="+2 Scout, -1 Max Vitality.",
		effect={scout=2,vitality=-1},inspect="A hairline crack runs through every reflection."},
	tuning_fork = {id="tuning_fork",kind="weapon",name="Tuning Fork",desc="+1 Scout and +1 Veil Affinity.",
		effect={scout=1,veil_affinity=1},inspect="Two notes, almost but never quite in tune."},
	echo_sickle = {id="echo_sickle",kind="weapon",name="Echo Sickle",desc="+2 Variant damage, -1 Scout.",
		effect={variant_damage=2,scout=-1},inspect="Its shadow arcs a little further than the steel."},
	surveyors_knife = {
		id = "surveyors_knife",
		name = "Surveyor's Knife",
		short = "Knife",
		kind = "weapon",
		desc = "+1 Attack. A blade worn smooth by unanswered questions.",
		effect = { attack = 1 },
		inspect = "The edge tells stories of paths taken and not taken.",
	},
	pilgrims_staff = {
		id = "pilgrims_staff",
		name = "Pilgrim's Staff",
		short = "Staff",
		kind = "weapon",
		desc = "+1 Veil Affinity. Worn by those who walk until the end.",
		effect = { veil_affinity = 1 },
		inspect = "Every step wears it down. Every step makes it stronger.",
	},
	veil_hook = {
		id = "veil_hook",
		name = "Veil Hook",
		short = "Hook",
		kind = "weapon",
		desc = "+1 Scout. A hooked blade for pulling back what lies beneath.",
		effect = { scout = 1 },
		inspect = "It trembles when the veil grows thin.",
	},
	wardens_blade = {
		id = "wardens_blade",
		name = "Warden's Blade",
		short = "Blade",
		kind = "weapon",
		desc = "+1 Variant Damage. Forged to end what should not persist.",
		effect = { variant_damage = 1 },
		inspect = "It remembers every sentinel it was meant to be.",
	},
	rusted_machete = {
		id = "rusted_machete",
		name = "Rusted Machete",
		short = "Machete",
		kind = "weapon",
		desc = "+1 Attack, -1 Scout. Heavy, but it cuts.",
		effect = { attack = 1, scout = -1 },
		inspect = "The rust is not age. It is thirst.",
	},
}

local CHARM_DEFS = {
	ember_ring = {id="ember_ring",kind="charm",name="Ember Ring",desc="+1 Attack, -1 Max Vitality.",
		effect={attack=1,vitality=-1},inspect="The last spark of a fire that never went out."},
	threaded_compass = {id="threaded_compass",kind="charm",name="Threaded Compass",desc="+1 Scout, +10% Gold.",
		effect={scout=1,gold_mult=0.1},inspect="A brass needle points toward distant footsteps."},
	pilgrim_bell = {id="pilgrim_bell",kind="charm",name="Pilgrim Bell",desc="+1 Veil Affinity and +1 Variant damage.",
		effect={veil_affinity=1,variant_damage=1},inspect="The clapper moves without a sound."},
	hearth_stone = {id="hearth_stone",kind="charm",name="Hearth Stone",desc="+2 Max Vitality, -1 Scout.",
		effect={vitality=2,scout=-1},inspect="It is hard to focus on anything but the warmth."},
	hollow_coin = {
		id = "hollow_coin",
		name = "Hollow Coin",
		short = "Coin",
		kind = "charm",
		desc = "+10% Gold gained. A coin with nothing at its center.",
		effect = { gold_mult = 0.1 },
		inspect = "Some say it was the first currency. Others say it never was.",
	},
	prayer_knot = {
		id = "prayer_knot",
		name = "Prayer Knot",
		short = "Knot",
		kind = "charm",
		desc = "+1 Veil Affinity. A knot tied in the moment between breaths.",
		effect = { veil_affinity = 1 },
		inspect = "The threads lead nowhere. That is the point.",
	},
	echo_talisman = {
		id = "echo_talisman",
		name = "Echo Talisman",
		short = "Talisman",
		kind = "charm",
		desc = "+1 Scout. It hums with the voices of forgotten explorers.",
		effect = { scout = 1 },
		inspect = "Hold it to your ear and you will hear where you are going.",
	},
	ash_charm = {
		id = "ash_charm",
		name = "Ash Charm",
		short = "Charm",
		kind = "charm",
		desc = "+1 Max Vitality. A fragment of something that endured the fire.",
		effect = { vitality = 1 },
		inspect = "It is warm. It is still burning.",
	},
}

local ALL_DEFS = {}
for id, def in pairs(WEAPON_DEFS) do ALL_DEFS[id] = def end
for id, def in pairs(CHARM_DEFS) do ALL_DEFS[id] = def end


local M = {}

function M.def(id)
	return ALL_DEFS[id]
end

function M.find_instance(player, instance_id)
	if not player or not player.inventory or not player.inventory.equipment then
		return nil
	end
	for _, instance in ipairs(player.inventory.equipment) do
		if instance.instance_id == instance_id then
			return instance
		end
	end
	return nil
end

function M.has_id(player, id)
	if not player or not player.inventory or not player.inventory.equipment then
		return false
	end
	for _, inst in ipairs(player.inventory.equipment) do
		if inst.id == id then return true end
	end
	return false
end

function M.equipped_instance(player, slot)
	if not player or not player.equipment then return nil end
	local instance_id = player.equipment[slot]
	if not instance_id then return nil end
	return M.find_instance(player, instance_id)
end

function M.grant(player, id, floor, region, source)
	local def = ALL_DEFS[id]
	if not def or not player or not player.inventory then
		return nil
	end

	-- v0.8.7: refuse duplicate id (recovered objects, not loot)
	if M.has_id(player, id) then
		return nil
	end

	player.next_equipment_id = (player.next_equipment_id or 0) + 1
	player.inventory.equipment = player.inventory.equipment or {}
	local instance = {
		id = id,
		instance_id = player.next_equipment_id,
		floor = floor,
		region = region,
		source = source,
	}
	table.insert(player.inventory.equipment, instance)
	return instance
end

function M.modifiers(player, equipment)
	local mods = {
		attack = 0,
		scout = 0,
		veil_affinity = 0,
		vitality = 0,
		gold_mult = 0,
		variant_damage = 0,
	}
	if not player then
		return mods
	end
	for _, instance_id in pairs(equipment) do
		local instance = M.find_instance(player, instance_id)
		if instance then
			local def = ALL_DEFS[instance.id]
			if def and def.effect then
				for k, v in pairs(def.effect) do
					mods[k] = (mods[k] or 0) + v
				end
			end
		end
	end
	return mods
end

function M.effective_max_vitality(player)
	local base = player.base_max_vitality or 10
	return base + (player.equipment_mods and player.equipment_mods.vitality or 0)
end

local function refresh_mods(player)
	player.equipment_mods = M.modifiers(player, player.equipment)
	player.stats.vitality = math.min(player.stats.vitality, M.effective_max_vitality(player))
end

function M.apply_loadout(player, prep)
	player.equipment = {weapon = prep.weapon or nil, charm = prep.charm or nil}
	player.stance = prep.stance
	refresh_mods(player)
end

function M.equip(player, slot, instance_id)
	if not player or not player.equipment then return false end
	local item = M.find_instance(player, instance_id)
	if not item then return false end
	local def = ALL_DEFS[item.id]
	if not def or def.kind ~= slot then return false end
	player.equipment[slot] = instance_id
	refresh_mods(player)
	return true
end

function M.unequip(player, slot)
	if not player or not player.equipment then return false end
	if not player.equipment[slot] then return false end
	player.equipment[slot] = nil
	refresh_mods(player)
	return true
end

return M
