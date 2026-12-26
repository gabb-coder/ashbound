class_name HamletRooms
extends RefCounted
## What stands in the rooms of a HamletHouse that is open.


## The hearth, half a floor over it, and what was too heavy to carry away. It
## leaves more than a metre free along the front, and across from there to the
## back: one gets from each way out to the other.
static func furnish(house: HamletHouse, keep: int) -> void:
	var near: float = HamletHouse.THICK - house.half_long()
	house.put(&"hearth", Vector3(near + 0.35, 0.0, 0.0), 90.0, Vector3.ONE, house.luck())
	if house.bays < 3:
		return
	if house.storeys > 1 and keep > 0:
		var long: float = keep * HamletHouse.BAY - HamletHouse.THICK
		house.put(
			&"floor_left" if house.rng.randf() < 0.6 else &"joists",
			Vector3(near + long * 0.5, HamletHouse.STOREY - 0.12, 0.0), 0.0,
			Vector3(long, 0.2, 5.1), house.luck()
		)
	if house.storeys > 1:
		house.put(&"stair_stub", Vector3(near + 1.1, 0.0, -HamletHouse.BAY + 0.5), 180.0)
	var is_long: bool = house.bays > 3
	var things: Array[Array] = [
		[&"dresser", Vector3(near + 4.75, 0.0, -HamletHouse.BAY + 0.23), 0.0],
		[&"old_table", Vector3(near + 4.6, 0.0, 0.3), house.rng.randf_range(-8.0, 8.0)],
	]
	if is_long:
		things.append([&"bed_frame", Vector3(near + 7.2, 0.0, 0.55), 90.0])
	for thing: Array in things:
		if house.rng.randf() < 0.75:
			house.put(thing[0], thing[1], thing[2], Vector3.ONE, house.luck(), false)
	house.put(
		&"rubble", Vector3(near + 4.2, 0.0, 1.2), house.rng.randf_range(0.0, 180.0), Vector3.ONE,
		house.luck(), false
	)
