class_name KitHamletWalls
extends RefCounted
## The walls of the houses people have left: bays to put side by side, one
## storey high, for a house that stands open, and the whole block of one that
## is shut up. Which quarter of the photo a bay begins with is its variety, so
## that whoever sets a row of them can let the stones run on (phase_of).

const MODULES: Dictionary[StringName, Vector3] = {
	&"bay": Vector3(2.25, 2.7, 0.6), &"bay_window": Vector3(2.25, 2.7, 0.6),
	&"bay_door": Vector3(2.25, 2.7, 0.6), &"bay_cart": Vector3(2.25, 2.7, 0.6),
	&"bay_low": Vector3(2.25, 0.9, 0.6), &"bay_up": Vector3(2.25, 2.7, 0.6),
	&"bay_window_up": Vector3(2.25, 2.7, 0.6), &"bay_torn_up": Vector3(2.25, 1.5, 0.6),
	&"house_shut": Vector3(6.75, 5.4, 5.7),
}
const RAISED: Array[StringName] = [&"bay_up", &"bay_window_up", &"bay_torn_up"]
## One for each side of the house.
const PARTS: Dictionary[StringName, int] = {&"house_shut": 4}
const LOOKS: Dictionary[StringName, int] = {
	&"bay": KitHamletBay.Look.BLANK, &"bay_window": KitHamletBay.Look.WINDOW,
	&"bay_door": KitHamletBay.Look.DOOR, &"bay_cart": KitHamletBay.Look.CART,
	&"bay_up": KitHamletBay.Look.BLANK, &"bay_window_up": KitHamletBay.Look.WINDOW,
}
## Of a shut house: how many of the bays that have no door have a window, in
## front, at the back and at its ends.
const WINDOWS: Vector3 = Vector3(0.85, 0.4, 0.22)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"bay_low":
			KitMasonry.wall(work, _tops(work, 0.75, 1.0), KitMasonry.Head.BROKEN)
		&"bay_torn_up":
			KitMasonry.wall(
				work, _tops(work, 0.3, work.size.y), KitMasonry.Head.BROKEN
			)
		&"house_shut": _house(work)
		_: _bay(work, LOOKS[module])


## The variety of the bay that is `index` along a wall, of the `usual` one:
## its photo begins where the last bay's ended.
static func phase_of(index: int, usual: int) -> int:
	return usual - posmod(usual, KitHamletBay.PHASES) + posmod(index, KitHamletBay.PHASES)


static func _bay(work: KitWork, look: int) -> void:
	var gap: Rect2 = KitHamletBay.hole(look, work.is_raised)
	var foot: float = 0.0 if work.is_raised else -KitWork.FOUNDATION
	KitHamletBay.solids(work, work.size.x, foot, work.size.y, gap)
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), Vector3(work.size.x, work.size.y, 0.8))
	if not work.is_drawn:
		return
	var here: Transform3D = Transform3D.IDENTITY
	KitHamletBay.faces(
		work, here, work.size.x, foot, work.size.y, gap,
		work.shape % KitHamletBay.PHASES * KitHamletBay.BAY, KitHamletBay.THICK, false,
		1.0 if work.is_raised else 0.0
	)
	if look == KitHamletBay.Look.BLANK:
		return
	var is_door: bool = look != KitHamletBay.Look.WINDOW
	KitHamletJoinery.dressings(
		work, here, gap, 0.0, KitHamletBay.THICK + KitHamletJoinery.PROUD * 2.0, is_door
	)
	if look != KitHamletBay.Look.CART:
		KitHamletJoinery.frame_left(work, here, gap, 0.1, is_door)


## Three or four steps across a bay that is broken off between `low` and
## `high`. Which end is the lower one is its variety: 0 to 3 to the right.
static func _tops(work: KitWork, low: float, high: float) -> Array[Vector3]:
	var steps: Array[Vector3] = []
	var count: int = 3 if high - low < 0.5 else 4
	var half: float = work.size.x * 0.5
	for index: int in count:
		var share: float = (index + work.rng.randf_range(0.0, 0.7)) / count
		if work.shape >= KitWork.SHAPES / 2:
			share = 1.0 - share
		steps.append(Vector3(
			lerpf(-half, half, float(index) / count), lerpf(-half, half, float(index + 1) / count),
			lerpf(high, low, clampf(share, 0.0, 1.0))
		))
	return steps


## A house nobody can get into: one block, and on each of its sides bays with
## shutters and a nailed door. Its longer sides are front (+z) and back.
static func _house(work: KitWork) -> void:
	var foot: float = -KitWork.FOUNDATION
	var high: float = work.size.y
	work.solid(
		Vector3(0.0, (high + foot) * 0.5, 0.0), Vector3(work.size.x, high - foot, work.size.z),
		KitWork.STONE
	)
	work.reach(
		Vector3(0.0, high * 0.5, 0.0), Vector3(work.size.x + 0.2, high, work.size.z + 0.2)
	)
	work.plains.append(work.solids[0])
	var storeys: int = maxi(roundi(high / KitHamletBay.STOREY), 1)
	var paint: Color = KitHamletJoinery.PAINTS[work.shape % KitHamletJoinery.PAINTS.size()]
	for side: int in 4:
		var is_long: bool = side % 2 == 0
		var wide: float = work.size.x if is_long else work.size.z
		var turn: Basis = Basis(Vector3.UP, side * PI * 0.5)
		var out: float = (work.size.z if is_long else work.size.x) * 0.5
		var bays: int = maxi(roundi(wide / KitHamletBay.BAY - 0.2), 1)
		var door: int = work.rng.randi() % bays if side == 0 or work.rng.randf() < 0.3 else -1
		if door >= 0 and bays > 2:
			# Not right at a corner, whose stones want room.
			door = clampi(door, 1, bays - 2)
		var share: float = [WINDOWS.x, WINDOWS.z, WINDOWS.y, WINDOWS.z][side]
		for storey: int in storeys:
			for index: int in bays:
				var look: int = KitHamletBay.Look.BLANK
				if storey == 0 and index == door:
					look = KitHamletBay.Look.DOOR
				elif work.rng.randf() < share:
					look = KitHamletBay.Look.WINDOW
				_shut_bay(
					work, Transform3D(turn, turn * Vector3(
						((index + 0.5) / bays - 0.5) * wide, storey * KitHamletBay.STOREY, out
					)),
					wide / bays, look, Vector2i(index, storey), work.part == side, paint
				)


static func _shut_bay(
	work: KitWork, frame: Transform3D, wide: float, look: int, at: Vector2i,
	is_shown: bool, paint: Color
) -> void:
	var gap: Rect2 = KitHamletBay.hole(look, at.y > 0)
	if gap.has_area() and work.plains.size() < FarLook.MOST:
		var seen: Rect2 = gap.intersection(Rect2(-wide, 0.0, wide * 2.0, gap.end.y))
		var middle: Vector2 = seen.get_center()
		work.plains.append(ScenerySolid.make(
			Transform3D(frame.basis, frame * Vector3(middle.x, middle.y, 0.0)),
			Vector3(seen.size.x * 0.5, seen.size.y * 0.5, 0.04), KitWork.WOOD
		))
	if not (work.is_drawn and is_shown):
		return
	var foot: float = -KitWork.FOUNDATION if at.y == 0 else 0.0
	KitHamletBay.faces(
		work, frame, wide, foot, KitHamletBay.STOREY, gap, at.x * wide, KitHamletJoinery.RECESS, true,
		at.y
	)
	if look == KitHamletBay.Look.BLANK:
		return
	var is_door: bool = look == KitHamletBay.Look.DOOR
	KitHamletJoinery.dressings(work, frame, gap, -0.12, 0.3, is_door)
	KitHamletJoinery.shut(work, frame, gap, paint, is_door)
