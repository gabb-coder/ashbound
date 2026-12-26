class_name RecipesFields
extends RefCounted
## The larger pieces of a farm's surroundings that are put together of several
## modules: an orchard, a row of hives, a hayfield half raked, the wood yard.

static func build(place: KitPlace, kind: StringName) -> void:
	match kind:
		&"orchard": _orchard(place)
		&"hive_row": _hive_row(place)
		&"hay_field": _hay_field(place)
		&"wood_yard": _wood_yard(place)


## Three rows of fruit trees, one of them felled and not yet cleared away.
static func _orchard(place: KitPlace) -> void:
	var gone: int = place.rng.randi_range(5, 6)
	for index: int in 9:
		var x: float = (index % 3 - 1) * 5.0 + place.rng.randf_range(-0.5, 0.5)
		var z: float = (index / 3 - 1) * 5.0 + place.rng.randf_range(-0.5, 0.5)
		if index == gone:
			place.put(&"stump", x, z, 0.0, Vector3(0.45, 0.55, 0.45), 0.0, Vector2.ZERO, 0.9)
			place.put(&"limb_down", x + 1.3, z + 0.9, place.rng.randf_range(0.0, 90.0))
			continue
		var high: float = place.around(3.8, 0.15)
		place.put(
			&"fruit_tree", x, z, place.rng.randf_range(0.0, 360.0), Vector3(0.36, high, 0.36), 0.0,
			Vector2(place.rng.randf_range(-7.0, 7.0), place.rng.randf_range(-7.0, 7.0)),
			place.rng.randf_range(0.5, 1.0)
		)


## Hives side by side on the lee side of something, two of them open.
static func _hive_row(place: KitPlace) -> void:
	for index: int in 5:
		if index == 3:
			continue
		place.put(
			&"hive", (index - 2) * 1.25 + place.rng.randf_range(-0.08, 0.08),
			place.rng.randf_range(-0.12, 0.12), place.rng.randf_range(-9.0, 9.0)
		)
	place.put(&"flags", 1.25, 0.0, 6.0, Vector3(0.8, 0.05, 0.7))


## Cocks in two rows, as far as they got, and the swathes still to be raked.
static func _hay_field(place: KitPlace) -> void:
	for index: int in 4:
		var x: float = (index % 2 - 0.5) * 6.2 + place.rng.randf_range(-0.4, 0.4)
		var z: float = (index / 2 - 0.5) * 5.0 + place.rng.randf_range(-0.4, 0.4)
		if index == 3:
			place.put(&"hay_spread", x, z, place.rng.randf_range(-20.0, 20.0))
			continue
		var wide: float = place.around(2.2, 0.1)
		place.put(
			&"haycock", x, z, place.rng.randf_range(0.0, 180.0),
			Vector3(wide, place.around(0.95, 0.05), wide * 0.92), 0.0, Vector2.ZERO, 0.4
		)
	place.put(&"hay_spread", 0.3, -0.2, 84.0, Vector3(3.6, 0.2, 1.3))


## Logs stacked for a winter, the block they were split on, and what still
## lay there to be split.
static func _wood_yard(place: KitPlace) -> void:
	place.put(&"log_pile", -1.3, -0.4, 2.0)
	place.put(&"log_pile", 1.25, -0.45, -3.0)
	place.put(&"stump", 0.4, 2.0, 30.0, Vector3(0.62, 0.55, 0.62), 0.0, Vector2.ZERO, 0.2)
	place.put(&"trunk_down", -2.2, 2.9, 14.0, Vector3(3.4, 0.55, 0.46))
	place.put(&"poles_down", 2.6, 2.6, -30.0, Vector3(2.0, 0.26, 0.9))
