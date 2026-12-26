extends RefCounted
## What stands and lies round Cold Acre, in x and z from the middle of its
## yard (lay_fields.gd): everything in the square the blind animals know by
## heart, so all of it is on their map. Nothing solid nearer to the middle
## than 40 m but what farm_near_things.gd names, nothing that rings, and the
## light of the low sun, the look down from the overlook and the shooting
## ground to the east stay open.

const Spec = preload("res://src/world/scenery/kit/building_spec.gd")
## What is near the people in the yard has a list of its own.
const NEAR: GDScript = preload("res://tools/story/farm_near_things.gd")
const YARD: Dictionary = {"burn": 0.35}


static func lay(on: FieldsLayer) -> void:
	_orchard(on)
	_west_field(on)
	_cart_shed(on)
	_ricks(on)
	_north_side(on)
	_ploughland(on)
	_garden(on)
	_east_side(on)
	_paddock(on)
	_outer_walls(on)
	_worn_edges(on)
	_in_the_yard(on)
	_corn(on)
	_neighbours(on)
	_down_the_slope(on)
	NEAR.lay(on)


## Fruit trees behind their own wall, the hives along the sunny side of it.
static func _orchard(on: FieldsLayer) -> void:
	for index: int in 20:
		var column: int = index % 4
		var row: int = index / 4
		if index in [6, 17]:
			continue
		var x: float = -75.0 + column * 5.7 + on.rng.randf_range(-0.5, 0.5)
		var z: float = -62.5 + row * 5.6 + on.rng.randf_range(-0.5, 0.5)
		if index in [9, 15]:
			on.put(&"stump", x, z, 0.0, Vector3(0.46, 0.56, 0.46), false, {"burn": 0.9})
			on.put(&"limb_down", x + 1.4, z + 1.0, index * 40.0, Vector3.ONE, true, {"burn": 0.9})
			continue
		# Those the low sun passes on its way to the coat were always small.
		var high: float = on.rng.randf_range(3.5, 4.5) - (0.9 if column == 3 else 0.0)
		on.put(
			&"fruit_tree", x, z, on.rng.randf_range(0.0, 360.0), Vector3(0.36, high, 0.36), false,
			{"tilt": Vector2(on.rng.randf_range(-8, 8), on.rng.randf_range(-8, 8)), "burn": 0.75}
		)
	on.wall(
		[Vector2(-49, -50), Vector2(-49.5, -67), Vector2(-81, -67.5), Vector2(-81.5, -36)],
		"WWL.WWRWWW.WLWW.RWWW.WL"
	)
	on.wall([Vector2(-78, -34), Vector2(-52, -36)], "HH..HHB", true)
	for index: int in 5:
		if index != 3:
			on.put(
				&"hive", -76.6 + index * 0.35, -57.0 + index * 1.35, 92.0 + index * 5.0, Vector3.ONE,
				false, {"seed": index, "burn": 0.2}
			)
	on.put(&"ladder_down", -61.4, -49.4, 24.0, Vector3.ONE, true, YARD)
	on.put(&"bucket", -63.4, -48.2, 0.0, Vector3.ONE, false, YARD)
	on.belt(Vector2(-52, -87), Vector2(27, 3.6), -32.0, 17, 5.4, 6.5)


## The last hay, half of it in cocks and half still in the swath.
static func _west_field(on: FieldsLayer) -> void:
	for index: int in 8:
		var x: float = -94.0 + (index % 4) * 6.4 + on.rng.randf_range(-0.7, 0.7)
		var z: float = 5.0 + (index / 4) * 6.6 + (index % 4) * 0.9 + on.rng.randf_range(-0.6, 0.6)
		if index in [3, 6, 7]:
			on.put(
				&"hay_spread", x, z, on.rng.randf_range(0.0, 40.0), Vector3(4.4, 0.24, 1.7), true,
				{"burn": 0.5}
			)
			continue
		var wide: float = on.rng.randf_range(2.0, 2.6)
		on.put(
			&"haycock", x, z, index * 50.0, Vector3(wide, on.rng.randf_range(0.86, 1.0), wide * 0.9),
			false, {"burn": 0.35}
		)
	on.patch(
		&"stubble", Vector2(-84, 9), -8.0, 4, 3, Vector2(6.6, 5.4), Vector3(5.4, 0.2, 3.6), [2, 9]
	)
	on.put(&"cart_big", -75.5, 21.5, 168.0, Vector3.ONE, true, YARD)
	on.put(&"hay_spread", -72.4, 24.4, 20.0, Vector3.ONE, true, {"burn": 0.3})
	on.wall([Vector2(-60.6, 1), Vector2(-61, 12), Vector2(-58, 30)], "HB.HHBH.HB")
	on.put(&"gate", -59.6, 13.6, 20.0, Vector3(3.0, 1.0, 0.09), true, YARD)
	on.snag(-86.0, 33.0, 9.4)


## An open shed for the carts behind the water house, its roof burnt off.
static func _cart_shed(on: FieldsLayer) -> void:
	var shed: BuildingSpec = Spec.new()
	shed.footprint = Vector2(8.4, 4.6)
	shed.wall_tops = [Vector2(2.6, 2.6), Vector2(2.6, 2.6), Vector2.ZERO, Vector2(2.6, 2.6)]
	shed.gable_height = 4.3
	shed.gable_left = Vector2(1.0, 0.5)
	shed.roof = BuildingSpec.Roof.TRUSSES
	shed.trusses = [2.8, 5.6]
	shed.burn = 0.6
	shed.from_seed = 4
	# On the slope: high enough that nobody gets onto the wall from behind it.
	on.put(&"", -55.6, -7.6, 97.0, Vector3.ONE, false, {"building": shed, "high": 0.45})
	on.put(&"cart_small", -54.8, -9.4, 7.0, Vector3.ONE, false, {"burn": 0.5})
	on.put(&"wheel_down", -51.4, -3.8, 0.0, Vector3.ONE, true)
	on.put(&"butt", -53.0, -13.4, 0.0)


## Two stands for ricks: on one the corn burnt where it stood.
static func _ricks(on: FieldsLayer) -> void:
	for corner: int in 4:
		var x: float = -45.6 + (1.1 if corner % 2 == 0 else -1.1)
		var z: float = 9.0 + (1.1 if corner < 2 else -1.1)
		on.put(&"staddle", x, z, corner * 30.0)
	on.put(&"rick_frame", -45.6, 9.0, 0.0, Vector3.ONE, false, {"high": 0.68, "burn": 0.5})
	on.put(&"rick_burnt", -46.4, 16.4, 12.0, Vector3.ONE, true)
	on.put(&"staddle", -44.8, 18.0, 10.0)
	on.put(&"staddle", -48.0, 14.9, 70.0)
	on.put(&"ladder_down", -42.6, 13.0, 74.0, Vector3.ONE, true, YARD)
	on.put(&"trough", -42.0, -0.5, 84.0)
	on.put(&"flags", -43.4, -0.4, 84.0, Vector3(3.6, 0.05, 1.6), true)


## Behind the byre: the midden, the logs for the winter, the hens.
static func _north_side(on: FieldsLayer) -> void:
	on.put(&"mound", -21.0, -44.0, 20.0, Vector3(5.2, 0.98, 3.8))
	on.put(&"barrow", -16.6, -43.2, 200.0, Vector3.ONE, true, YARD)
	on.put(&"log_pile", 14.0, -41.6, 4.0, Vector3.ONE, false, YARD)
	on.put(&"log_pile", 16.6, -41.8, -2.0, Vector3.ONE, false, YARD)
	on.put(&"stump", 16.0, -44.6, 0.0, Vector3(0.62, 0.55, 0.62), false, {"burn": 0.2})
	on.put(&"trunk_down", 12.0, -45.0, 14.0, Vector3(3.6, 0.55, 0.48), true, YARD)
	on.put(&"poles_down", 19.0, -44.4, -30.0, Vector3(2.2, 0.26, 0.9), true, YARD)
	on.put(&"hen_box", 29.0, -36.6, 25.0, Vector3(1.8, 1.4, 1.3), false, YARD)
	on.put(&"fence_posts", 27.4, -40.2, 24.0, Vector3(6.0, 0.95, 0.1), true)
	on.put(&"fence_posts", 24.4, -36.4, 112.0, Vector3(4.0, 0.95, 0.1), true)
	on.put(&"bucket", 27.0, -35.0, 0.0, Vector3.ONE, false, YARD)


## The headland behind the hens was half ploughed when the sky went dark: the
## furrows stop, and the plough lies where they do.
static func _ploughland(on: FieldsLayer) -> void:
	on.patch(
		&"furrows", Vector2(11.0, -59.5), 6.0, 6, 7, Vector2(4.1, 2.25), Vector3(4.7, 0.17, 2.6),
		[36, 38, 41]
	)
	on.patch(&"furrows", Vector2(2.6, -50.4), 6.0, 2, 1, Vector2(4.1, 2.25), Vector3(4.7, 0.17, 2.6))
	on.put(&"plough", 11.0, -52.2, 186.0, Vector3.ONE, true)
	# The field the way in runs along the edge of, turned and never sown.
	on.patch(
		&"furrows", Vector2(84, 17), -12.0, 7, 7, Vector2(4.1, 2.25), Vector3(4.7, 0.16, 2.6),
		[0, 1, 2, 7, 40, 41, 46, 47, 48]
	)
	on.put(&"rock", 28.6, -57.0, 0.0, Vector3(1.6, 0.7, 1.2))


## Four beds, the beans' poles thrown down, a low wall on the side the wind
## comes from.
static func _garden(on: FieldsLayer) -> void:
	for index: int in 4:
		on.put(
			&"garden_bed", 36.6 + index * 0.3, -28.4 + index * 2.2, 8.0, Vector3.ONE, true, YARD
		)
	on.put(&"bean_poles", 37.2, -27.2, 12.0, Vector3.ONE, true, YARD)
	on.wall(
		[Vector2(33.2, -32.0), Vector2(42.4, -33.2), Vector2(44.2, -18.0)], "LRRL.LL", false
	)
	on.put(&"washing_line", 41.6, -14.2, 82.0, Vector3.ONE, false, YARD)
	on.put(&"sacks_burst", 35.4, -19.4, 30.0, Vector3.ONE, true, YARD)


## Beside the way in: tools that were left in the field.
static func _east_side(on: FieldsLayer) -> void:
	on.patch(
		&"stubble", Vector2(34.4, 42.2), 34.0, 3, 2, Vector2(5.2, 3.9), Vector3(5.0, 0.2, 3.6), [0, 4]
	)
	on.patch(
		&"stubble", Vector2(56.0, 33.6), 34.0, 3, 2, Vector2(5.6, 4.2), Vector3(5.0, 0.2, 3.6), [0, 5]
	)
	on.put(&"harrow", 43.4, 37.6, -20.0, Vector3.ONE, true)
	on.put(&"roller", 47.0, 34.4, 34.0, Vector3.ONE, true)
	on.put(&"wheel_down", 45.6, 29.8, 0.0, Vector3.ONE, true)
	on.wall([Vector2(47, 40.5), Vector2(54, 28.5)], "RR", false)
	on.wall([Vector2(70.5, -19), Vector2(71, -27), Vector2(67, -39)], "LR.LWWR", false, 0.9)
	on.wall([Vector2(64, -13.4), Vector2(46, -13.4)], "B.BBB", false)


## Rails round a piece of grass; the side toward the shooting ground is down.
static func _paddock(on: FieldsLayer) -> void:
	on.wall([Vector2(45, 47), Vector2(46, 76)], "FF.FFDF", false)
	on.wall([Vector2(46, 76), Vector2(75, 75)], "FDF.FFF", false)
	on.wall([Vector2(45, 47), Vector2(74, 47)], "D.DD.DD", false)
	on.wall([Vector2(75, 50), Vector2(75, 75)], "D.DD.D", false)
	on.put(&"hay_rack", 56.0, 60.0, 24.0, Vector3.ONE, false, YARD)
	on.put(&"trough", 49.6, 54.0, 96.0)
	on.put(&"hay_spread", 57.6, 62.0, 40.0, Vector3.ONE, true, YARD)


## The walls of the fields, down as far as the animals go and further.
static func _outer_walls(on: FieldsLayer) -> void:
	on.wall([Vector2(-14, -49), Vector2(4, -74), Vector2(16, -104)], "WWWR.WLWW.WWRWW")
	on.wall([Vector2(-66, -13), Vector2(-92, -6), Vector2(-120, -4)], "WWR.WWWLWR.WWW")
	on.wall([Vector2(-14, 62), Vector2(-22, 90), Vector2(-40, 118)], "WWL.WWRWW.WLWW.R")
	on.wall([Vector2(30, 84), Vector2(48, 86)], "WWWR.")
	on.wall([Vector2(76, 89), Vector2(104, 97)], "RWWWWR.WL")
	on.wall([Vector2(-22, 90), Vector2(-58, 84), Vector2(-92, 70)], "LWW.WRWWW.LWR.WW")
	on.wall([Vector2(-92, 70), Vector2(-100, 44), Vector2(-98, 24)], "WWR.WWWL.WR")
	on.put(&"rock", -101.0, -33.0, 20.0, Vector3(3.0, 1.0, 2.2))
	on.put(&"rock", -98.4, -36.6, 80.0, Vector3(1.9, 0.8, 1.4))
	on.put(&"rubble", -98.2, -32.6, 30.0, Vector3.ONE, true)
	on.snag(-104.0, -38.0, 8.6)
	on.put(&"rock", -34.0, 74.0, 50.0, Vector3(2.6, 0.95, 2.0))
	on.put(&"stump", -31.0, 71.0, 0.0)
	on.snag(-52.0, 63.0, 9.0)
	on.snag(-55.6, 66.4, 7.0)
	on.snag(-49.0, 68.0, 10.0)
	on.put(&"trunk_down", -45.0, 63.0, 70.0, Vector3.ONE, true, {"burn": 0.9})
	on.put(&"rock", 24.0, -92.0, 10.0, Vector3(2.8, 0.95, 2.0))
	on.snag(33.0, -104.0, 8.0)


## Where feet, wheels and rain have worn the edge of the levelled ground:
## broken paving, kerbs, what fell from the roofs. All of it flat.
static func _worn_edges(on: FieldsLayer) -> void:
	var laid: Array[Array] = [
		[&"flags", 12.4, 5.4, 34.0, Vector3(4.6, 0.05, 2.6)], [&"flags", 9.0, 3.8, 48.0, Vector3(3.6, 0.05, 2.2)],
		[&"kerb", 26.0, 5.4, -14.0, Vector3(4.4, 0.16, 0.28)], [&"kerb", 30.2, 6.7, -18.0, Vector3(4.0, 0.14, 0.28)],
		[&"flags", 24.8, 7.0, -20.0, Vector3(4.4, 0.05, 3.0)], [&"slates_down", 14.0, -2.6, 0.0, Vector3(3.6, 0.18, 1.8)],
		[&"slates_down", 21.8, -7.6, 88.0, Vector3(4.0, 0.2, 1.7)], [&"slates_down", 9.6, -13.0, 10.0, Vector3(1.8, 0.14, 1.2)],
		[&"skirt", -8.0, 3.0, 0.0, Vector3(4.0, 0.26, 0.9)], [&"skirt", 1.8, 3.0, 0.0, Vector3(4.0, 0.22, 0.8)],
		[&"skirt", -19.2, 0.0, 90.0, Vector3(3.6, 0.26, 0.9)], [&"skirt", -19.2, -7.0, 90.0, Vector3(4.0, 0.24, 0.9)],
		[&"ash_drift", 24.6, -11.0, -14.0, Vector3(3.4, 0.26, 3.0)], [&"ash_drift", 9.4, -18.4, -14.0, Vector3(3.6, 0.27, 2.6)],
		[&"ash_drift", -26.6, -11.6, -14.0, Vector3(3.4, 0.25, 2.6)], [&"barrel_staves", -24.6, 6.4, 20.0, Vector3.ONE],
		[&"wheel_down", -27.2, 11.4, 0.0, Vector3.ONE], [&"hurdle_down", 14.6, 17.4, 26.0, Vector3.ONE],
		[&"poles_down", -23.6, 14.6, 100.0, Vector3.ONE], [&"hay_spread", 14.4, 33.8, 30.0, Vector3(3.4, 0.24, 2.6)],
		[&"hay_spread", -16.4, 29.6, 80.0, Vector3(3.0, 0.22, 2.2)], [&"hurdle_down", 27.4, 17.0, 80.0, Vector3.ONE],
		[&"rubble", -31.4, -24.6, 20.0, Vector3(2.6, 0.26, 1.8)], [&"flags", -26.0, -20.6, 6.0, Vector3(3.2, 0.05, 2.2)],
		[&"limb_down", -30.0, 27.0, 140.0, Vector3.ONE], [&"rail_fence_down", 32.8, -4.6, 86.0, Vector3.ONE],
		[&"sacks_burst", 20.4, 2.6, 70.0, Vector3.ONE], [&"ladder_down", 10.6, 21.4, 96.0, Vector3.ONE],
	]
	for thing: Array in laid:
		on.put(thing[0], thing[1], thing[2], thing[3], thing[4], true, YARD)


## Between the walls of the yard itself: ash the wind has laid along their
## feet and the broken ridge of the byre. Thinner than a hand.
static func _in_the_yard(on: FieldsLayer) -> void:
	for at: Vector2 in [Vector2(-16.4, -4.6), Vector2(-16.5, -8.4)]:
		on.put(&"ash_drift", at.x, at.y, -14.0, Vector3(2.6, 0.16, 2.0), false, YARD)
	on.put(&"slates_down", -7.6, -13.6, 0.0, Vector3(3.0, 0.12, 1.1), false, YARD)
	on.put(&"slates_down", 4.0, -13.4, 0.0, Vector3(2.4, 0.1, 1.0), false, YARD)
	on.put(&"ladder_down", -14.8, 0.9, 3.0, Vector3.ONE, false, YARD)


## The last corn: cut, bound and set up in rows, and nobody came for it. South
## of the farm, where the way down to the road looks over it; what was not cut
## yet stands beyond it as stubble that the fire left.
static func _corn(on: FieldsLayer) -> void:
	for index: int in 24:
		if index in [3, 4, 5, 6, 10, 16, 17, 18, 23]:
			continue
		var at: Vector2 = Vector2(-11.0 + (index % 6) * 6.2, 50.0 + (index / 6) * 7.4)
		at += Vector2(on.rng.randf_range(-0.6, 0.6) + at.y * 0.1, on.rng.randf_range(-0.5, 0.5))
		on.put(
			&"stook", at.x, at.y, on.rng.randf_range(-14.0, 14.0) - 80.0, Vector3.ONE, true,
			{"burn": 0.3}
		)
	on.patch(
		&"stubble", Vector2(10, 57), 6.0, 3, 2, Vector2(11.0, 9.0), Vector3(5.2, 0.24, 3.4),
		[0, 3, 4]
	)
	# A second field by the way in, half carted.
	for index: int in 9:
		if index not in [2, 4, 6, 8]:
			on.put(
				&"stook", 78.0 + (index % 3) * 6.0 + on.rng.randf_range(-0.7, 0.7),
				50.0 + (index / 3) * 6.4 + on.rng.randf_range(-0.6, 0.6), 60.0 + index * 9.0,
				Vector3.ONE, true, {"burn": 0.3}
			)
	# Of the hedge between them the fire left the stumps.
	on.wall([Vector2(29, 47), Vector2(29.5, 66), Vector2(26, 80)], "B.BB.B.BB")
	for index: int in 5:
		on.put(
			&"stump_burnt" if index % 3 else &"stump", 31.0 + sin(index * 2.0) * 0.5, 50.0 + index * 6.4,
			index * 50.0, Vector3(0.4, 0.5, 0.4), false, {"burn": 0.9}
		)


## Two byres at the far edges of the fields, left long before the farm was:
## one below it to the south-east, one on the rise to the west, clear of the
## low sun's way to the yard.
static func _neighbours(on: FieldsLayer) -> void:
	on.recipe(&"shut_byre", 61.0, 93.0, 160.0, 4, true)
	on.recipe(&"shut_byre", -96.0, -51.0, 70.0, 3, true)
	# The one tall thing on the skyline that way: the ground falls off behind.
	on.recipe(&"wind_pump", -98.0, -20.0, 30.0, 6, true)


## What the yard's south-east corner looks out on: the ground falls away there,
## so only what is tall comes up over the edge. A byre in the lane between the
## corn and the paddock, two old trees that gave the paddock its shade, and by
## the corner itself what lay ready to be carted.
static func _down_the_slope(on: FieldsLayer) -> void:
	on.recipe(&"shut_byre", 37.0, 64.0, 76.0, 3, true)
	on.snag(54.5, 52.0, 11.5)
	on.snag(58.0, 50.2, 8.6)
	on.put(&"hay_spread", 26.4, 18.6, 16.0, Vector3(3.0, 0.22, 2.0), true, YARD)
	on.put(&"hurdle_down", 30.4, 18.2, 34.0, Vector3.ONE, true, YARD)
	on.put(&"ash_drift", 32.6, 23.4, -14.0, Vector3(3.6, 0.25, 2.8), true, YARD)
