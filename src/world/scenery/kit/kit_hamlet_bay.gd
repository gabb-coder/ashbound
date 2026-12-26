class_name KitHamletBay
extends RefCounted
## One bay of a house wall with its window or its doorway: the faces round the
## hole, the dressed stones that frame it and what is left of the joinery. A
## house is a few of these side by side; the house that is still shut up draws
## the same bays on its one block. All in the frame a bay is given: x along
## the wall, +z out of the house.

enum Look { BLANK, WINDOW, DOOR, CART }

## A bay, a storey and the thickness of a wall, m. The photo of the masonry
## repeats every 3 m: four bays are three of them, so that it runs on from bay
## to bay (`phase`).
const BAY: float = 2.25
const STOREY: float = 2.7
const THICK: float = 0.6
const PHASES: int = 4
## Doorways are high enough for a person on ground that rises a little into
## the house, m; sills on the ground floor too high to climb over.
const DOOR: Vector2 = Vector2(1.2, 2.3)
const CART: Vector2 = Vector2(2.06, 2.36)
const WINDOW: Rect2 = Rect2(-0.45, 1.4, 0.9, 0.92)
const WINDOW_UP: Rect2 = Rect2(-0.45, 0.7, 0.9, 1.2)
## Old limewash inside, m of it left between the floor and the damp.
const LIMEWASH: Color = Color(1.0, 0.98, 0.93)


## The hole of a bay, x and y; one that goes down to the foundation is a door.
static func hole(look: int, is_up: bool) -> Rect2:
	match look:
		Look.WINDOW:
			return WINDOW_UP if is_up else WINDOW
		Look.DOOR, Look.CART:
			var wide: Vector2 = DOOR if look == Look.DOOR else CART
			return Rect2(
				-wide.x * 0.5, -KitWork.FOUNDATION, wide.x, wide.y + KitWork.FOUNDATION
			)
	return Rect2()


## Where a bay is solid: under, beside and over its hole.
static func solids(work: KitWork, wide: float, foot: float, top: float, gap: Rect2) -> void:
	for part: Rect2 in _round(wide, foot, top, gap):
		var middle: Vector2 = part.get_center()
		work.solid(
			Vector3(middle.x, middle.y, 0.0), Vector3(part.size.x, part.size.y, THICK),
			KitWork.STONE
		)
	work.plains.append(_block(Rect2(-wide * 0.5, foot, wide, top - foot), THICK, KitWork.STONE))
	if gap.has_area():
		work.plains.append(_block(gap, THICK + 0.06, KitWork.WOOD))


## The faces of a bay. With `depth` for its thickness it has two and is seen
## through; a shut one has only its outer, at z 0, and `depth` is how far its
## hole goes in.
static func faces(
	work: KitWork, frame: Transform3D, wide: float, foot: float, top: float, gap: Rect2,
	phase: float, depth: float, is_shut: bool, storey: float = 0.0
) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.ash = 0.0
	var out: float = 0.0 if is_shut else depth * 0.5
	var back: float = out - depth
	var outside: Color = work.stone_tint * 0.88
	var inside: Color = LIMEWASH * Color(work.stone_tint, 1.0)
	for part: Rect2 in _round(wide, foot, top, gap):
		var singe: Vector4 = _soots(work, part, storey)
		by.tint = outside
		flat(by, frame, part, out, 1.0, phase + wide * 0.5, singe)
		if not is_shut:
			by.tint = inside
			flat(by, frame, part, back, -1.0, phase + wide * 0.5, singe)
	by.tint = outside * 0.92
	by.burn = work.soot(0.5 + storey * 0.3)
	if gap.has_area():
		_reveal(by, frame, gap, out, back)
	if is_shut:
		return
	var half: float = wide * 0.5
	for side: float in [-1.0, 1.0]:
		var near: float = out if side > 0.0 else back
		var far: float = back if side > 0.0 else out
		by.quad(
			frame * Vector3(side * half, top, near), frame * Vector3(side * half, top, far),
			frame * Vector3(side * half, foot, far), frame * Vector3(side * half, foot, near),
			Vector2(0.3 + side, -top)
		)
	by.ash = work.ash
	by.quad(
		frame * Vector3(-half, top, back), frame * Vector3(half, top, back),
		frame * Vector3(half, top, out), frame * Vector3(-half, top, out), Vector2(phase, 0.4)
	)


## The soot at the four corners of a part of the wall, `storey` floors up.
static func _soots(work: KitWork, part: Rect2, storey: float) -> Vector4:
	var over: float = work.soot(clampf((part.end.y + storey * STOREY) / 5.0, 0.0, 1.0))
	var under: float = work.soot(clampf((part.position.y + storey * STOREY) / 5.0, 0.0, 1.0))
	return Vector4(over, over, under, under)


## The four sides of a hole.
static func _reveal(
	by: KitMesh, frame: Transform3D, gap: Rect2, out: float, back: float
) -> void:
	var a: Vector2 = gap.position
	var b: Vector2 = gap.end
	by.quad(
		frame * Vector3(a.x, b.y, out), frame * Vector3(a.x, b.y, back),
		frame * Vector3(a.x, a.y, back), frame * Vector3(a.x, a.y, out), Vector2(0.4, 0.2)
	)
	by.quad(
		frame * Vector3(b.x, b.y, back), frame * Vector3(b.x, b.y, out),
		frame * Vector3(b.x, a.y, out), frame * Vector3(b.x, a.y, back), Vector2(1.4, 0.6)
	)
	by.quad(
		frame * Vector3(a.x, b.y, out), frame * Vector3(b.x, b.y, out),
		frame * Vector3(b.x, b.y, back), frame * Vector3(a.x, b.y, back), Vector2(0.1, 1.2)
	)
	by.quad(
		frame * Vector3(a.x, a.y, back), frame * Vector3(b.x, a.y, back),
		frame * Vector3(b.x, a.y, out), frame * Vector3(a.x, a.y, out), Vector2(0.9, 1.9)
	)


## An upright piece of the wall's outer (`facing` 1) or inner face at `z`. The
## photo runs on from where the bay begins, `across` m along it.
static func flat(
	by: KitMesh, frame: Transform3D, part: Rect2, z: float, facing: float, across: float,
	singe: Vector4
) -> void:
	var left: float = part.position.x if facing > 0.0 else part.end.x
	var right: float = part.end.x if facing > 0.0 else part.position.x
	by.quad(
		frame * Vector3(left, part.end.y, z), frame * Vector3(right, part.end.y, z),
		frame * Vector3(right, part.position.y, z), frame * Vector3(left, part.position.y, z),
		Vector2(facing * (across + left), 1.3 * (1.0 - facing) - part.end.y), singe
	)


## What is left of a bay round its hole, in rows as SolidJoin likes them.
static func _round(wide: float, foot: float, top: float, gap: Rect2) -> Array[Rect2]:
	if not gap.has_area():
		return [Rect2(-wide * 0.5, foot, wide, top - foot)]
	var low: float = maxf(gap.position.y, foot)
	var parts: Array[Rect2] = []
	if low > foot + 0.01:
		parts.append(Rect2(-wide * 0.5, foot, wide, low - foot))
	parts.append(Rect2(-wide * 0.5, low, gap.position.x + wide * 0.5, gap.end.y - low))
	parts.append(Rect2(gap.end.x, low, wide * 0.5 - gap.end.x, gap.end.y - low))
	parts.append(Rect2(-wide * 0.5, gap.end.y, wide, top - gap.end.y))
	return parts


static func _block(area: Rect2, thick: float, of: SurfaceMaterial) -> ScenerySolid:
	var middle: Vector2 = area.get_center()
	return ScenerySolid.make(
		Transform3D(Basis.IDENTITY, Vector3(middle.x, middle.y, 0.0)),
		Vector3(area.size.x, area.size.y, thick) * 0.5, of
	)
