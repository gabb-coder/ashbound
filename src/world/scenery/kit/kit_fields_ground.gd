class_name KitFieldsGround
extends RefCounted
## Ground that somebody worked: furrows the plough turned and nobody sowed,
## the stubble of the last corn. Flat enough to run over; under a sun this low
## every ridge of it shows. Where carts and feet went the ground's own shader
## shows it (GroundWays).

const MODULES: Dictionary[StringName, Vector3] = {
	&"furrows": Vector3(4.7, 0.16, 2.6), &"stubble": Vector3(5.0, 0.22, 3.6),
}
const RAISED: Array[StringName] = []
## From one ridge to the next, m.
const RIDGE: float = 0.6
## Its earth is darker than the ash that has settled round it, and its straw
## bleached.
const EARTH: Color = Color(0.40, 0.31, 0.25)
const STRAW: Color = Color(0.92, 0.80, 0.60)
## Between the ridges, and at its edges, a patch is under the ground, so that
## it has none.
const SUNK: float = 0.07
const STUBBLE_ROW: float = 0.5
const STUBBLE_STEP: float = 0.27
## Share of the tufts that have been trodden down or blown away.
const STUBBLE_GONE: float = 0.25
## Half as wide as a straw is, m.
const STRAW_HALF: float = 0.007


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"furrows": _furrows(work)
		&"stubble": _stubble(work)


## Ridges along x, broken into clods, that run out into the ground at the
## edges of the patch.
static func _furrows(work: KitWork) -> void:
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size + Vector3(0.1, 0.0, 0.1))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.ROCK)
	by.tint = EARTH
	by.burn = 0.1
	by.ash = work.ash * 0.45
	var half: Vector3 = work.size * 0.5
	var lines: int = maxi(roundi(work.size.z / RIDGE) * 2, 2)
	var steps: int = maxi(roundi(work.size.x / 0.75), 4)
	var rows: Array[PackedVector3Array] = []
	for line: int in lines + 1:
		var row: PackedVector3Array = PackedVector3Array()
		var side: float = float(line) / lines * 2.0 - 1.0
		for step: int in steps + 1:
			var along: float = float(step) / steps * 2.0 - 1.0
			var ends: float = clampf((1.0 - absf(along)) * 5.0, 0.0, 1.0)
			var high: float = by.rng.randf_range(0.5, 1.0) * work.size.y if line % 2 == 1 else -SUNK
			row.append(
				Vector3(
					along * half.x, lerpf(-SUNK, high, ends),
					side * half.z + by.rng.randf_range(-0.05, 0.05)
				)
			)
		rows.append(row)
	by.skin(rows)


## Rows of cut straw a hand high, thinned by feet and wind.
static func _stubble(work: KitWork) -> void:
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size + Vector3(0.16, 0.0, 0.16))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.ash = 0.0
	var half: Vector3 = work.size * 0.5
	var z: float = -half.z + STUBBLE_ROW * 0.5
	while z < half.z:
		var x: float = -half.x + by.rng.randf_range(0.0, STUBBLE_STEP)
		while x < half.x - 0.1:
			if by.rng.randf() > STUBBLE_GONE:
				_tuft(by, Vector3(x, 0.0, z + by.rng.randf_range(-0.05, 0.05)), work.size.y)
			x += STUBBLE_STEP * by.rng.randf_range(0.7, 1.3)
		z += STUBBLE_ROW
	# Blades this thin are lit by the sky over them, whichever way they face.
	by.round_off(Vector3.DOWN * 30.0, Vector3.ONE, 0.9)


## One straw as a single thin blade, seen from both sides.
static func _tuft(by: KitMesh, at: Vector3, most: float) -> void:
	by.tint = STRAW * by.rng.randf_range(0.7, 1.05)
	by.burn = by.rng.randf_range(0.0, 0.18)
	var turn: float = by.rng.randf() * TAU
	var out: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
	var wide: Vector3 = Vector3(-out.z, 0.0, out.x) * STRAW_HALF
	var foot: Vector3 = at + out * by.rng.randf_range(0.0, 0.06) - Vector3.UP * 0.03
	var tip: Vector3 = foot + out * by.rng.randf_range(-0.03, 0.09)
	tip.y = most * by.rng.randf_range(0.35, 0.85)
	# From the middle of a photographed board: at its edge is a black joint.
	var photo: Vector2 = Vector2(KitPhoto.BOARD * 0.5, by.rng.randf())
	by.quad(tip - wide * 0.6, tip + wide * 0.6, foot + wide, foot - wide, photo)
	by.quad(tip + wide * 0.6, tip - wide * 0.6, foot - wide, foot + wide, photo)
