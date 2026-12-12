local Intent = require("systems.intent")
local Tells = require("systems.tells")
local Knowledge = require("systems.knowledge")
local Dice = require("systems.dice")
local Scout = require("systems.scout")
local Variants = require("engine.runtime.variants")

local M = {}
local stashChance = {understand=0.15, insight=0.25, revelation=0.35}

function M.attack(stats, mods, stance)
	return stats.strength + mods.attack + (stance == "aggressive" and 1 or 0)
end

function M.scout_bonus(stats, mods, stance)
	local adjustment = stance == "focused" and 3 or (stance == "aggressive" and -3 or 0)
	return stats.perception + mods.scout + adjustment
end

function M.begin_turn(game,action)
	local c = game.combat
	local arch = c.enemy.archetype
	local variant = c.variant and Variants.def(c.variant)
	if arch=="penitent" and c.enemy_intent=="defend" then
		c.enemy_intent="heavy_attack"
	elseif arch=="husk" and action=="attack" and c.last_action=="attack" then
		c.enemy_intent="defend"
	elseif arch=="keeper" and (action=="brace" or action=="scout") then
		c.enemy_intent=action=="brace" and "recover" or "attack"
	else
		c.enemy_intent = Intent.select_intent(game.rng.combat,arch, c.enemy_hp, c.enemy_max_hp, variant and variant.tendency)
	end
	c.last_action=action
	local tell = Tells.select_tell(game.flavor, arch, c.enemy_intent)
	local memory = Tells.get_recognition_tell(arch, Knowledge.tier(game.player, arch))
	c.tell = memory ~= "" and tell.text .. " " .. memory or tell.text
end

function M.reading(c,p)
	local bonus = c.scout_bonus + M.scout_bonus(p.stats, p.equipment_mods, p.stance) + (p.clarity and 4 or 0)
	if c.modifier == "shadows" then bonus = bonus - 2 end
	return bonus
end

local function scout(game, c, p)
	local bonus = M.reading(c,p)
	c.scout_bonus = 0
	local tier = game.wound_anomaly_active and "glimpse" or Dice.roll(game.rng.combat,bonus).level
	if not game.wound_anomaly_active then p.clarity = nil end
	local result = Scout.resolve(c, p, tier)
	c.scout_tier = tier
	c.scout_observation = game.wound_anomaly_active and "The Wound obscures your reading." or result.message
	c.insight_turns = math.max(c.insight_turns, result.insight_turns)
	local chance = stashChance[tier]
	if chance and game.rng.loot:random() < chance then
		c._scout_found_stash = true
		c._scout_tier_for_stash = tier
		c.scout_observation = c.scout_observation .. " You notice disturbed stonework."
	end
	if result.new_fact_text then return "Learned: " .. result.new_fact_text end
	return "Scout: " .. tier .. "."
end

local function respond(c, p, name)
	local base = Intent.intent_damage(c.enemy_intent, c.enemy.archetype)
	if base > 0 then
		local damage = base
		if p.stance == "aggressive" then damage = damage + 1 end
		if p.stance == "guarded" then damage = math.max(1, damage-1) end
		local braced = c.brace_active
		if braced then
			damage = math.max(0, damage-1)
			c.brace_active = false
		end
		c.player_hp = math.max(0, c.player_hp - damage)
		p.stats.vitality = c.player_hp
		local hit = c.enemy_intent == "heavy_attack" and "heavy strike" or "strike"
		return ("%s's %s: %d damage.%s"):format(name, hit, damage, braced and " Brace absorbed 1." or "")
	end
	if c.enemy_intent == "recover" then
		local amount = Intent.archetype_rule(c.enemy.archetype, "recover_amount") or 1
		local restored = math.min(c.enemy_max_hp - c.enemy_hp, amount)
		c.enemy_hp = c.enemy_hp + restored
		if restored == 0 then return name .. " is already at full Vitality." end
		c.damage_feedback = {text="+" .. restored, timer=1.5}
		return name .. " recovers " .. restored .. " Vitality."
	end
	return name .. " braces." .. (c.enemy.archetype == "sentinel" and " The Veil echoes." or "")
end

function M.resolve(game, action)
	local c, p = game.combat, game.player
	local variant = c.variant and Variants.def(c.variant)
	local name = variant and variant.name or c.enemy.display_name or c.enemy.archetype
	if action == "flee" then return "You flee the encounter.", "flee" end
	if action ~= "attack" and action ~= "brace" and action ~= "scout" then return end
	-- Insight covers decisions, not frames. Consume an existing turn before
	-- resolving Scout so a new revelation remains useful for two more turns.
	c.insight_turns = math.max(0, c.insight_turns - 1)
	local text
	if action == "attack" then
		local damage = M.attack(p.stats, p.equipment_mods, p.stance)
		if c.variant then damage = damage + p.equipment_mods.variant_damage end
		if c.enemy_intent == "defend" then damage = math.max(1, damage-1) end
		damage = math.min(c.enemy_hp, damage)
		c.enemy_hp = c.enemy_hp - damage
		c.damage_feedback = {text="-" .. damage, timer=1.5}
		text = "You strike for " .. damage .. "."
		if c.enemy_hp == 0 then return text .. " " .. name .. " falls.", "victory" end
	elseif action == "brace" then
		c.brace_active = true
		c.scout_bonus = math.min(6,c.scout_bonus + 2)
		text = "You brace. Next Scout +" .. c.scout_bonus .. "."
	else
		text = scout(game, c, p)
	end
	text = text .. " " .. respond(c, p, name)
	if c.player_hp == 0 then return text, "defeat" end
	M.begin_turn(game,action)
	return text
end

return M
