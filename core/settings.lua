local M = {
	{key="scale", title="Interface scale", values={"Auto",100,125,150,175,200}},
	{key="zoom", title="World zoom", values={100,125,150,75}},
	{key="contrast", title="High contrast", values={"Off","On"}},
	{key="motion", title="Reduced motion", values={"Off","On"}},
	{key="duration", title="Notice duration (seconds)", values={3,5,8,12}},
	{key="assist", title="Show seal sequence during recall", values={"Off","On"}},
	{key="vsync", title="Vertical sync", values={"On","Off"}},
	{key="hints", title="Exploration hints", values={"On","Off"}},
	{key="camera", title="Camera follow", values={"Instant","Smooth"}},
}

function M.load()
	local raw = love.filesystem.read("preferences.txt") or ""
	for _, option in ipairs(M) do
		local index = tonumber(raw:match(option.key.."=(%d+)"))
		if option.key == "motion" and not index and love.filesystem.getInfo("reduced-motion") then index = 2 end
		option.index = option.values[index] and index or 1
		M[option.key] = option.values[option.index]
	end
	M.bindings = {}
	for key, action in raw:gmatch("bind:(%w+)=(%w+)") do
		if key:match("^[a-z]$") and action:match("^[a-z]$") then M.bindings[key] = action end
	end
end

function M.save()
	local lines = {}
	for _, option in ipairs(M) do lines[#lines+1] = option.key.."="..option.index end
	for key, action in pairs(M.bindings) do lines[#lines+1] = "bind:"..key.."="..action end
	M.error = not love.filesystem.write("preferences.txt", table.concat(lines,"\n"))
end

function M.change(i, delta)
	local option = M[i]
	option.index = (option.index-1+delta)%#option.values+1
	M[option.key] = option.values[option.index]
	if option.key == "vsync" then love.window.setVSync(M.vsync == "On" and 1 or 0) end
	M.save()
end

function M.physical(action)
	for key, bound in pairs(M.bindings) do
		if action == bound then return key end
	end
	return action
end

function M.swap(action,key)
	local old = M.physical(action)
	M.bindings[old], M.bindings[key] = M.bindings[key] or key, action
	M.save()
end

function M.prompt(text)
	return (text:gsub("%[([A-Z]+)%]",function(keys)
		return "["..keys:gsub(".",function(k) return M.physical(k:lower()):upper() end).."]"
	end))
end

M.load()
return M
