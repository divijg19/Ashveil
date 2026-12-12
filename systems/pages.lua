local M = {sections={"Overview","Stances","Details"}}

function M.inventory(p)
	local bag=p.inventory
	return next(bag.consumables) or next(bag.artifacts) or next(bag.key_items)
		or next(p.relics) or p.gold>0 or p.veil_shards>0
end

function M.gear(p)
	return #p.inventory.equipment>0
end

function M.journal(p)
	if #p.discovery_log>0 or next(p.discovery_flags) or next(p.relics)
		or next(p.inventory.artifacts) or next(p.inventory.key_items) then return true end
	for _,entry in pairs(p.knowledge) do
		if entry.encounters>0 then return true end
	end
	return false
end

return M
