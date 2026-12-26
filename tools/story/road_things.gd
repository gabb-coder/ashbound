extends RefCounted
## What stands and lies along the valley's track, from the yard to the brow
## over Cold Acre, in canonical x and z (lay_fields.gd). Read from the start of
## the walk to its end. Places are recipes that lie wholly in one chunk; what
## lies in the animals' square round the farm is in farm_things.gd.

## The track itself, from man to man.
const TRACK: PackedVector2Array = [
	Vector2(-175.4, -302), Vector2(-222, -365), Vector2(-286, -424), Vector2(-335, -430),
	Vector2(-413, -457), Vector2(-489, -504), Vector2(-545, -605),
]
## What lies along it: one thing every so often, and how far out from its
## middle the nearest and the furthest lie, m.
const VERGE_EVERY: float = 9.0
const VERGE: Vector2 = Vector2(2.6, 4.4)
## For every house along the road: Pask's first words here are that one farm lay
## too far out to be warned, and that is Cold Acre.
const OLD: Dictionary = {"is_old": true}
## Which way the track runs past the second man, as SceneryEntry.yaw_deg.
const ALONG_THE_BROW: float = 173.4
## The fire went by over there.
const BLEACHED: Dictionary = {"burn": 0.0}


static func lay(on: FieldsLayer) -> void:
	_start(on)
	_first_wall(on)
	_above_the_fold(on)
	_brow(on)
	_fourth_man(on)
	_to_the_edge(on)
	_verges(on)
	_past_the_second_man(on)
	_dropped(on)
	_given_up(on)
	_old_marrable(on)
	_far_side(on)


## The first field wall, its gate off its pins and laid aside: whoever came
## through had both hands full.
static func _first_wall(on: FieldsLayer) -> void:
	on.wall([Vector2(-262, -327), Vector2(-230, -323), Vector2(-203, -322.5)], "WWL.WWRWLW.WW")
	on.wall([Vector2(-190, -331), Vector2(-168, -344), Vector2(-134, -352)], "WWLR.WWW.LWW")
	on.put(&"gate_stone", -201.8, -323.4, 28.0, Vector3(0.6, 1.4, 0.6))
	on.put(&"gate_stone", -190.8, -330.4, 28.0, Vector3(0.6, 1.4, 0.6))
	on.put(&"gate_down", -203.6, -326.6, 41.0, Vector3.ONE, true, {"burn": 0.2})
	on.recipe(&"hand_cart", -212.0, -312.0, 60.0, 3)
	on.snag(-217.5, -308.5, 9.0)
	on.recipe(&"peat_cutting", -150.0, -332.5, 20.0, 5)
	on.put(&"marker_stone", -184.6, -319.6, 38.0, Vector3(0.45, 0.66, 0.3))


## Where the walk begins: the last of the yard's fences, and a field that was
## cut and never cleared.
static func _start(on: FieldsLayer) -> void:
	on.wall([Vector2(-164, -270), Vector2(-181, -282), Vector2(-204, -294)], "PP.BPD.P", false)
	on.wall([Vector2(-140, -290), Vector2(-150, -304), Vector2(-157, -322)], "LWR.LWWR")
	on.patch(
		&"stubble", Vector2(-158, -297), 58.0, 3, 3, Vector2(6.4, 5.0), Vector3(5.2, 0.2, 3.6),
		[0, 5, 7]
	)
	on.put(&"poles_down", -168.6, -287.6, 40.0, Vector3.ONE, true)
	on.put(&"stump", -171.4, -283.0, 10.0)
	on.put(&"trough_broken", -186.4, -296.4, 40.0)
	on.put(&"barrel_staves", -165.0, -290.6, 0.0, Vector3.ONE, true)
	on.snag(-190.0, -286.4, 7.4)
	on.put(&"wheel_down", -181.2, -315.4, 0.0, Vector3.ONE, true)
	_at_the_first_man(on)


## Grass and stones along both edges of the track, from where one gets up.
static func _at_the_first_man(on: FieldsLayer) -> void:
	for at: Vector3 in [
		Vector3(-174.5, -306.4, 30), Vector3(-174.6, -308.0, 80), Vector3(-176.0, -309.2, 140),
		Vector3(-179.8, -303.1, 200), Vector3(-181.5, -303.9, 260), Vector3(-182.5, -305.4, 320),
	]:
		on.put(&"joint_growth", at.x, at.y, at.z, Vector3(2.4, 0.3, 1.9), true, BLEACHED)
	on.put(&"fallen_stones", -178.6, -303.5, 30.0, Vector3(2.0, 0.13, 1.2), true)
	on.put(&"fallen_stones", -176.3, -307.8, 60.0, Vector3(2.0, 0.13, 1.1), true)


## The fold beside the track, and the windbreak that was felled for firewood.
static func _above_the_fold(on: FieldsLayer) -> void:
	on.recipe(&"sheepfold", -180.6, -372.4, 150.0, 6)
	on.snag(-166.5, -383.0, 9.5)
	on.snag(-163.6, -378.6, 7.6)
	on.snag(-181.5, -386.5, 10.5)
	on.wall([Vector2(-192, -388), Vector2(-187, -406), Vector2(-188, -440)], "RWW.LWWR.WW")
	for index: int in 9:
		var at: Vector2 = Vector2(-232.0 - index * 4.6, -336.5 - index * 2.7)
		on.put(
			&"stump" if index % 4 != 2 else &"stump_burnt", at.x, at.y + sin(index * 2.0) * 0.5,
			index * 47.0, Vector3.ONE, false, {"burn": 0.9}
		)
	on.wall([Vector2(-234, -339.8), Vector2(-268, -360)], "B.BB.B", false)
	on.put(&"trunk_down", -262.0, -376.0, 35.0, Vector3(8.4, 0.62, 0.55), true, {"burn": 0.8})
	on.put(&"root_plate", -266.0, -373.4, 118.0, Vector3(2.1, 1.9, 0.7), false, {"burn": 0.7})
	on.put(&"limb_down", -258.6, -377.0, 80.0, Vector3.ONE, true, {"burn": 0.9})
	on.put(&"log_pile", -254.6, -381.4, 30.0, Vector3.ONE, false, {"burn": 0.3})


## Out onto the open hillside: the track runs between a wall below it and the
## crags above. The pump and the kiln stand against the light.
static func _brow(on: FieldsLayer) -> void:
	on.recipe(&"wind_pump", -248.2, -484.0, 25.0, 4)
	on.wall([Vector2(-270, -402), Vector2(-292, -409), Vector2(-318, -414)], "WLWW.RWWL.WR")
	# Along the upper side, where the hillside was bare: what is left of the
	# track's own wall, and a tree that came down over it.
	on.wall([Vector2(-297, -434.5), Vector2(-309, -437), Vector2(-321, -438.5)], "LWWR.LWR")
	on.put(&"trunk_down", -304.5, -434.6, 24.0, Vector3(6.4, 0.5, 0.45), true, {"burn": 0.8})
	on.put(&"limb_down", -304.6, -431.6, 70.0, Vector3.ONE, true, {"burn": 0.8})
	on.put(&"rock", -293.0, -434.0, 40.0, Vector3(1.7, 0.8, 1.3))
	on.wall([Vector2(-309, -446), Vector2(-314, -462), Vector2(-313, -480)], "WWR.LWW.")
	on.wall([Vector2(-303, -413), Vector2(-297, -394), Vector2(-300, -374)], "LWW.WWRW.W")
	on.put(&"trough", -342.0, -409.5, 20.0)
	on.put(&"marker_stone", -343.9, -408.8, 20.0, Vector3(0.4, 0.95, 0.36))
	on.put(&"flags", -341.4, -411.2, 20.0, Vector3(3.0, 0.05, 1.8), true)
	on.snag(-346.5, -404.5, 8.0)
	on.recipe(&"lime_kiln", -329.0, -457.0, 20.0, 7)
	on.recipe(&"fallen_rock", -350.0, -476.0, 10.0, 1)
	on.wall([Vector2(-345, -418), Vector2(-356, -421)], "WWRR")
	on.recipe(&"cart_wreck", -371.0, -461.5, 200.0, 9)
	on.wall([Vector2(-384, -468), Vector2(-386, -484), Vector2(-384, -502)], "WLW.WWR.")
	on.wall([Vector2(-352, -398), Vector2(-349, -382), Vector2(-353, -366)], "R.WWLW.WW")


## Both sides of the track past the second man: pale grass where no wheel goes,
## the end of a wall and what fell off it, a length of the old fence. Between
## him and the next all of it lies flat.
static func _past_the_second_man(on: FieldsLayer) -> void:
	for at: Vector2 in [
		Vector2(-295.6, -425.7), Vector2(-296.2, -427.0), Vector2(-296.8, -425.0), Vector2(-298.0, -426.6),
		Vector2(-299.4, -425.4), Vector2(-301.4, -424.0),
		Vector2(-303.6, -425.6), Vector2(-307.6, -425.2), Vector2(-312.6, -425.9), Vector2(-304.4, -417.9),
		Vector2(-311.4, -418.6),
	]:
		for side: float in [-0.5, 0.5]:
			on.put(
				&"joint_growth", at.x + side, at.y + side, ALONG_THE_BROW + side * 70.0,
				Vector3(2.4, 0.3, 1.7), true, BLEACHED
			)
	on.put(&"straw_down", -297.8, -425.8, ALONG_THE_BROW, Vector3(3.4, 0.1, 2.2), true, BLEACHED)
	on.put(&"rail_fence_down", -299.8, -424.6, ALONG_THE_BROW + 22.0, Vector3(3.6, 0.24, 1.0), true, BLEACHED)
	on.put(&"fallen_stones", -302.6, -424.7, ALONG_THE_BROW, Vector3(2.4, 0.28, 1.0), true, BLEACHED)
	on.put(&"fallen_stones", -300.6, -426.2, ALONG_THE_BROW + 40.0, Vector3(1.8, 0.26, 0.9), true, BLEACHED)
	# What the wind has laid about the wheel of the cart given up there.
	on.put(&"ash_drift", -299.1, -431.9, 100.0, Vector3(2.0, 0.24, 1.1), true, BLEACHED)
	on.put(&"joint_growth", -298.8, -431.5, 20.0, Vector3(1.6, 0.3, 1.2), true, BLEACHED)
	on.put(&"field_wall_low", -308.2, -417.7, ALONG_THE_BROW, Vector3(2.6, 0.8, 0.5), true)
	on.put(&"fallen_stones", -306.2, -418.0, 20.0, Vector3(1.8, 0.26, 1.0), true)


## Where a wall crosses the track by the fourth man, with the lambing shelter
## and the ricks behind it.
static func _fourth_man(on: FieldsLayer) -> void:
	on.recipe(&"lambing_shelter", -439.4, -439.4, 205.0, 5)
	on.snag(-431.5, -434.4, 10.0)
	on.snag(-428.4, -437.0, 8.0)
	on.wall([Vector2(-470, -440), Vector2(-462, -456), Vector2(-456.5, -472)], "WWWLR.WWE")
	on.wall([Vector2(-449, -492), Vector2(-443, -508), Vector2(-440, -520)], "WWRL.WW.")
	on.wall([Vector2(-481, -479), Vector2(-510, -490)], "LLR.WLR.")
	on.patch(
		&"furrows", Vector2(-484, -486), 22.0, 3, 4, Vector2(4.1, 2.25), Vector3(4.7, 0.17, 2.6), [9]
	)
	on.recipe(&"rick_yard", -492.0, -470.0, 200.0, 4)
	on.wall([Vector2(-470, -440), Vector2(-492, -447), Vector2(-507, -450.4)], "WL.WWRW.WL")
	on.put(&"rail_fence", -464.5, -521.5, 150.0, Vector3(5.0, 1.15, 0.16))
	on.wall([Vector2(-462, -525), Vector2(-446, -534)], "PDP.", false)


## The last stretch: posts and a barrow left where the fencing stopped, the
## field barn, the hurdles that were to go down to the farm.
static func _to_the_edge(on: FieldsLayer) -> void:
	on.recipe(&"dropped_posts", -478.0, -533.0, 62.0, 2)
	on.put(&"barrow", -474.4, -528.6, 15.0)
	on.recipe(&"hay_barn", -496.0, -557.0, -32.0, 11)
	on.snag(-484.0, -567.0, 9.0)
	on.snag(-480.6, -562.5, 7.5)
	on.patch(
		&"stubble", Vector2(-489, -545), -32.0, 3, 2, Vector2(6.4, 5.2), Vector3(5.2, 0.2, 3.6), [4]
	)
	on.put(&"barrel", -489.6, -551.6, 0.0)
	on.put(&"hay_spread", -491.4, -549.4, 30.0, Vector3.ONE, true)
	on.put(&"log_pile", -499.6, -548.0, -32.0)
	on.wall([Vector2(-507, -550), Vector2(-500, -543), Vector2(-497.5, -539)], "LR.", false)
	on.recipe(&"hurdle_stack", -500.0, -586.5, 10.0, 8)
	on.wall([Vector2(-492, -572), Vector2(-497, -580)], "WLR")
	on.wall([Vector2(-460, -604), Vector2(-446, -612), Vector2(-430, -616)], "WLW.WWR")


## Along the edges of the track: ash the wind has laid there, stones that
## rolled down from the walls, hay off the last loads, twigs.
static func _verges(on: FieldsLayer) -> void:
	var count: int = 0
	for leg: int in TRACK.size() - 1:
		var way: Vector2 = (TRACK[leg + 1] - TRACK[leg]).normalized()
		var long: float = TRACK[leg].distance_to(TRACK[leg + 1])
		var along: float = 10.0
		while along < long - 8.0:
			var side: float = 1.0 if count % 2 == 0 else -1.0
			var aside: float = side * on.rng.randf_range(VERGE.x, VERGE.y)
			var at: Vector2 = TRACK[leg] + way * along + way.orthogonal() * aside
			var yaw: float = on.rng.randf_range(-20.0, 20.0) - rad_to_deg(way.angle())
			match count % 5:
				0, 3:
					on.put(&"rubble", at.x, at.y, yaw, Vector3(2.6, 0.24, 1.2), true)
				1:
					on.put(&"ash_drift", at.x, at.y, yaw, Vector3(3.6, 0.24, 1.3), true)
				2:
					on.put(&"hay_spread", at.x, at.y, yaw, Vector3(2.6, 0.18, 1.1), true)
				4:
					on.put(&"limb_down", at.x, at.y, yaw + 60.0, Vector3.ONE, true)
			along += VERGE_EVERY * on.rng.randf_range(0.7, 1.3)
			count += 1


## Along the track, lighter and lighter: what they threw off the cart to get
## up the hill. All of it flat enough to walk over.
static func _dropped(on: FieldsLayer) -> void:
	var things: Array[Array] = [
		[&"hurdle_down", -231.0, -379.0, 20.0], [&"sacks_burst", -258.0, -404.5, 75.0],
		[&"barrel_staves", -271.0, -418.0, 10.0], [&"poles_down", -306.0, -421.5, 170.0],
		[&"hay_spread", -404.5, -462.5, 60.0], [&"wheel_down", -362.0, -434.0, 0.0],
		[&"barrel_staves", -398.5, -446.0, 34.0], [&"ladder_down", -437.0, -479.5, 40.0],
		[&"sacks_burst", -506.5, -545.0, 110.0], [&"hurdle_down", -466.5, -494.0, 55.0],
	]
	for thing: Array in things:
		on.put(thing[0], thing[1], thing[2], thing[3], Vector3.ONE, true)


## In the shade of the hill where the climb begins: the first thing they gave
## up, on its broken wheel, and what it had carried. Pale wood and sacks.
static func _given_up(on: FieldsLayer) -> void:
	on.put(&"cart_small_broken", -299.4, -433.0, 158.0, Vector3.ONE, true, {"burn": 0.0, "seed": 3, "high": -0.03})
	on.put(&"crate", -297.0, -434.2, 24.0, Vector3.ONE, true, {"burn": 0.0})
	on.put(&"sacks_burst", -298.0, -431.6, 64.0, Vector3.ONE, true, {"burn": 0.0})
	on.put(&"barrel_staves", -301.6, -431.0, 20.0, Vector3.ONE, true, {"burn": 0.0})
	on.put(&"hay_spread", -296.4, -430.2, 30.0, Vector3(3.0, 0.24, 1.8), true, {"burn": 0.0})
	on.put(&"barrel_down", -296.8, -431.4, 50.0, Vector3.ONE, true, {"burn": 0.0})
	on.put(&"ladder_down", -295.2, -431.6, 100.0, Vector3.ONE, true, {"burn": 0.0})
	on.put(&"wheel_down", -302.6, -429.6, 0.0, Vector3.ONE, true, {"burn": 0.0})


## Old Marrable: whoever could work stone lived here till they moved down into
## the rock. A hamlet by the road's first stretch, the mill on the ridge over
## it, and single houses all the way to the brow: from wherever a man stands
## two of them are in sight, and something larger behind.
static func _old_marrable(on: FieldsLayer) -> void:
	on.recipe(&"farmstead", -236.0, -298.0, 200.0, 5, false, OLD)
	on.recipe(&"house", -162.0, -356.0, 118.0, 3, false, OLD)
	# Its lane runs along the road, and its houses are well off it.
	on.recipe(&"hamlet", -224.0, -416.0, -43.0, 12, false, OLD)
	on.recipe(&"mill", -284.0, -494.0, 150.0, 3, false, OLD)
	# Well below the crest and to the left of where one looks from the second man
	# for the third, who lies there alone against the sky.
	on.recipe(&"engine_house", -397.0, -347.0, 160.0, 2, false, OLD)
	on.recipe(&"house", -408.0, -499.0, -20.0, 14, false, OLD)
	on.recipe(&"house", -482.0, -596.0, 110.0, 21, false, OLD)
	# On the brow over the last climb: it stands against the light from the
	# fourth man on, and beyond the road when the farm is looked for from below.
	on.recipe(&"mill", -469.0, -553.0, 35.0, 5, false, OLD)
	# What the kiln burnt last was never fetched: its wagons stand at the end of
	# the line.
	on.put(&"wagon_skip", -309.0, -460.0, 0.0, Vector3.ONE, true, {"burn": 0.3, "seed": 1})
	on.put(&"wagon_skip", -305.8, -460.0, 0.0, Vector3.ONE, true, {"burn": 0.3, "seed": 2})
	on.put(&"wagon_flat", -301.4, -460.0, 0.0, Vector3.ONE, true, {"burn": 0.4, "seed": 0})


## Below the farm and beyond it: the other hamlet, along the tramway, and
## what stands on the hills the ropeway goes over.
static func _far_side(on: FieldsLayer) -> void:
	on.recipe(&"hamlet", -544.0, -416.0, 20.0, 7, false, OLD)
	on.recipe(&"hall", -498.0, -428.0, 70.0, 4, false, OLD)
	on.recipe(&"granary", -586.6, -470.7, 35.0, 6, false, OLD)
	on.recipe(&"mill", -672.0, -474.0, 200.0, 9, false, OLD)
	on.recipe(&"farmstead", -750.0, -540.0, 110.0, 8, false, OLD)
	on.recipe(&"granary", -626.0, -732.0, 15.0, 11, false, OLD)
