local Equipment = require("engine.runtime.equipment")

local M = {}

function M.ambush_chance(player)
	return math.max(0,30-(player.stats.resolve-1)*5)
end

function M.vitality(player, amount)
	local before = player.stats.vitality
	if before >= Equipment.effective_max_vitality(player) then
		return "Already at full Vitality."
	end
	if player.buff_doubled then
		amount = amount * 2
		player.buff_doubled = nil
	end

	player.stats.vitality = math.min(
		player.stats.vitality + amount,
		Equipment.effective_max_vitality(player)
	)
	return "+" .. (player.stats.vitality - before) .. " Vitality."
end

local blessings = {
	["Blessing of Ash"] = "resolve",
	["Blessing of Sight"] = "perception",
	["Blessing of Might"] = "strength",
	["Blessing of Discovery"] = "perception",
}

function M.blessing(player, name)
	local stat = assert(blessings[name], "unknown blessing")
	local amount = player.blessing_doubled and 2 or 1
	player.stats[stat] = player.stats[stat] + amount
	table.insert(player.blessings, name)
	return ("%s: +%d %s."):format(name, amount, (stat:gsub("^%l", string.upper)))
end

local GOLD_MESSAGES = {
	fallen_explorer    = "Several tarnished coins remain among the explorer's belongings.",
	pilgrim_pack       = "A small pouch of coins is tucked inside the pack.",
	torn_satchel       = "Coins spill from the torn satchel.",
	hidden_cache       = "Coins were hidden among the stones.",
	hidden_cache_scout = "Your observation reveals a stash concealed within the stonework.",
	shrine_altar       = "An offering of gold rests at the base.",
	ruin_debris        = "A single coin glints in the debris.",
	ruin_statue        = "You find gold near the statue's base.",
	side_door          = "A few coins lie scattered on the floor.",
	sentinel_cache     = "A cache of gold survives beneath the chamber.",
	sentinel_consolation = "The sentinel's chamber holds scattered gold.",
	reliquary          = "Scattered gold surrounds the reliquary.",
	forgotten_shrine   = "A few ancient coins lie amid the rubble.",
}

function M.gold(player, amount, source)
	local mult = (player.equipment_mods
		and player.equipment_mods.gold_mult)
		or 0
	if mult > 0 then
		local hundredths = (player.gold_remainder or 0) + amount*math.floor(mult*100+0.5)
		amount = amount + math.floor(hundredths/100)
		player.gold_remainder = hundredths%100
	end
	player.gold = player.gold + amount
	return (GOLD_MESSAGES[source] or "You find coins.") .. " +" .. amount .. " gold."
end

function M.veil_shards(player, amount)
	player.veil_shards = (player.veil_shards or 0) + amount
end

return M
