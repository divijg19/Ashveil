local Equipment = require("engine.runtime.equipment")
local Combat = require("systems.combat")
local M = {
	stances = {"guarded", "aggressive", "focused"},
	descriptions = {
		guarded = "Reduce incoming damage by 1, to a minimum of 1.",
		aggressive = "Deal and take 1 more damage. Scout suffers -3.",
		focused = "Gain +3 to Scout.",
	},
}

function M.open(player)
	local choices = {weapon = {false}, charm = {false}, stance = M.stances}
	for _, item in ipairs(player.inventory.equipment) do
		local slot = Equipment.def(item.id).kind
		table.insert(choices[slot], item.instance_id)
	end
	return {
		cursor = 1,
		choices = choices,
		weapon = player.equipment.weapon or false,
		charm = player.equipment.charm or false,
		stance = player.stance,
	}
end

local slots = {"weapon", "charm", "stance"}

function M.stats(player, draft)
	local mods = draft and Equipment.modifiers(player,{weapon=draft.weapon,charm=draft.charm}) or player.equipment_mods
	local stance = draft and draft.stance or player.stance
	return {
		vitality=player.base_max_vitality+mods.vitality,
		attack=Combat.attack(player.stats,mods,stance),
		scout=Combat.scout_bonus(player.stats,mods,stance),
		veil=mods.veil_affinity, gold=math.floor(mods.gold_mult*100+0.5), variant=mods.variant_damage,
	}
end

function M.compare(player,draft)
	local before,after = M.stats(player),M.stats(player,draft)
	local changes = {}
	for _,key in ipairs({"vitality","attack","scout","veil","gold","variant"}) do
		if before[key] ~= after[key] then
			local label = ({vitality="Max Vitality",variant="Variant damage"})[key] or key:gsub("^%l",string.upper)
			local unit = key=="gold" and "%" or ""
			changes[#changes+1] = ("%s %d%s to %d%s"):format(label,before[key],unit,after[key],unit)
		end
	end
	if after.vitality < player.stats.vitality then
		table.insert(changes,1,"Vitality drops to "..after.vitality)
	end
	return #changes>0 and table.concat(changes,"    ") or "No numerical changes.",after
end

function M.change(prep, action)
	if action == "up" or action == "down" then
		prep.cursor = math.max(1, math.min(#slots, prep.cursor + (action == "up" and -1 or 1)))
	elseif action == "left" or action == "right" then
		local slot = slots[prep.cursor]
		local choices = prep.choices[slot]
		for i, value in ipairs(choices) do
			if value == prep[slot] then
				prep[slot] = choices[(i - 1 + (action == "right" and 1 or -1)) % #choices + 1]
				return
			end
		end
	end
end

return M
