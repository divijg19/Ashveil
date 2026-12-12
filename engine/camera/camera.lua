local Camera = {}

Camera.__index = Camera

function Camera:new()
	local obj = {
		x = 0,
		y = 0,
	}

	setmetatable(obj, self)

	return obj
end

function Camera:center_on(px, py)
	self.x = px
	self.y = py
end

function Camera:follow(px,py,dt)
	if math.abs(px-self.x)+math.abs(py-self.y)>3 then return self:center_on(px,py) end
	local remaining=math.exp(-22*dt)
	self.x,self.y = px+(self.x-px)*remaining,py+(self.y-py)*remaining
	if math.abs(px-self.x)+math.abs(py-self.y)<0.005 then self:center_on(px,py) end
end

return Camera
