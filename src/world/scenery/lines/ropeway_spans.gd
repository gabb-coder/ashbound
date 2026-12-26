class_name RopewaySpans
extends RefCounted
## What is between two supports of a ropeway: its ropes, up in the air or where
## they came down, and the trays, hanging or fallen.

## So many looks at how high a rope is over the ground.
const LOOKS: int = 7
## A rope on the ground lies in pieces so long, and strays so far, m.
const GROUND_PIECE: float = 7.0
const GROUND_STRAY: float = 0.7
const TRAY_HANGS: float = 2.7
const TRAY_REACH: float = 1.3
## One on the ground lies askew, its stone beside it.
const FALLEN_REACH: float = 1.85
const TRAY_SHIFTS: PackedFloat32Array = [0.0, 0.06, -0.06, 0.12, -0.12]

var burn: float


func _init(how_burnt: float) -> void:
	burn = how_burnt


## The ropes from one support to the next, and what hangs from them.
func hang(line: SceneryLine, a: RopewaySupport, b: RopewaySupport) -> void:
	var across: float = a.ground().distance_to(b.ground())
	var is_long: bool = across > line.rules.span_most * 1.3
	for side: int in 2:
		var luck: float = line.draw.randf()
		var wanted: float = line.draw.randf()
		var shares: Vector2 = Vector2(
			line.draw.randf_range(0.12, 0.46), line.draw.randf_range(0.54, 0.88)
		)
		var main: HangingRope = HangingRope.make(
			a.head(side), b.head(side), HangingRope.sag_over(across, line.rules.sag_of_100),
			line.rules.rope_thick
		)
		var under: Vector3 = Vector3.DOWN * KitLinesTowers.HAUL_UNDER
		var hauls: HangingRope = HangingRope.make(
			main.from + under, main.to + under, main.sag * 1.12, line.rules.haul_thick
		)
		var is_down: bool = is_long or luck < line.rules.parted_share
		if is_down or _lowest(line, hauls) < line.rules.clear_under:
			_let_fall(line, a, b, side)
			if wanted < 0.5:
				put_fallen_tray(line, a.ground().lerp(b.ground(), shares.x))
			continue
		line.ropes.append(main)
		line.ropes.append(hauls)
		for turn: int in 2:
			if wanted < line.rules.trays_a_span * (0.65 if turn == 0 else 0.35):
				_hang_tray(line, main, shares[turn])
	# A way is kept free below: nothing tall grows into the ropes.
	for share: float in [0.2, 0.4, 0.6, 0.8]:
		line.take(a.ground().lerp(b.ground(), share), 1.6)


## How far the rope is over the ground where it is lowest, m.
func _lowest(line: SceneryLine, rope: HangingRope) -> float:
	var least: float = INF
	for look: int in LOOKS:
		var at: Vector3 = rope.at((look + 0.5) / LOOKS)
		least = minf(least, at.y - line.land.height(Vector2(at.x, at.z)))
	return least


func _hang_tray(line: SceneryLine, rope: HangingRope, share: float) -> void:
	for off: float in TRAY_SHIFTS:
		var at: Vector3 = rope.at(share + off)
		var foot: Vector2 = Vector2(at.x, at.z)
		if not line.land.holds(foot, TRAY_REACH):
			continue
		if at.y - TRAY_HANGS - line.land.height(foot) < line.rules.tray_clear:
			return
		if not line.land.allows(foot, TRAY_REACH, at.y - line.land.height(foot), LineLand.SOLID):
			return
		var way: Vector3 = rope.to - rope.from
		line.put(
			&"line_tray",
			Transform3D(SceneryLine.facing(Vector2(way.x, way.z)), at + Vector3.DOWN * TRAY_HANGS),
			Vector3.ONE, line.draw.randi() % 6, burn * 0.6
		)
		return


func put_fallen_tray(line: SceneryLine, at: Vector2) -> void:
	var place: Vector2 = line.land.nearest(at, FALLEN_REACH)
	if line.land.allows(place, FALLEN_REACH, 1.0, LineLand.SOLID):
		var turn: Basis = SceneryLine.facing(Vector2.from_angle(line.draw.randf() * TAU))
		line.put(
			&"line_tray_down", Transform3D(turn, line.land.foot(place)),
			Vector3.ONE, line.draw.randi() % 2, burn, FALLEN_REACH
		)


## A rope that has come down: from either tower to the ground, and along that.
func _let_fall(line: SceneryLine, a: RopewaySupport, b: RopewaySupport, side: int) -> void:
	var way: Vector2 = b.ground() - a.ground()
	var out: float = minf(line.rules.falls_out, way.length() * 0.3)
	way = way.normalized()
	var ends: Array[Vector2] = []
	for end: int in 2:
		var tower: RopewaySupport = a if end == 0 else b
		var head: Vector3 = tower.head(side)
		var foot: Vector2 = Vector2(head.x, head.z) + way * out * (1.0 if end == 0 else -1.0)
		ends.append(foot)
		line.ropes.append(HangingRope.fallen(head, _on_ground(line, foot), line.rules.rope_thick))
	var pieces_of_it: int = ceili(ends[0].distance_to(ends[1]) / GROUND_PIECE)
	var from: Vector2 = ends[0]
	for index: int in pieces_of_it:
		var to: Vector2 = ends[0].lerp(ends[1], float(index + 1) / pieces_of_it)
		if index + 1 < pieces_of_it:
			to += way.orthogonal() * line.draw.randf_range(-GROUND_STRAY, GROUND_STRAY)
		line.ropes.append(HangingRope.make(
			_on_ground(line, from), _on_ground(line, to), 0.0, line.rules.rope_thick
		))
		from = to


func _on_ground(line: SceneryLine, at: Vector2) -> Vector3:
	return line.land.foot(at) + Vector3.UP * (line.rules.rope_thick + 0.05)
