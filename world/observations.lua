-- A remembered room carries one detail forward, keyed by room type rather
-- than coordinates (which change at every descent).
local details = {
	quiet={"A single chair faces the wall.","Dust gathers around a missing footprint.","Water beads on the ceiling."},
	shrine={"A wick burns under the stone.","Wax seals the cracks in the altar.","A handprint interrupts the prayer."},
	hall={"Hollows in the floor mark a procession.","A line of nails ends halfway up the wall.","Cobwebs sway against the draft."},
	crypt={"The lids are numbered in reverse.","A name has been cut out of every epitaph.","One burial cloth is still damp."},
	ruin={"A buried window faces upward.","Rain has worn a channel in the brick.","Roots hold a broken arch together."},
	arena={"Chalk divides the floor into unequal halves.","Tiny bells hang from the rails.","A tally stops one stroke short of ten."},
	threshold={"Two hands are carved on opposite sides of the arch.","The stair casts a shadow pointing up."},
}

local regions = {
	[1]="Daylight still reaches this far.",
	[5]="The stone feels warm through your soles.",
	[6]="The air tastes of copper.",
	[10]="A second set of footsteps stops when you do.",
	[11]="The river sounds close enough to touch.",
	[15]="Each crack opens and closes like a breath.",
	[16]="Even the dust falls soundlessly.",
	[20]="Everything here keeps time with your heart.",
	[21]="No one has named this place.",
}

return function(game,room)
	local choices=details[room.type] or details.quiet
	local p=game.player
	p.room_memories=p.room_memories or {}
	local prior=p.room_memories[room.type]
	if room.echo and prior and prior.floor<game.floor then
		local text=("You remember floor %d. %s"):format(prior.floor,prior.text)
		local flags=p.discovery_flags
		if flags.echo_name then text=text.." This time you hear Ilen calling."
		elseif flags.vow=="warmth" then text=text.." The stone is warm where you touched it."
		elseif flags.bell then text=text.." Three notes return: low, high, low." end
		return text
	end
	local detail=choices[game.flavor:random(#choices)]
	p.room_memories[room.type]={floor=game.floor,text=detail}
	return detail.." "..regions[game.current_region.floor]
end
