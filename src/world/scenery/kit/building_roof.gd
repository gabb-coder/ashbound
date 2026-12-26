class_name BuildingRoof
extends RefCounted
## What is left over the walls of a BuildingSpec, as pieces of the kit: its
## gables, the trusses that still stand and their purlins, rafters, sheets.
##
## All of it is thought of along the ridge: `along` from its west or north
## end, `across` from its middle.

## A share of a gable's peak left and the module that has it, the most first.
const GABLES: Dictionary[float, StringName] = {
	0.85: &"gable", 0.45: &"gable_cut", 0.1: &"gable_low"
}
const RAFTERS: float = 4.4
## Purlins do not reach over more than this, m.
const PURLIN: float = 7.0
const PURLIN_THICK: float = 0.2
## Rafters lie this far over the heads of the walls, m.
const PLATE: float = 0.06


static func pieces(spec: BuildingSpec) -> Array[SceneryPiece]:
	var made: Array[SceneryPiece] = []
	var rise: float = spec.gable_height - spec.wall_height
	if rise <= 0.3:
		return made
	_gables(spec, rise, made)
	if spec.roof == BuildingSpec.Roof.GONE:
		return made
	_trusses(spec, rise, made)
	if spec.roof != BuildingSpec.Roof.TRUSSES:
		_rafters(spec, rise, made)
	return made


static func _is_along_x(spec: BuildingSpec) -> bool:
	return spec.ridge == BuildingSpec.Ridge.ALONG_X


static func _long(spec: BuildingSpec) -> float:
	return spec.footprint.x if _is_along_x(spec) else spec.footprint.y


static func _span(spec: BuildingSpec) -> float:
	return spec.footprint.y if _is_along_x(spec) else spec.footprint.x


## A frame whose x runs along the ridge, `high` over the ground.
static func _frame(spec: BuildingSpec, along: float, across: float, high: float) -> Transform3D:
	var at: float = along - _long(spec) * 0.5
	if _is_along_x(spec):
		return Transform3D(Basis.IDENTITY, Vector3(at, high, across))
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-across, high, at))


static func _turned(where: Transform3D, by: float) -> Transform3D:
	return where * Transform3D(Basis(Vector3.UP, by), Vector3.ZERO)


static func _gables(spec: BuildingSpec, rise: float, made: Array[SceneryPiece]) -> void:
	var sides: Array[BuildingOpening.Wall] = [BuildingOpening.Wall.WEST, BuildingOpening.Wall.EAST]
	if not _is_along_x(spec):
		sides = [BuildingOpening.Wall.NORTH, BuildingOpening.Wall.SOUTH]
	for end: int in 2:
		var top: float = BuildingWalls.top_at(spec, sides[end], _span(spec) * 0.5)
		if top < spec.wall_height - 0.05:
			continue
		var along: float = spec.wall_thickness * 0.5
		if end == 1:
			along = _long(spec) - along
		for share: float in GABLES:
			if spec.gable_left[end] >= share:
				made.append(
					spec.piece(
						GABLES[share],
						_turned(_frame(spec, along, 0.0, spec.wall_height), PI * 0.5),
						Vector3(_span(spec), rise, spec.wall_thickness), end * 3 + 1
					)
				)
				break


static func _trusses(spec: BuildingSpec, rise: float, made: Array[SceneryPiece]) -> void:
	var size: Vector3 = Vector3(_span(spec) - spec.wall_thickness, rise, 0.24)
	for index: int in spec.trusses.size():
		var is_last: bool = index == spec.trusses.size() - 1
		var module: StringName = &"truss_broken" if is_last and index > 0 else &"truss"
		made.append(
			spec.piece(
				module, _turned(_frame(spec, spec.trusses[index], 0.0, spec.wall_height), PI * 0.5),
				size, index
			)
		)
		if is_last:
			continue
		var gap: float = spec.trusses[index + 1] - spec.trusses[index]
		if gap > PURLIN:
			continue
		for side: float in [-1.0, 1.0]:
			# The side that is broken away holds none.
			if spec.trusses.size() == index + 2 and side < 0.0:
				continue
			made.append(
				spec.piece(
					&"beam_up",
					_frame(
						spec, spec.trusses[index] + gap * 0.5, side * size.x * 0.27,
						spec.wall_height + rise * 0.5
					),
					Vector3(gap + 0.5, PURLIN_THICK, PURLIN_THICK), index * 2 + int(side > 0.0)
				)
			)


static func _rafters(spec: BuildingSpec, rise: float, made: Array[SceneryPiece]) -> void:
	var long: float = spec.roof_to - spec.roof_from
	if long < 0.5:
		return
	var count: int = ceili(long / RAFTERS)
	var size: Vector3 = Vector3(long / count, rise, _span(spec) * 0.5)
	for index: int in count:
		var along: float = spec.roof_from + (index + 0.5) * size.x
		for side: int in 2:
			var where: Transform3D = _turned(
				_frame(spec, along, (0.5 - side) * size.z, spec.wall_height + PLATE), side * PI
			)
			made.append(spec.piece(&"rafters", where, size, index * 2 + side))
			if spec.roof == BuildingSpec.Roof.SHEETS:
				made.append(spec.piece(&"sheets", where, size, index * 2 + side))
	made.append(
		spec.piece(
			&"beam_up", _frame(spec, spec.roof_from + long * 0.5, 0.0, spec.gable_height - 0.2),
			Vector3(long + 0.4, 0.22, 0.12), 3
		)
	)
