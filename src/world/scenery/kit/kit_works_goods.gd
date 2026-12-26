class_name KitWorksGoods
extends RefCounted
## What the works yard kept its goods in, one thing at a time: barrels, crates
## with and without a lid, coils of rope, sacks. None of it is solid by itself:
## whoever puts them together (KitWorksLoads, KitWorksCovered) says what is.

const STRAW: Color = Color(1.5, 1.32, 0.95)
const ROPE: Color = Color(0.92, 0.82, 0.66)
const SACK: Color = Color(0.37, 0.335, 0.28)
const HOOP: Color = Color(0.3, 0.24, 0.2)
const SIDES: int = 9
## A barrel from its foot up: how high and how wide, as shares; then in over its
## rim, and where its head lies.
const STAVES: PackedVector2Array = [
	Vector2(0.0, 0.86), Vector2(0.3, 0.985), Vector2(0.7, 0.985), Vector2(1.0, 0.86),
]
const RIM: PackedVector2Array = [Vector2(1.0, 0.86), Vector2(1.0, 0.78), Vector2(0.93, 0.76)]
const HEAD_BOARDS: int = 4
const HOOPS: PackedVector2Array = [Vector2(0.2, 0.96), Vector2(0.8, 0.96)]
const BOARD: float = 0.03
## A sack that lies, from its sewn end to its tied one: how far along it, how
## wide and how high, as shares of it; and how many sides it is round.
const SACKED: Array[Vector3] = [
	Vector3(-0.5, 0.86, 0.07), Vector3(-0.45, 0.93, 0.56), Vector3(-0.27, 1.0, 0.95),
	Vector3(0.05, 0.97, 1.0), Vector3(0.29, 0.86, 0.84), Vector3(0.4, 0.24, 0.34),
	Vector3(0.49, 0.38, 0.4), Vector3(0.47, 0.03, 0.05),
]
## The ring that the string is tied round.
const TIED: int = 5
const SACK_SIDES: int = 10
## How square it is across: 2 is round.
const SACK_SQUARE: float = 2.7
## The emptiest sack beside the fullest.
const SACKS_VARY: float = 0.87


## One that stands with its foot at `at`: a board to each stave, its grain up
## it. Its head is drawn only if it is seen.
static func barrel(
	work: KitWork, at: Vector3, high: float, out: float, has_head: bool = true
) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var wood: Color = Color(1.0, 0.95, 0.88) * by.rng.randf_range(0.5, 0.95)
	by.burn = work.burn * by.rng.randf_range(0.0, 0.7)
	var turned: float = by.rng.randf() * TAU
	var rings: Array[PackedVector3Array] = []
	for ring: Vector2 in STAVES:
		rings.append(_ring(at, ring.x * high, ring.y * out, turned))
	var first: int = by.corner_count()
	for side: int in SIDES:
		by.tint = wood * by.rng.randf_range(0.72, 1.1)
		var board: Rect2 = KitPhoto.board(by.rng, TAU * out / SIDES, high)
		for row: int in STAVES.size() - 1:
			# The photo's foot is the stave's.
			by.card(
				rings[row + 1][side + 1], rings[row + 1][side], rings[row][side], rings[row][side + 1],
				Rect2(
					board.position.x, board.position.y + (1.0 - STAVES[row + 1].x) * high,
					board.size.x, (STAVES[row + 1].x - STAVES[row].x) * high
				)
			)
	by.face(first, func(point: Vector3) -> Vector3:
		var way: Vector3 = (point - at) / Vector3(out, high, out) - Vector3(0.0, 0.5, 0.0)
		return Vector3(way.x, way.y * 0.4, way.z).normalized()
	)
	if has_head:
		_head(by, at, high, out, turned, wood)
	by.tint = HOOP * by.rng.randf_range(0.7, 1.3)
	for hoop: Vector2 in HOOPS:
		by.skin([
			_ring(at, (hoop.x - 0.022) * high, out * hoop.y + 0.006, turned),
			_ring(at, (hoop.x + 0.022) * high, out * hoop.y + 0.006, turned),
		])


## The rim, and the boards of the head let in under it.
static func _head(
	by: KitMesh, at: Vector3, high: float, out: float, turned: float, wood: Color
) -> void:
	by.tint = wood * 0.8
	var rim: Array[PackedVector3Array] = []
	for ring: Vector2 in RIM:
		rim.append(_ring(at, ring.x * high, ring.y * out, turned))
	by.skin(rim)
	var middle: Transform3D = Transform3D(
		Basis(Vector3.UP, turned), at + Vector3.UP * RIM[-1].x * high
	)
	var wide: float = RIM[-1].y * out
	for board: int in HEAD_BOARDS:
		var left: float = (float(board) / HEAD_BOARDS * 2.0 - 1.0) * wide
		var right: float = (float(board + 1) / HEAD_BOARDS * 2.0 - 1.0) * wide
		# As long as the circle is there, and never nothing.
		var a: float = sqrt(maxf(wide * wide - left * left, 0.03 * wide * wide))
		var b: float = sqrt(maxf(wide * wide - right * right, 0.03 * wide * wide))
		by.tint = wood * by.rng.randf_range(0.6, 0.85)
		by.card(
			middle * Vector3(left, 0.0, -a), middle * Vector3(right, 0.0, -b),
			middle * Vector3(right, 0.0, b), middle * Vector3(left, 0.0, a),
			KitPhoto.board(by.rng, right - left, wide * 2.0)
		)


static func _ring(at: Vector3, y: float, out: float, turned: float) -> PackedVector3Array:
	var row: PackedVector3Array = PackedVector3Array()
	for corner: int in SIDES + 1:
		var angle: float = turned + TAU * corner / SIDES
		row.append(at + Vector3(cos(angle) * out, y, sin(angle) * out))
	return row


## A box of boards with its battens. Without a lid the straw in it shows, and
## what has been taken out of it does not.
static func crate(
	work: KitWork, at: Vector3, measure: Vector3, yaw: float = 0.0, is_open: bool = false
) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var turn: Basis = Basis(Vector3.UP, yaw)
	var tone: Color = Color.WHITE * by.rng.randf_range(0.55, 1.05)
	by.burn = work.burn * by.rng.randf_range(0.0, 0.7)
	var middle: Vector3 = at + Vector3.UP * measure.y * 0.5
	if is_open:
		for side: float in [-1.0, 1.0]:
			by.tint = tone * by.rng.randf_range(0.7, 0.9)
			by.box(
				middle + turn * Vector3(side * (measure.x - BOARD) * 0.5, 0.0, 0.0),
				Vector3(BOARD, measure.y, measure.z - 0.04), turn, KitMesh.Cut.WORN
			)
			by.box(
				middle + turn * Vector3(0.0, 0.0, side * (measure.z - BOARD) * 0.5),
				Vector3(measure.x - 0.04, measure.y, BOARD), turn, KitMesh.Cut.WORN
			)
		by.tint = STRAW * by.rng.randf_range(0.4, 0.62)
		by.box(
			middle + Vector3.UP * measure.y * 0.16, Vector3(measure.x - 0.08, 0.1, measure.z - 0.08),
			turn, KitMesh.Cut.HEWN
		)
	else:
		by.tint = tone * 0.74
		by.box(middle, measure - Vector3(0.05, 0.02, 0.05), turn, KitMesh.Cut.SHARP)
	by.tint = tone
	for side: float in [-1.0, 1.0]:
		for y: float in [-0.36, 0.36]:
			by.box(
				middle + turn * Vector3(0.0, y * measure.y, side * (measure.z * 0.5 - 0.012)),
				Vector3(measure.x, 0.11, 0.035), turn, KitMesh.Cut.WORN, false,
				KitPhoto.board(by.rng, 0.11, measure.x)
			)
		for x: float in [-0.4, 0.4]:
			by.box(
				middle + turn * Vector3(side * (measure.x * 0.5 - 0.012), 0.0, x * measure.z),
				Vector3(0.035, measure.y - 0.03, 0.1), turn, KitMesh.Cut.WORN
			)


## The lid that came off one: three boards and two ledges, `lean` radians from
## lying flat.
static func lid(work: KitWork, at: Vector3, measure: Vector2, yaw: float, lean: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var turn: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean)
	for index: int in 3:
		by.tint = Color.WHITE * by.rng.randf_range(0.6, 1.0)
		by.box(
			at + turn * Vector3(0.0, 0.0, ((index + 0.5) / 3.0 - 0.5) * measure.y),
			Vector3(measure.x, 0.025, measure.y / 3.0 - 0.015), turn, KitMesh.Cut.WORN, true,
			KitPhoto.board(by.rng, 0.28, measure.x)
		)
	for x: float in [-0.36, 0.36]:
		by.box(
			at + turn * Vector3(x * measure.x, 0.025, 0.0), Vector3(0.09, 0.03, measure.y * 0.94),
			turn, KitMesh.Cut.WORN, true
		)


## Rope laid up in a ring, turn over turn.
static func coil(work: KitWork, at: Vector3, high: float, out: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.burn = 0.0
	var turns: int = maxi(roundi(high / 0.075), 1)
	for turn: int in turns:
		by.tint = ROPE * by.rng.randf_range(0.5, 0.8)
		var path: PackedVector3Array = PackedVector3Array()
		var radii: PackedFloat32Array = PackedFloat32Array()
		var off: Vector2 = Vector2(by.rng.randf_range(-0.02, 0.02), by.rng.randf_range(-0.02, 0.02))
		var wide: float = out * by.rng.randf_range(0.9, 1.0)
		for corner: int in 13:
			var angle: float = TAU * corner / 12.0
			path.append(at + Vector3(
				cos(angle) * wide + off.x, (turn + 0.5) * high / turns, sin(angle) * wide + off.y
			))
			radii.append(0.046)
		by.tube(path, radii, 5)


## A filled sack on its side, one end sewn and one tied, that has settled under
## its own weight. No two are filled alike. Its ends hang `droop` lower than its
## middle, m, where it lies across something.
static func sack(
	work: KitWork, at: Vector3, measure: Vector3, yaw: float, droop: float = 0.0
) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	var worn: float = by.rng.randf_range(-0.05, 0.05)
	by.tint = SACK * Color(1.0 + worn, 1.0, 1.0 - worn) * by.rng.randf_range(0.7, 1.15)
	by.burn = 0.0
	var turn: Basis = Basis(Vector3.UP, yaw)
	measure *= Vector3(
		by.rng.randf_range(SACKS_VARY, 1.0), by.rng.randf_range(0.95, 1.05),
		by.rng.randf_range(SACKS_VARY, 1.0)
	)
	var full: float = by.rng.randf_range(0.0, TAU)
	var bent: float = by.rng.randf_range(-0.09, 0.09)
	var rows: Array[PackedVector3Array] = []
	for ring: int in SACKED.size():
		var part: Vector3 = SACKED[ring]
		var row: PackedVector3Array = PackedVector3Array()
		var low: float = 4.0 * part.x * part.x
		for corner: int in SACK_SIDES + 1:
			var way: Vector2 = Vector2.from_angle(TAU * (corner % SACK_SIDES) / SACK_SIDES)
			var out: float = 0.5 / pow(
				pow(absf(way.x), SACK_SQUARE) + pow(absf(way.y), SACK_SQUARE), 1.0 / SACK_SQUARE
			)
			# What is in it has run together in lumps; the cloth over it is pleated
			# toward the string.
			out *= 0.95 + 0.05 * sin(corner * 1.9 + full + ring * 2.3)
			if ring == TIED + 1:
				out *= 1.0 + 0.3 * (corner % 2)
			# It lies on its flat side, and its neck on whatever that does.
			var up: float = maxf(0.5 * part.z + way.y * out * part.z, 0.0)
			row.append(at + turn * Vector3(
				part.x * measure.x, up * measure.y - droop * low,
				(way.x * out * part.y + bent * low) * measure.z
			))
		rows.append(row)
	var first: int = by.corner_count()
	by.skin(rows)
	by.shade(first, func(point: Vector3) -> float:
		var own: Vector3 = turn.inverse() * (point - at) / measure
		var high: float = own.y + droop * 4.0 * own.x * own.x / measure.y
		var neck: float = smoothstep(0.14, 0.02, absf(own.x - SACKED[TIED].x))
		return lerpf(0.5, 1.05, smoothstep(0.0, 0.6, high)) * (1.0 - 0.5 * neck)
	)
