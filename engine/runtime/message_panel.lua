local Settings = require("core.settings")
local Panel = {}
Panel.__index = Panel

function Panel.new()
	return setmetatable({queue = {}, notices = {}}, Panel)
end

function Panel:push(text)
	if text and text ~= "" then table.insert(self.queue, text) end
end

function Panel:push_passive(text)
	if not text or text == "" then return end
	local last = self.notices[#self.notices]
	if last and last.text == text then return end
	table.insert(self.notices, {text = text, remaining = Settings.duration})
end

function Panel:has_active()
	return self.queue[1] ~= nil
end

function Panel:acknowledge()
	if self:has_active() then table.remove(self.queue, 1) end
end

function Panel:update(dt)
	local notice = self.notices[1]
	if self:has_active() or not notice then return end
	notice.remaining = notice.remaining - dt
	if notice.remaining <= 0 then table.remove(self.notices, 1) end
end

function Panel:current()
	if self:has_active() then
		return {text = self.queue[1], is_waiting = true, alpha = 1}
	end
	local notice = self.notices[1]
	if notice then
		return {text = notice.text, alpha = math.min(1, notice.remaining * 4)}
	end
end

return Panel
