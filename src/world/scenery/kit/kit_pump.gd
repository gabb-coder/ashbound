class_name KitPump
extends RefCounted
## A wind pump: its tower, and apart from that the wheel with its vane, so
## that something can turn it.

const MODULES: Dictionary[StringName, Vector3] = {
	&"pump_tower": Vector3(2.5, 8.5, 2.5), &"pump_wheel": Vector3(3.0, 3.0, 0.6),
}
const RAISED: Array[StringName] = [&"pump_wheel"]
const BLADES: int = 14


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"pump_tower": _wind_pump(work)
		&"pump_wheel": _wind_wheel(work)


## Four angle irons drawing together, cross-braced; its wheel is a module of
## its own, so that it can turn.
static func _wind_pump(work: KitWork) -> void:
	var foot: float = work.size.x * 0.5
	var head: float = 0.17
	var high: float = work.size.y
	var bays: int = 4
	for side: int in 4:
		var turn: Basis = Basis(Vector3.UP, side * PI * 0.5)
		work.iron(turn * Vector3(foot, -0.3, foot), turn * Vector3(head, high, head), 0.075, 0.075)
	for bay: int in bays:
		var low: float = float(bay) / bays
		var up: float = float(bay + 1) / bays
		var a: float = lerpf(foot, head, low)
		var b: float = lerpf(foot, head, up)
		for side: int in 4:
			var turn: Basis = Basis(Vector3.UP, side * PI * 0.5)
			if bay > 0:
				work.iron(
					turn * Vector3(-a, low * high, a), turn * Vector3(a, low * high, a), 0.05, 0.05,
					Vector3.UP
				)
			if bay < 3 and not (bay == 1 and side == work.shape % 4):
				work.iron(
					turn * Vector3(-a, low * high + 0.06, a),
					turn * Vector3(b, up * high - 0.06, b), 0.035, 0.05, Vector3.UP
				)
	work.pole(
		Vector3.ZERO, Vector3(0.0, high + 0.3, 0.0), 0.045, 0.04, Vector2(0.2, 0.2), true,
		SceneryMaterials.IRON, 6
	)
	for side: int in 4:
		var turn: Basis = Basis(Vector3.UP, side * PI * 0.5)
		work.dressed(
			turn * Vector3(foot, 0.0, foot), Vector3(0.5, 0.36, 0.5), Basis.IDENTITY, false
		)
	# The little platform one stood on to grease it.
	work.beam(
		Vector3(-0.7, high - 1.45, 0.36), Vector3(0.7, high - 1.45, 0.36), 0.3, 0.04, Vector3.BACK
	)
	work.iron(Vector3(-0.2, 0.9, 0.0), Vector3(0.6, 1.05, 0.0), 0.05, 0.05, Vector3.UP)
	work.iron(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.72, 0.0), 0.2, 0.2)
	work.iron(Vector3(0.0, 0.62, 0.05), Vector3(0.0, 0.52, 0.42), 0.09, 0.09)


## The wheel in the plane of x and y, half its blades gone, and behind it the
## tail that held it to the wind. Its foot is its lowest point.
static func _wind_wheel(work: KitWork) -> void:
	var out: float = work.size.x * 0.5
	var hub: Vector3 = Vector3(0.0, out, 0.0)
	work.pole(
		hub + Vector3(0.0, 0.0, 0.18), hub - Vector3(0.0, 0.0, 0.5), 0.1, 0.08, Vector2(0.2, 0.2),
		true, SceneryMaterials.IRON, 7
	)
	# From afar it is three crossed bars and a tail.
	for bar: int in 3:
		work.plains.append(
			ScenerySolid.make(
				Transform3D(Basis(Vector3.BACK, PI * bar / 3.0), hub), Vector3(out, 0.17, 0.02),
				KitWork.METAL
			)
		)
	work.plains.append(
		ScenerySolid.make(
			Transform3D(Basis.IDENTITY, hub - Vector3(0.0, -0.12, 2.1)), Vector3(0.02, 0.4, 0.6),
			KitWork.METAL
		)
	)
	for spoke: int in 7:
		var way: Vector3 = Vector3(sin(TAU * spoke / 7.0), cos(TAU * spoke / 7.0), 0.0)
		work.iron(hub + way * 0.06, hub + way * out * 0.97, 0.03, 0.04, Vector3.BACK)
	for blade: int in BLADES:
		var from: float = TAU * blade / BLADES
		var to: float = TAU * (blade + 1) / BLADES
		var a: Vector3 = Vector3(sin(from), cos(from), 0.0)
		var b: Vector3 = Vector3(sin(to), cos(to), 0.0)
		for ring: float in [0.5, 0.96]:
			work.iron(
				hub + a * out * ring, hub + b * out * ring, 0.025, 0.035, Vector3.BACK, ring > 0.9
			)
		if work.rng.randf() < 0.42:
			continue
		var way: Vector3 = (a + b).normalized()
		var bent: float = work.rng.randf_range(0.5, 0.8) if work.rng.randf() > 0.2 else 1.3
		var turn: Vector3 = way.cross(Vector3.BACK).rotated(way, bent)
		work.iron(
			hub + way * out * 0.46, hub + way * out * work.rng.randf_range(0.94, 1.0), 0.34, 0.012,
			turn
		)
	work.iron(hub - Vector3(0.0, 0.0, 0.4), hub - Vector3(0.0, -0.1, 2.1), 0.05, 0.05)
	work.iron(hub - Vector3(0.0, -0.1, 1.5), hub - Vector3(0.0, -0.14, 2.7), 0.8, 0.014, Vector3.UP)
