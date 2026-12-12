local M = {}

local VARIANTS = {
	ashen_penitent={base="penitent",name="Ashen Penitent",hp_mod=1,tendency="recover"},
	pale_husk={base="husk",name="Pale Husk",hp_mod=1,tendency="heavy_wounded"},
	deep_keeper={base="keeper",name="Deep Keeper",hp_mod=1,tendency="heavy"},
	glass_watcher={base="watcher",name="Glass Watcher",hp_mod=1,tendency="heavy"},
	veteran_brute = {
		base = "brute",
		name = "Veteran Brute",
		hp_mod = 2,
		tendency = "recover",
	},
	silent_stalker = {
		base = "stalker",
		name = "Silent Stalker",
		hp_mod = 1,
		tendency = "heavy",
	},
	elder_watcher = {
		base = "watcher",
		name = "Elder Watcher",
		hp_mod = 2,
		tendency = "recover",
	},
	zealot_fanatic = {
		base = "fanatic",
		name = "Zealot Fanatic",
		hp_mod = 1,
		tendency = "heavy_wounded",
	},
}

local BY_ARCHETYPE = {}
for id, def in pairs(VARIANTS) do
	local pool = BY_ARCHETYPE[def.base] or {}
	pool[#pool+1] = id
	BY_ARCHETYPE[def.base] = pool
end
for _,pool in pairs(BY_ARCHETYPE) do table.sort(pool) end

function M.def(variant_id)
	return VARIANTS[variant_id]
end

function M.roll_variant(floor, archetype)
	if floor < 5 or not BY_ARCHETYPE[archetype] then
		return nil
	end

	local chance
	if floor <= 9 then
		chance = 0.10
	elseif floor <= 14 then
		chance = 0.25
	else
		chance = 0.40
	end

	if love.math.random() < chance then
		local pool = BY_ARCHETYPE[archetype]
		return pool[#pool==1 and 1 or love.math.random(#pool)]
	end

	return nil
end

return M
