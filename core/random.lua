local M = {}
local domains = {"movement","combat","events","loot"}

-- Map generation still uses LÖVE's shared generator. Restore it even if a
-- generator assertion fails so a failed seed never contaminates another run.
function M.world(state,fn,...)
	local previous=love.math.getRandomState()
	if type(state)=="number" then love.math.setRandomSeed(state)
	else love.math.setRandomState(state) end
	local ok,result=pcall(fn,...)
	local updated=love.math.getRandomState()
	love.math.setRandomState(previous)
	if not ok then error(result,0) end
	return updated,result
end

function M.new(seed)
	local streams={}
	for i,domain in ipairs(domains) do streams[domain]=love.math.newRandomGenerator(seed,i) end
	return streams
end

function M.snapshot(streams)
	local states={}
	for _,domain in ipairs(domains) do states[domain]=streams[domain]:getState() end
	return states
end

function M.restore(streams,states)
	if not states then return end -- Checkpoints predating separate simulation streams.
	for _,domain in ipairs(domains) do streams[domain]:setState(states[domain]) end
end

return M
