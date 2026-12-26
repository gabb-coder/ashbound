class_name RecipesStonePlaces
extends RefCounted
## Places in the open land that are built of stone: folds, barns, huts, field
## walls, a kiln.

const W: Dictionary = BuildingOpening.Wall
const S: Dictionary = BuildingOpening.State


static func build(place: KitPlace, kind: StringName) -> void:
	match kind:
		&"hay_barn": _hay_barn(place)
		&"wall_corner": _wall_corner(place)
		&"sheepfold": _sheepfold(place)
		&"field_gate": _field_gate(place)
		&"stone_hut": _stone_hut(place)
		&"lime_kiln": _lime_kiln(place)
		&"lambing_shelter": _lambing_shelter(place)
		&"cairn": _cairn(place)
		&"rick_yard": rick_yard(place)


## An opening from `from` to `to` along a side; `sill` and `head`, m.
static func opening(
	side: BuildingOpening.Wall, from: float, to: float, sill: float = 0.0, head: float = 2.1,
	state: BuildingOpening.State = BuildingOpening.State.WHOLE
) -> BuildingOpening:
	var made: BuildingOpening = BuildingOpening.new()
	made.side = side
	made.from = from
	made.to = to
	made.sill = sill
	made.head = head
	made.state = state
	return made


## Ten metres long, one gable whole against the sky, a cart's way in and one
## where the wall came down.
static func _hay_barn(place: KitPlace) -> void:
	var spec: BuildingSpec = BuildingSpec.new()
	spec.footprint = Vector2(10.0, 5.4)
	spec.wall_height = 3.0
	spec.gable_height = 7.3
	spec.gable_left = Vector2(1.0, place.by_state(1.0, 0.5, 0.0))
	spec.openings = [
		opening(W.SOUTH, 3.4, 6.4, 0.0, 9.0),
		opening(W.NORTH, 6.0, 8.6, 0.0, 9.0, S.FALLEN),
	]
	if place.state != KitPlace.State.RUIN:
		spec.openings.append(opening(W.EAST, 1.7, 3.7, 0.0, 2.2))
		spec.roof = BuildingSpec.Roof.SHEETS if place.state == KitPlace.State.WHOLE else BuildingSpec.Roof.RAFTERS
		spec.roof_from = 0.5
		spec.roof_to = place.by_state(6.4, 4.4, 0.0)
	else:
		spec.wall_tops = [
			Vector2(3.0, 1.6), Vector2(1.6, 1.2), Vector2(3.0, 1.2), Vector2(3.0, 3.0)
		]
	place.building(spec)
	place.put(&"rubble_heap", 3.6, -3.9, 8.0, Vector3(2.4, 0.8, 1.6))
	place.put(&"beam", 2.0, 0.3, 25.0, Vector3(4.2, 0.2, 0.2), 0.02, Vector2(0.0, 1.0), 0.8)
	place.put(&"hay_rack", -3.2, -1.3, 0.0)
	if place.state != KitPlace.State.WHOLE:
		place.put(&"sheet", -2.6, 4.1, place.rng.randf_range(0.0, 180.0))
	place.put(&"skirt", -3.4, 3.1, 0.0, Vector3(3.0, 0.2, 0.7))


## Where two field walls meet, a stile over one of them and a tree that was
## left standing in the corner.
static func _wall_corner(place: KitPlace) -> void:
	var corner: Vector2 = Vector2(-5.0, -5.4)
	place.field_wall(corner + Vector2(0.2, 0.0), corner + Vector2(3.6, 0.0), 1.35)
	place.put(&"stile", corner.x + 4.4, corner.y, 0.0, Vector3(1.6, 1.35, 0.5))
	place.field_wall(corner + Vector2(5.2, 0.0), corner + Vector2(11.4, 0.0), 1.35)
	place.field_wall(corner, corner + Vector2(0.0, 7.4), 1.35)
	place.line(
		&"field_wall_tumbled", corner + Vector2(0.0, 7.4), corner + Vector2(0.0, 10.6), 0.28, 1.4
	)
	place.line(
		&"field_wall_end", corner + Vector2(0.0, 13.0), corner + Vector2(0.0, 10.6), 1.25, 0.5
	)
	place.snag(corner.x + 1.9, corner.y + 2.1, 11.0)
	if place.state != KitPlace.State.RUIN:
		place.snag(corner.x + 7.6, corner.y + 3.1, 7.4)
	else:
		place.put(&"trunk_down", corner.x + 7.0, corner.y + 3.4, 24.0)
	place.put(&"trough", corner.x + 2.6, corner.y + 6.4, 92.0)
	place.put(&"limb_down", corner.x + 4.6, corner.y + 4.4, 35.0)


## A ring of wall with one way in, and beside it the trees that gave it shade.
static func _sheepfold(place: KitPlace) -> void:
	var out: float = 4.9
	var sides: int = 10
	var gone: int = 6
	for index: int in sides:
		if index == 2:
			continue
		var a: Vector2 = Vector2.from_angle(TAU * index / sides) * out
		var b: Vector2 = Vector2.from_angle(TAU * (index + 1) / sides) * out
		if index == gone:
			place.line(&"field_wall_tumbled", a, b, 0.28, 1.4)
		elif index == 3 and place.state != KitPlace.State.WHOLE:
			place.line(&"field_wall_low", a, b, 0.8, 0.5)
		elif place.state == KitPlace.State.RUIN and index in [0, 7, 8]:
			place.line(&"field_wall_low", a, b, place.rng.randf_range(0.7, 0.95), 0.5)
		else:
			place.line(&"field_wall", a, b, 1.4, 0.5)
	# The wing that turned the flock in.
	var way_in: Vector2 = Vector2.from_angle(TAU * 2.0 / sides) * out
	place.line(&"field_wall_end", way_in, way_in * 1.5 + Vector2(0.6, 0.2), 1.3, 0.5)
	place.put(&"gate_stone", way_in.x, way_in.y, 20.0, Vector3(0.5, 1.7, 0.5))
	place.put(&"hurdle_down", 0.0, 4.5, 14.0)
	place.put(&"trough", -1.6, -3.0, -28.0, Vector3(1.9, 0.6, 0.7))
	place.put(&"rubble", -3.0, -4.7, 20.0, Vector3(2.2, 0.26, 1.5))
	place.snag(6.7, -2.8, 9.4)
	place.snag(-6.6, 1.9, 8.2)
	if place.state != KitPlace.State.RUIN:
		place.put(&"hay_rack", 1.6, -1.2, 32.0)


## Two gate stones, the gate off its hinges, the wall broken both ways.
static func _field_gate(place: KitPlace) -> void:
	for side: float in [-1.0, 1.0]:
		place.put(&"gate_stone", side * 1.95, 0.0, 0.0, Vector3(0.6, place.around(1.7, 0.06), 0.6))
		place.field_wall(Vector2(side * 2.3, 0.0), Vector2(side * 9.6, side * -0.8), 1.3)
	if place.state == KitPlace.State.WHOLE:
		place.put(
			&"gate", -0.7, 1.35, -118.0 + 180.0, Vector3(3.0, 1.2, 0.09), 0.0, Vector2(4.0, 0.0)
		)
	else:
		place.put(&"gate_down", 0.2, 1.5, -24.0)
	place.snag(5.2, -2.9, 9.6)
	place.put(&"trough", -4.4, 2.3, 6.0, Vector3(2.2, 0.55, 0.7))
	if place.state == KitPlace.State.RUIN:
		place.put(&"stump", -6.6, -2.6, 0.0)


## Where tools were kept: no hearth in it and nobody lived here.
static func _stone_hut(place: KitPlace) -> void:
	var spec: BuildingSpec = BuildingSpec.new()
	spec.footprint = Vector2(6.0, 4.4)
	spec.wall_height = 2.4
	spec.wall_thickness = 0.55
	spec.gable_height = 4.8
	spec.gable_left = Vector2(1.0, place.by_state(0.7, 0.0, 0.0))
	spec.openings = [opening(W.SOUTH, 2.1, 4.1, 0.0, 2.0)]
	if place.state == KitPlace.State.WHOLE:
		spec.openings.append(opening(W.NORTH, 2.3, 3.4, 1.4, 2.1))
		spec.openings.append(opening(W.EAST, 1.2, 3.2, 0.0, 2.0))
		spec.roof = BuildingSpec.Roof.RAFTERS
		spec.roof_from = 0.4
		spec.roof_to = 3.0
	else:
		spec.wall_tops = [
			Vector2(2.4, 1.5), Vector2(1.5, 1.1), Vector2(2.4, 1.1), Vector2(2.4, 2.4)
		]
		spec.openings.append(opening(W.EAST, 1.0, 3.2, 0.0, 9.0, S.FALLEN))
		place.put(&"beam", 0.4, -0.2, 62.0, Vector3(4.0, 0.2, 0.2), 1.05, Vector2(0.0, 27.0), 0.85)
	place.building(spec)
	place.field_wall(Vector2(3.0, -1.95), Vector2(8.6, -3.2), 1.25)
	place.put(&"rubble_heap", 4.3, 1.1, 30.0, Vector3(1.9, 0.75, 1.7))
	place.snag(-5.2, 2.8, 9.2)
	place.snag(-6.0, -1.6, 7.2)
	place.put(&"bench", -1.6, -1.2, 0.0)


## Four drums of wall, each narrower than the one below, and the black arch
## the lime was drawn from.
static func _lime_kiln(place: KitPlace) -> void:
	var high: float = place.by_state(7.2, 7.2, 5.6)
	place.put(&"kiln", 0.0, 0.0, 0.0, Vector3(5.2, high, 5.2))
	if place.state == KitPlace.State.RUIN:
		place.snag(-4.6, -2.4, 8.0)
	place.put(&"rubble_heap", -3.5, 3.0, 20.0, Vector3(2.0, 0.85, 1.7))
	place.put(&"rubble", 2.9, 3.0, -30.0, Vector3(2.0, 0.28, 1.4))
	place.put(&"barrow", 1.4, 4.6, 24.0)
	place.put(&"sacks_burst", -1.4, 4.4, 70.0)


## Open to the south, its roof mostly gone, a rack still in it.
static func _lambing_shelter(place: KitPlace) -> void:
	var spec: BuildingSpec = BuildingSpec.new()
	spec.footprint = Vector2(4.9, 3.4)
	spec.wall_height = 1.9
	spec.is_dressed = false
	spec.wall_thickness = 0.5
	var low: float = place.by_state(1.9, 1.3, 0.9)
	spec.wall_tops = [
		Vector2(1.9, 1.9), Vector2(1.9, low), Vector2.ZERO, Vector2(1.9, minf(low + 0.4, 1.9))
	]
	place.building(spec)
	for x: float in [-1.5, 0.0, 1.5]:
		if place.state != KitPlace.State.RUIN or x < 1.0:
			place.put(&"beam_up", x, 0.1, 90.0, Vector3(3.6, 0.16, 0.12), 1.92, Vector2(0.0, -4.0))
	if place.state != KitPlace.State.RUIN:
		place.put(&"sheet", -0.95, 0.1, 3.0, Vector3(0.95, 0.08, 2.9), 2.06, Vector2(4.0, 0.0))
	else:
		place.put(&"sheet_leaning", -1.4, 2.6, 12.0)
	place.put(&"hay_rack", 0.9, -0.75, 0.0)
	place.put(&"rubble", 3.4, 1.4, 60.0, Vector3(1.8, 0.24, 1.2))
	place.snag(-4.0, 2.7, 8.4)
	place.snag(4.4, -2.7, 7.6)


## Only on tops: the hill is all the height it needs.
static func _cairn(place: KitPlace) -> void:
	place.put(&"cairn_pile", 0.0, 0.0, 0.0, Vector3(2.0, place.by_state(2.0, 1.7, 1.2), 2.0))
	place.put(&"rubble", 0.6, 0.5, 40.0, Vector3(3.2, 0.24, 2.8))
	for at: Vector2 in [Vector2(3.4, 1.0), Vector2(-2.6, 3.0), Vector2(1.0, -3.4)]:
		place.put(&"marker_stone", at.x, at.y, place.rng.randf_range(0.0, 180.0))


## Three stands that ricks were built on, two frames charred, one stand bare
## where all of it burnt.
static func rick_yard(place: KitPlace) -> void:
	rick_stands(place)
	place.snag(-4.6, -3.0, 8.4)
	place.put(&"ladder_down", -3.4, 1.6, 78.0)


static func rick_stands(place: KitPlace) -> void:
	var stands: Array[Vector2] = [Vector2(-1.2, -1.6), Vector2(3.6, -0.4), Vector2(0.4, 3.6)]
	for index: int in stands.size():
		var at: Vector2 = stands[index]
		var is_bare: bool = index == 1 or place.state == KitPlace.State.RUIN and index == 2
		for corner: Vector2 in [
			Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)
		]:
			var is_over: bool = is_bare and corner == Vector2(1.0, 1.0)
			var foot: Vector2 = at + corner * (1.0 if not is_over else 1.25)
			place.put(
				&"staddle", foot.x, foot.y, place.rng.randf_range(0.0, 90.0),
				Vector3(0.7, 0.68, 0.7), 0.0 if not is_over else 0.3,
				Vector2.ZERO if not is_over else Vector2(82.0, 0.0)
			)
		if is_bare:
			place.put(
				&"rick_burnt", at.x, at.y, place.rng.randf_range(0.0, 90.0), Vector3(2.9, 0.26, 2.9)
			)
		else:
			place.put(
				&"rick_frame", at.x, at.y, place.rng.randf_range(-4.0, 4.0),
				Vector3(2.8, 0.24, 2.8), 0.68, Vector2.ZERO, 0.8
			)
