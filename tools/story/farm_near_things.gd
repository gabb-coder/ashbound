extends RefCounted
## What stands and lies near the people in Cold Acre's yard, in x and z from
## its middle (lay_fields.gd, with farm_things.gd): what they look over, to
## and past from where the drag marks run. Of all this only the things in SOLID
## can be walked into on the levelled ground (40 m), each against a wall that
## was there before or at the rim to the south and the east; the rest there lies
## flat. Past the rim it stands as high as it likes, for the ground falls away
## and hides what is low.

const YARD: Dictionary = {"burn": 0.35}
## The top of the broken tiles that cover the yard between its walls, m.
const TILES: float = 0.03
const SOLID: Array[Array] = [
	# A cart run into the corner of the yard and let down on its shafts.
	[&"cart_small", 4.9, 0.72, 183.0, Vector3.ONE],
	[&"trough", -17.32, -3.4, 90.0, Vector3.ONE],
	[&"hay_rack", -11.3, 1.25, 180.0, Vector3.ONE],
	[&"butt", 5.0, -13.9, 0.0, Vector3.ONE],
	# Along the house's south side, new beams for the byre's roof.
	[&"baulk_stack", 15.2, -3.72, 0.0, Vector3(4.2, 0.95, 1.2)],
	# Toward the rim, on the way out: loaded, and never taken any further.
	[&"cart_big", 24.8, 18.0, -110.0, Vector3.ONE],
]
## Along the feet of walls: x, z, which way the wall is seen from (its yaw) and
## how long and how high it grows there.
const AT_WALLS: Array[Vector4] = [
	Vector4(-17.55, -7.6, 90, 0.34), Vector4(-17.5, -0.4, 90, 0.26), Vector4(-15.6, 1.5, 180, 0.3),
	Vector4(-7.8, 1.5, 180, 0.32), Vector4(-0.9, 1.5, 180, 0.24), Vector4(-15.4, 2.5, 0, 0.32),
	Vector4(-10.4, 2.5, 0, 0.26), Vector4(0.2, 2.5, 0, 0.3), Vector4(4.6, 2.5, 0, 0.34),
	Vector4(-18.5, -9.6, -90, 0.34), Vector4(-18.5, -2.8, -90, 0.26), Vector4(1.0, -14.2, 0, 0.3),
	Vector4(10.4, -4.2, 0, 0.32), Vector4(18.4, -4.2, 0, 0.28), Vector4(20.3, -8.0, 90, 0.34),
	Vector4(-7.2, 23.2, 180, 0.3), Vector4(3.4, 23.2, 180, 0.34), Vector4(5.3, 26.0, 90, 0.3),
	Vector4(5.3, 30.4, 90, 0.34), Vector4(-9.3, 27.0, -90, 0.3),
]
## Dead grass that has come up through the yard's joints and over the level
## ground from its edges, in swathes: x, z, how wide and how high, m.
const SWATHES: Array[Vector4] = [
	Vector4(-14.6, -10.8, 4.0, 0.2), Vector4(-14.4, -1.8, 3.6, 0.2),
	Vector4(1.4, -10.6, 4.0, 0.2), Vector4(2.8, -3.4, 4.4, 0.18),
	Vector4(-1.6, -5.4, 3.4, 0.12),
	Vector4(13.4, 5.2, 5.2, 0.26), Vector4(21.8, 6.4, 4.6, 0.28), Vector4(26.4, 15.6, 5.4, 0.3),
	Vector4(31.4, 21.6, 5.6, 0.3),
	Vector4(35.6, 26.2, 5.6, 0.3),
	Vector4(16.4, 30.8, 5.0, 0.28), Vector4(12.4, 35.8, 5.6, 0.3),
	Vector4(17.8, 19.2, 4.2, 0.22), Vector4(3.2, 37.2, 5.6, 0.3),
	Vector4(-14.6, 33.6, 5.4, 0.3), Vector4(-15.8, 22.4, 5.0, 0.28), Vector4(-22.4, 15.2, 5.4, 0.3),
	Vector4(-26.8, 3.4, 5.4, 0.3), Vector4(-33.0, 11.0, 5.6, 0.3),
	Vector4(-24.2, -8.6, 4.4, 0.24), Vector4(-27.0, -30.6, 5.0, 0.3),
	Vector4(-32.6, -31.0, 5.6, 0.3), Vector4(-22.8, -30.4, 5.4, 0.3),
	Vector4(18.0, -25.4, 5.4, 0.28),
	Vector4(27.6, -5.0, 5.0, 0.26),
]
## Clumps of it close together, where the scatter leaves the ground bare: on
## both sides of the way in, between the loaded cart and the shed, and on the
## ledge from where one looks down into it all.
const CLUMPS: Array[Vector2] = [
	Vector2(13.6, 8.4), Vector2(19.4, 7.6), Vector2(12.8, 15.3), Vector2(16.4, 14.8), Vector2(19.0, 17.2),
	Vector2(8.4, 19.0), Vector2(23.4, 22.0), Vector2(26.8, 23.8),
	Vector2(66.6, -9.0), Vector2(67.4, -5.0), Vector2(62.2, -3.6), Vector2(63.8, 8.0),
	# Up there from the man's feet on, and on both sides of the way out east.
	Vector2(69.1, -8.1), Vector2(67.2, -10.4), Vector2(64.8, -8.4), Vector2(70.3, -2.4),
	Vector2(68.2, -0.6), Vector2(65.4, -2.2), Vector2(70.6, -6.0),
	Vector2(11.6, 10.0), Vector2(15.4, 10.4), Vector2(12.0, 16.4),
]
const IN_A_CLUMP: int = 3
const CLUMP_SIZE: Vector3 = Vector3(2.4, 0.3, 2.0)
## So far apart are those of a clump, m.
const CLUMP_STEP: float = 0.8
const FLAT: Array[Array] = [
	# In the yard: what fell off the cart, straw off the byre's floor.
	[&"straw_down", 0.4, -0.4, 14.0, Vector3(3.2, 0.1, 2.2)],
	[&"hay_spread", -13.6, -0.6, 12.0, Vector3(3.0, 0.2, 1.7)], [&"rope_down", 5.6, -0.7, 0.0, Vector3.ONE],
	[&"tools_down", -14.6, -5.4, 70.0, Vector3.ONE], [&"drain_cover", -6.2, -4.4, 8.0, Vector3.ONE],
	[&"bucket", -16.4, -1.7, 0.0, Vector3.ONE], [&"wood_waste", -9.2, 0.3, 4.0, Vector3(2.6, 0.14, 1.6)],
	[&"hurdle_down", -16.6, -10.6, 82.0, Vector3.ONE], [&"limb_down", 5.2, -8.8, 30.0, Vector3(2.6, 0.24, 0.7)],
	# Round the middle of it, whichever way one looks from there.
	[&"gate_down", -6.0, -10.0, 16.0, Vector3.ONE], [&"hay_spread", -3.8, -9.6, 40.0, Vector3(3.2, 0.24, 2.0)],
	[&"hay_spread", -1.2, -6.2, 100.0, Vector3(3.4, 0.24, 2.2)], [&"hurdle_down", 0.6, -7.6, 64.0, Vector3.ONE],
	[&"door_down", -4.6, -2.6, 70.0, Vector3.ONE], [&"hay_spread", -9.4, -8.6, 10.0, Vector3(3.0, 0.24, 2.0)],
	# South of its wall, on the way to the barn.
	[&"straw_down", -1.4, 21.8, -8.0, Vector3(5.0, 0.12, 2.8)], [&"hay_spread", 7.2, 21.2, 40.0, Vector3(3.6, 0.24, 2.4)],
	[&"wheel_down", 18.0, 6.2, 0.0, Vector3.ONE], [&"poles_down", 14.6, 14.6, -45.0, Vector3.ONE],
	[&"gate_down", -7.6, 4.4, 12.0, Vector3.ONE],
	[&"poles_down", 11.0, -3.0, 4.0, Vector3(3.4, 0.24, 0.9)],
	# At the rim, off the cart: what they could not take.
	[&"hay_spread", 21.8, 18.6, 30.0, Vector3(3.4, 0.24, 2.4)], [&"hurdle_down", 23.8, 21.6, 130.0, Vector3.ONE],
	[&"door_down", 20.2, 20.4, 20.0, Vector3.ONE],
	[&"straw_down", 26.6, 21.0, 40.0, Vector3(4.4, 0.12, 2.8)], [&"sacks_burst", 27.2, 16.2, 110.0, Vector3.ONE],
	[&"rail_fence_down", 33.4, 23.6, 50.0, Vector3.ONE],
	# South of the house new posts were being pointed, and what was sawn off lies
	# where it fell, clear of the drag marks (FarmYard.DRAG_FROM); behind the shed
	# somebody mended a hurdle.
	[&"wood_waste", 11.2, 21.6, 24.0, Vector3(2.8, 0.14, 1.9)],
	[&"tools_down", 24.6, 23.0, 30.0, Vector3.ONE], [&"straw_down", 28.4, 26.6, 70.0, Vector3(4.0, 0.1, 2.6)],
	[&"rail_fence_down", 27.6, 33.0, 24.0, Vector3.ONE],
	[&"field_wall_tumbled", 34.2, 30.4, 48.0, Vector3(4.0, 0.28, 1.4)],
	# Behind the byre, toward the field.
	[&"hurdle_down", -30.6, -22.6, 34.0, Vector3.ONE], [&"poles_down", -25.4, -27.8, 80.0, Vector3.ONE],
	[&"hay_spread", -31.6, -26.2, 50.0, Vector3(3.6, 0.24, 2.0)],
	[&"flags", -23.2, -20.8, 12.0, Vector3(4.0, 0.05, 2.6)],
	[&"fallen_stones", 12.8, 10.8, 20.0, Vector3(2.0, 0.13, 1.1)],
	# On the ledge the last wall before the farm lies where it was pulled down to
	# get the carts through, and what they lost there.
	[&"rail_fence_down", 68.2, -6.9, 62.0, Vector3(3.6, 0.24, 1.0)],
	[&"fallen_stones", 70.0, -4.3, 40.0, Vector3(1.9, 0.13, 1.1)],
	[&"rubble", 66.0, -7.6, 100.0, Vector3(2.4, 0.26, 1.1)],
	[&"rubble", 65.4, -3.8, 75.0, Vector3(2.2, 0.26, 1.0)],
	[&"field_wall_tumbled", 64.0, -10.2, 78.0, Vector3(4.0, 0.28, 1.4)],
	[&"straw_down", 67.9, -4.0, 30.0, Vector3(3.0, 0.1, 1.8)],
	[&"hurdle_down", 66.8, -1.6, -28.0, Vector3.ONE],
	# Under the ledge, where the road comes down to the farm.
	[&"rail_fence_down", 57.6, -2.4, 64.0, Vector3.ONE], [&"wheel_down", 55.4, -0.2, 0.0, Vector3.ONE],
	[&"hurdle_down", 53.8, 3.6, 20.0, Vector3.ONE], [&"poles_down", 51.0, 7.8, 100.0, Vector3.ONE],
]


static func lay(on: FieldsLayer) -> void:
	_floor(on)
	for thing: Array in SOLID:
		on.put(thing[0], thing[1], thing[2], thing[3], thing[4], false, YARD)
	# Two sacks still on the bed of it.
	on.put(&"sacks_burst", 25.1, 17.2, 60.0, Vector3(1.4, 0.24, 1.0), false, {"high": 0.88, "burn": 0.2})
	for thing: Array in FLAT:
		var is_on_tiles: bool = _is_in_yard(Vector2(thing[1], thing[2]))
		on.put(
			thing[0], thing[1], thing[2], thing[3], thing[4], not is_on_tiles,
			YARD.merged({"high": TILES if is_on_tiles else 0.0})
		)
	_to_the_south_east(on)
	_to_the_north_west(on)


static func _is_in_yard(at: Vector2) -> bool:
	return at.x > -18.0 and at.x < 7.0 and at.y > -14.5 and at.y < 2.0


## What has grown on the ground since. Where carts and feet went it is worn by
## story_ways.tres, and nothing of this grows on those ways.
static func _floor(on: FieldsLayer) -> void:
	for swathe: Vector4 in SWATHES:
		on.put(
			&"joint_growth", swathe.x, swathe.y, on.rng.randf_range(0.0, 360.0),
			Vector3(swathe.z, swathe.w, swathe.z), true,
			{"high": TILES if _is_in_yard(Vector2(swathe.x, swathe.y)) else 0.0}
		)
	for clump: Vector2 in CLUMPS:
		for index: int in IN_A_CLUMP:
			var at: Vector2 = clump + Vector2.from_angle(TAU * index / IN_A_CLUMP) * CLUMP_STEP
			on.put(&"joint_growth", at.x, at.y, on.rng.randf_range(0.0, 360.0), CLUMP_SIZE, true)
	for foot: Vector4 in AT_WALLS:
		on.put(&"wall_growth", foot.x, foot.y, foot.z, Vector3(3.6, foot.w, 0.6))


## Over the rim to the south-east, against the plain: the cart shed, open to
## whoever comes up from there, with its cart in it, between the barn and the
## house and clear of both; the last rick, the end of a house that was a ruin before
## the farm was built.
static func _to_the_south_east(on: FieldsLayer) -> void:
	on.put(&"works_shed", 32.4, 32.6, 50.5, Vector3.ONE, false, {"burn": 0.4, "high": -0.12})
	on.put(&"cart_big", 33.6, 33.0, -41.5, Vector3.ONE, true, YARD)
	on.put(&"barrel", 30.3, 35.4, 0.0, Vector3.ONE, false, YARD)
	on.put(&"rick", 49.6, 26.4, 62.0, Vector3.ONE, true, {"burn": 0.2, "seed": 2})
	on.put(&"hay_spread", 46.4, 25.6, 70.0, Vector3(3.4, 0.26, 2.2), true, YARD)
	on.put(&"hurdles_leaning", 43.6, 27.2, 30.0, Vector3.ONE, true, YARD)
	# Its door is walled up and its hearth gone: on this slope one could climb up
	# on either.
	on.recipe(
		&"lone_gable", 15.4, 47.4, 24.0, 5, true,
		{"is_old": true, "instead": {&"bay_door": &"bay", &"hearth": &"", &"rubble": &""}}
	)


## The other way the sun stands low over the field: nothing there is as high
## as a man can reach, and it all shows black against the light.
static func _to_the_north_west(on: FieldsLayer) -> void:
	on.wall(
		[Vector2(-26.4, -42.4), Vector2(-34.8, -39.2), Vector2(-43.6, -30.6), Vector2(-46.4, -25.6)],
		"WL.LWR", false
	)
	on.put(&"hay_rack", -35.4, -32.6, 34.0, Vector3.ONE, true, YARD)
	on.put(&"trough", -41.4, -26.0, 62.0, Vector3.ONE, true)
	on.put(&"wall_ragged", -46.6, -20.6, 98.0, Vector3(4.0, 2.5, 0.6), false, {"burn": 0.3})
	on.put(&"wall_broken", -44.6, -18.4, 8.0, Vector3(3.6, 0.9, 0.6), false, {"burn": 0.3})
