class_name KitWorksStone
extends RefCounted
## Great cut stones, laid on the face of something that is solid already: each
## stands a hand's breadth proud of it at most, with chamfered edges, chipped
## corners and a joint round it that the core shows through. All the works
## yard's towers, its arch, walls and steps are faced with these.
##
## A face is a frame: x to the right along it as it is seen, y up it, z out of
## it. Stones are given by their outlines on it, m.

const STONE: StringName = SceneryMaterials.ASHLAR
## Half of the joint between two stones, m.
const JOINT: float = 0.013
## Edges slope back this deep under the face, m: past the core.
const SUNK: float = 0.02
## How wide a chamfer is, and how wide where a corner was knocked off, m.
const EDGE: Vector2 = Vector2(0.018, 0.05)
const CHIP: Vector2 = Vector2(0.08, 0.2)
const CHIPPED: float = 0.22
const OVERHEAD: float = 2.6
## How far a rough stone's face stands out in its middle, m.
const BULGE: float = 0.045
## Its edges stay this far out of what it faces, m, or that would show round
## its middle like ink round a drawing.
const LEAST_PROUD: float = 0.012
## Where a stone has dropped out the rubble behind it is seen, as far back as
## that: so much darker than its neighbours, and sooted.
const BEHIND: float = 0.62
const BEHIND_SOOT: float = 0.12


## What a stone looks like beside its neighbours: `tone` is the darkest a
## stone may be beside the palest.
static func colour(work: KitWork, by: KitMesh, tone: float = 0.62, soot: float = 0.0) -> void:
	var pale: float = by.rng.randf_range(tone, 1.0)
	# Some are warmer and some colder: they did not all come from one bed.
	var warm: float = by.rng.randf_range(-0.05, 0.05)
	by.tint = work.stone_tint * pale * Color(1.0 + warm, 1.0, 1.0 - warm)
	by.burn = clampf(soot * by.rng.randf_range(0.4, 1.3), 0.0, 1.0)


## The same for what is seen where a stone has dropped out.
static func colour_behind(work: KitWork, by: KitMesh, tone: float, soot: float) -> void:
	colour(work, by, tone, soot)
	by.tint *= BEHIND
	by.burn = minf(by.burn + BEHIND_SOOT, 1.0)


## One stone, its corners top left, top right, bottom right, bottom left.
## `is_rough`: left as the hammer left it, not dressed flat.
static func stone(
	by: KitMesh, face: Transform3D, outline: PackedVector2Array, proud: float,
	is_rough: bool = false, joint: float = JOINT, sunk: float = SUNK
) -> void:
	var middle: Vector2 = (outline[0] + outline[1] + outline[2] + outline[3]) * 0.25
	var foot: PackedVector3Array = PackedVector3Array()
	var head: PackedVector3Array = PackedVector3Array()
	for corner: int in 4:
		var at: Vector2 = outline[corner]
		var along: Vector2 = Vector2(signf(middle.x - at.x), 0.0)
		var up: Vector2 = Vector2(0.0, signf(middle.y - at.y))
		var root: Vector2 = at + (along + up) * joint
		var cut: Vector2 = Vector2(
			by.rng.randf_range(EDGE.x, EDGE.y), by.rng.randf_range(EDGE.x, EDGE.y)
		)
		if by.rng.randf() < CHIPPED:
			cut = Vector2(by.rng.randf_range(CHIP.x, CHIP.y), by.rng.randf_range(CHIP.x, CHIP.y))
		cut = cut.min((middle - at).abs() * 0.34)
		foot.append(face * Vector3(root.x, root.y, -sunk))
		root += along * cut.x + up * cut.y
		# A rough one bulges from its edges to where a flat one lies.
		var out: float = maxf(proud - BULGE * 0.8, LEAST_PROUD) if is_rough else proud
		head.append(face * Vector3(root.x, root.y, out))
	var uv: Vector2 = Vector2(by.rng.randf(), by.rng.randf()) * 5.0
	if is_rough:
		_rough(by, head, face.basis.z, uv)
	else:
		by.quad(head[0], head[1], head[2], head[3], uv)
	# Nobody sees the upper edge of what is over his head.
	var is_high: bool = middle.y > OVERHEAD and absf(face.basis.z.y) < 0.5
	for corner: int in range(1 if is_high else 0, 4):
		var next: int = (corner + 1) % 4
		by.quad(foot[corner], foot[next], head[next], head[corner], uv + Vector2(corner, 0.7))


## An upright, square stone from `from` to `to` (its lower left and upper
## right corner).
static func square(
	by: KitMesh, face: Transform3D, from: Vector2, to: Vector2, proud: float,
	is_rough: bool = false, joint: float = JOINT, sunk: float = SUNK
) -> void:
	stone(
		by, face, [Vector2(from.x, to.y), to, Vector2(to.x, from.y), from], proud, is_rough, joint,
		sunk
	)


## The face of one alone, for a side that is seen from far off or not at all.
static func plain(
	by: KitMesh, face: Transform3D, from: Vector2, to: Vector2, proud: float
) -> void:
	var gap: Vector2 = Vector2.ONE * EDGE.x
	from += gap
	to -= gap
	by.quad(
		face * Vector3(from.x, to.y, proud), face * Vector3(to.x, to.y, proud),
		face * Vector3(to.x, from.y, proud), face * Vector3(from.x, from.y, proud),
		Vector2(by.rng.randf(), by.rng.randf()) * 5.0
	)


## Where along `from` to `to` one stone ends and the next begins, each about
## `long` m, none less than a third of that.
static func cuts(
	rng: RandomNumberGenerator, from: float, to: float, long: float
) -> PackedFloat32Array:
	var found: PackedFloat32Array = [from]
	var at: float = from
	while to - at > long * 1.4:
		at += long * rng.randf_range(0.7, 1.3)
		if to - at < long * 0.35:
			break
		found.append(at)
	found.append(to)
	return found


## A face between four corners that stands out unevenly.
static func _rough(
	by: KitMesh, corners: PackedVector3Array, out: Vector3, uv: Vector2
) -> void:
	var rows: Array[PackedVector3Array] = []
	for row: int in 4:
		var points: PackedVector3Array = PackedVector3Array()
		for column: int in 5:
			var at: Vector3 = corners[0].lerp(corners[1], column / 4.0).lerp(
				corners[3].lerp(corners[2], column / 4.0), row / 3.0
			)
			if row > 0 and row < 3 and column > 0 and column < 4:
				at += out * by.rng.randf_range(0.1, 1.0) * BULGE
			points.append(at)
		rows.append(points)
	by.skin(rows, false, [], uv)


## A whole stone, seen from every side: its middle at `frame`, its edges
## chamfered and a corner or two gone.
static func block(
	by: KitMesh, frame: Transform3D, measure: Vector3, is_rough: bool = false
) -> void:
	var half: Vector3 = measure * 0.5
	var cut: float = minf(
		by.rng.randf_range(EDGE.x, EDGE.y) * 1.3, half[half.min_axis_index()] * 0.5
	)
	# Each corner is cut back by so much along every edge.
	var cuts_at: PackedFloat32Array = PackedFloat32Array()
	for corner: int in 8:
		var is_chipped: bool = by.rng.randf() < CHIPPED * 0.7
		var most: float = half[half.min_axis_index()] * 0.7
		cuts_at.append(minf(by.rng.randf_range(CHIP.x, CHIP.y), most) if is_chipped else cut)
	var uv: Vector2 = Vector2(by.rng.randf(), by.rng.randf()) * 5.0
	for index: int in KitShapes.FACES.size():
		var axis: int = 1 if index == 0 or index == 5 else (0 if index == 1 or index == 2 else 2)
		var points: PackedVector3Array = PackedVector3Array()
		var way: Vector3 = Vector3.ZERO
		for corner: int in KitShapes.FACES[index]:
			var out: Vector3 = _outward(corner)
			way = Vector3.ZERO
			way[axis] = out[axis]
			var at: Vector3 = out * half - (out - way) * cuts_at[corner]
			points.append(frame * at)
		if is_rough and index > 0 and index < 5:
			_rough(by, points, frame.basis * way, uv)
		else:
			by.quad(points[0], points[1], points[2], points[3], uv + Vector2(index, 0.0) * 0.61)
	_bevels(by, frame, half, cuts_at, uv)


static func _outward(corner: int) -> Vector3:
	return Vector3(corner & 1, corner >> 1 & 1, corner >> 2 & 1) * 2.0 - Vector3.ONE


## The slopes along a block's twelve edges and across its eight corners.
static func _bevels(
	by: KitMesh, frame: Transform3D, half: Vector3, cuts_at: PackedFloat32Array, uv: Vector2
) -> void:
	for axis: int in 3:
		var a: int = (axis + 1) % 3
		var b: int = (axis + 2) % 3
		for corner: int in 8:
			var out: Vector3 = _outward(corner)
			if out[axis] > 0.0:
				continue
			var far: int = corner | (1 << axis)
			var points: PackedVector3Array = PackedVector3Array()
			for end: int in [corner, far]:
				for flat: int in [a, b]:
					# On the face that looks along `flat`.
					var at: Vector3 = _outward(end) * half
					for other: int in 3:
						if other != flat:
							at[other] -= signf(at[other]) * cuts_at[end]
					points.append(frame * at)
			if out[a] * out[b] > 0.0:
				by.quad(points[1], points[0], points[2], points[3], uv)
			else:
				by.quad(points[0], points[1], points[3], points[2], uv)
	for corner: int in 8:
		var out: Vector3 = _outward(corner)
		var points: PackedVector3Array = PackedVector3Array()
		for flat: int in 3:
			var at: Vector3 = out * half
			for other: int in 3:
				if other != flat:
					at[other] -= out[other] * cuts_at[corner]
			points.append(frame * at)
		if out.x * out.y * out.z > 0.0:
			by.quad(points[2], points[1], points[0], points[0], uv)
		else:
			by.quad(points[0], points[1], points[2], points[2], uv)
