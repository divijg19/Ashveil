local Pages = require("systems.pages")

return function(p, current)
	local links={}
	if current~="character" then links[#links+1]="[C] Character" end
	if current~="inventory" and Pages.inventory(p) then links[#links+1]="[I] Inventory" end
	if current~="equipment" and Pages.gear(p) then links[#links+1]="[G] Equipment" end
	return table.concat(links,"   ")
end
