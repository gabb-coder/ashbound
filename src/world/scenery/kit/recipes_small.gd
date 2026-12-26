class_name RecipesSmall
extends RefCounted
## What lies between the larger places, and what stands along the track and
## round the farm.

static func build(place: KitPlace, kind: StringName) -> void:
	match kind:
		&"fallen_trunk": _fallen_trunk(place)
		&"boulder_trio": _boulder_trio(place)
		&"wall_end": _wall_end(place)
		&"cart_wheel": _cart_wheel(place)
		&"stump_group": _stump_group(place)
		&"wall_gateway": _wall_gateway(place)
		&"stump_row": _stump_row(place)
		&"fallen_rock": _fallen_rock(place)
		&"dropped_posts": _dropped_posts(place)
		&"hurdle_stack": _hurdle_stack(place)
		&"dry_trough": _dry_trough(place)
		&"hand_cart": _hand_cart(place)
		&"hen_house": _hen_house(place)
		&"farm_implements": _farm_implements(place)
		&"garden_beds": _garden_beds(place)
		&"paddock": _paddock(place)


static func _fallen_trunk(place: KitPlace) -> void:
	var long: float = place.around(6.4, 0.2)
	place.put(&"trunk_down", 0.0, 0.0, place.rng.randf_range(-20.0, 20.0), Vector3(long, 0.58, 0.5))
	place.put(&"root_plate", -long * 0.5 - 0.3, 0.1, 86.0, Vector3.ONE, -0.08)
	place.put(&"limb_down", 1.6, 1.8, 40.0)
	if place.state != KitPlace.State.WHOLE:
		place.put(&"limb_down", 2.0, -1.7, -34.0, Vector3(2.8, 0.26, 0.8))


## Three to a group, but no two groups with the same three stones the same way
## round.
static func _boulder_trio(place: KitPlace) -> void:
	var first: float = place.rng.randf_range(0.0, TAU)
	var wide: Array[float] = [2.5, 1.7, 1.4]
	var high: Array[float] = [1.8, 1.05, 0.75]
	for index: int in 3:
		var angle: float = first + index * TAU / 3.0 + place.rng.randf_range(-0.35, 0.35)
		var out: float = 0.7 if index == 0 else place.rng.randf_range(1.8, 2.5)
		var width: float = place.around(wide[index], 0.25)
		place.put(
			&"rock", cos(angle) * out, sin(angle) * out, place.rng.randf_range(0.0, 180.0),
			Vector3(
				width, place.around(high[index], 0.2), width * place.rng.randf_range(0.65, 0.95)
			),
			0.0, Vector2(place.rng.randf_range(-6.0, 6.0), place.rng.randf_range(-6.0, 6.0))
		)
	var beside: Vector2 = Vector2.from_angle(first + PI + place.rng.randf_range(-0.6, 0.6)) * 1.9
	place.put(
		&"rubble", beside.x, beside.y, place.rng.randf_range(0.0, 180.0),
		Vector3(place.around(2.4, 0.3), 0.2, 1.4)
	)


static func _wall_end(place: KitPlace) -> void:
	var low: float = place.rng.randf_range(-3.0, -1.4)
	var whole: float = low + place.rng.randf_range(2.0, 3.2)
	var bend: float = place.rng.randf_range(-0.5, 0.5)
	place.line(&"field_wall_tumbled", Vector2(-5.0, bend), Vector2(low, 0.0), 0.28, 1.4)
	place.line(&"field_wall_low", Vector2(low, 0.0), Vector2(whole, 0.0), 0.8, 0.5)
	place.line(&"field_wall_end", Vector2(whole, 0.0), Vector2(3.6, -0.2), place.around(1.3), 0.5)
	if place.state != KitPlace.State.RUIN:
		place.put(&"gate_stone", 4.3, -0.25, 6.0, Vector3(0.5, 1.6, 0.46))
	else:
		place.put(&"rubble", 4.0, 0.3, 0.0, Vector3(1.8, 0.2, 1.4))
	if place.rng.randf() < 0.6:
		place.put(
			&"fence_posts", 0.4, 2.6, place.rng.randf_range(-14.0, 14.0), Vector3(5.0, 1.1, 0.12)
		)


static func _cart_wheel(place: KitPlace) -> void:
	if place.state == KitPlace.State.WHOLE:
		place.put(&"rock", 0.0, -0.45, 10.0, Vector3(1.5, 0.95, 0.9))
		place.put(&"wheel", 0.1, 0.35, 0.0)
	else:
		place.put(&"wheel_down", 0.0, 0.0, 0.0)
		place.put(&"stump", -1.6, place.rng.randf_range(-1.4, 1.4), 0.0)
	place.put(
		&"beam", 1.7, 0.9, place.rng.randf_range(0.0, 90.0), Vector3(2.4, 0.12, 0.12), 0.02,
		Vector2.ZERO, 0.8
	)
	place.put(&"poles_down", 0.9, -2.0, place.rng.randf_range(-40.0, 40.0), Vector3(2.2, 0.26, 1.0))


static func _stump_group(place: KitPlace) -> void:
	var first: float = place.rng.randf_range(0.0, TAU)
	for index: int in place.rng.randi_range(3, 6):
		var angle: float = first + index * 2.4 + place.rng.randf_range(-0.3, 0.3)
		var out: float = 1.1 + index * 0.55
		var is_low: bool = place.rng.randf() < 0.4
		var wide: float = place.around(0.6, 0.25)
		place.put(
			&"stump_burnt" if is_low else &"stump", cos(angle) * out, sin(angle) * out,
			place.rng.randf_range(0.0, 360.0),
			Vector3(wide, 0.28 if is_low else place.around(0.75, 0.2), wide), 0.0, Vector2.ZERO,
			0.85
		)
	place.put(&"limb_down", 1.0, 2.6, place.rng.randf_range(120.0, 200.0))


## Two thick ends of a field wall and eleven metres of nothing between them:
## the track goes through.
static func _wall_gateway(place: KitPlace) -> void:
	for side: float in [-1.0, 1.0]:
		place.put(&"gate_stone", side * 5.9, 0.0, 0.0, Vector3(0.7, 1.4, 0.7))
		place.line(
			&"field_wall", Vector2(side * 6.2, 0.0), Vector2(side * 9.4, side * 0.4), 1.25, 0.6
		)
	place.line(&"field_wall_low", Vector2(9.4, 0.4), Vector2(11.4, 0.7), 0.8, 0.5)
	place.line(&"field_wall_tumbled", Vector2(-9.4, -0.4), Vector2(-11.4, -0.6), 0.28, 1.2)


## What is left of a windbreak: the trees were felled, then the stumps burnt.
static func _stump_row(place: KitPlace) -> void:
	for index: int in 4:
		var x: float = (index - 1.5) * 5.3
		var wide: float = place.around(0.62, 0.15)
		place.put(
			&"stump", x, place.rng.randf_range(-0.5, 0.5), place.rng.randf_range(0.0, 360.0),
			Vector3(wide, place.around(0.7, 0.14), wide), 0.0, Vector2.ZERO, 0.85
		)
	place.put(&"limb_down", 2.4, 1.7, 22.0)


static func _fallen_rock(place: KitPlace) -> void:
	var stones: Array[Vector4] = [
		Vector4(0.0, 0.0, 3.0, 2.0), Vector4(3.1, 1.3, 2.0, 1.4), Vector4(-2.7, 1.6, 1.7, 1.2),
		Vector4(1.0, -2.9, 1.5, 1.0), Vector4(-2.0, -2.2, 1.9, 0.9), Vector4(4.0, -1.7, 1.2, 0.75),
	]
	for stone: Vector4 in stones:
		place.put(
			&"rock", stone.x, stone.y, place.rng.randf_range(0.0, 180.0),
			Vector3(stone.z, stone.w, stone.z * 0.78), 0.0,
			Vector2(place.rng.randf_range(-8.0, 8.0), place.rng.randf_range(-8.0, 8.0))
		)
	place.put(&"rubble", 0.4, 2.7, 0.0, Vector3(3.6, 0.28, 1.6))


static func _dropped_posts(place: KitPlace) -> void:
	place.put(&"poles_down", 0.0, 0.0, 12.0)
	place.put(&"poles_down", 1.9, 1.3, 50.0, Vector3(2.4, 0.26, 1.0))
	place.put(&"fence_posts", -0.4, -2.0, 3.0, Vector3(7.0, 1.1, 0.12))


static func _hurdle_stack(place: KitPlace) -> void:
	place.put(&"hurdles_leaning", 0.0, 0.0)
	place.put(&"hurdle_down", 1.6, 2.1, 24.0)
	place.put(&"trough", -2.6, 1.0, 74.0, Vector3(2.0, 0.55, 0.6))


static func _dry_trough(place: KitPlace) -> void:
	place.put(&"trough_broken" if place.state == KitPlace.State.RUIN else &"trough", 0.0, 0.0)
	place.put(&"marker_stone", -1.65, 0.0, 0.0, Vector3(0.4, 0.95, 0.36))
	place.put(&"flags", 0.4, 1.4, 4.0, Vector3(2.6, 0.05, 1.7))


static func _hand_cart(place: KitPlace) -> void:
	place.put(&"cart_small_broken", 0.0, 0.0)
	place.put(&"wheel_down", 0.4, 2.0, 0.0)
	place.put(&"sacks_burst", -2.6, 0.7, 28.0)
	place.put(&"barrel_staves", 2.2, -1.5, 0.0)


static func _hen_house(place: KitPlace) -> void:
	place.put(&"hen_box", 0.0, 0.0)
	place.put(&"fence_posts", 0.2, 3.1, 4.0, Vector3(5.0, 0.9, 0.1))
	place.put(&"bucket", 1.7, 1.2, 0.0)


static func _farm_implements(place: KitPlace) -> void:
	place.put(&"plough", -2.4, -0.4, 12.0)
	place.put(&"harrow", 1.0, 1.7, -20.0)
	place.put(&"roller", 2.5, -1.7, 34.0)
	place.put(&"wheel_down", -1.2, 2.2, 0.0)


static func _garden_beds(place: KitPlace) -> void:
	for index: int in 4:
		place.put(&"garden_bed", 0.0, (index - 1.5) * 2.1, place.rng.randf_range(-1.5, 1.5))
	place.put(&"bean_poles", 0.3, 1.05, 4.0)
	place.put(&"bucket", 2.8, -2.0, 0.0)


## Rails round a piece of grass, one side of them down.
static func _paddock(place: KitPlace) -> void:
	var half: Vector2 = Vector2(5.0, 4.0)
	place.put(&"rail_fence", 0.0, -half.y, 0.0, Vector3(half.x * 2.0, 1.15, 0.16))
	place.put(&"rail_fence", -half.x, 0.0, 90.0, Vector3(half.y * 2.0, 1.15, 0.16))
	place.put(&"rail_fence", half.x, -1.4, 90.0, Vector3(half.y * 1.3, 1.15, 0.16))
	place.put(&"rail_fence", -2.6, half.y, 0.0, Vector3(4.8, 1.15, 0.16))
	place.put(&"rail_fence_down", 2.5, half.y, 0.0)
	place.put(&"hay_rack", -1.6, -1.0, 24.0)
