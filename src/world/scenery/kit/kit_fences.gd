class_name KitFences
extends RefCounted
## What keeps stock in or out: gates, hurdles, rails, posts that have lost
## their wire; standing, or down where they fell.

const MODULES: Dictionary[StringName, Vector3] = {
	&"gate": Vector3(3.0, 1.2, 0.09), &"gate_down": Vector3(3.0, 0.12, 1.2),
	&"hurdle": Vector3(1.8, 1.1, 0.06), &"hurdle_down": Vector3(1.8, 0.1, 1.1),
	&"hurdles_leaning": Vector3(1.9, 1.02, 0.6), &"rail_fence": Vector3(5.0, 1.15, 0.16),
	&"rail_fence_down": Vector3(5.0, 0.24, 1.0), &"fence_posts": Vector3(6.0, 1.1, 0.12),
	&"hay_rack": Vector3(1.8, 1.1, 0.8), &"bean_poles": Vector3(3.2, 0.26, 1.4),
}
const RAISED: Array[StringName] = []


static func build(work: KitWork, module: StringName) -> void:
	work.fittings = SceneryMaterials.TIMBER
	var down: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	var half: float = work.size.z * 0.5
	match module:
		&"gate": _gate(work, Transform3D.IDENTITY, work.size.y)
		&"gate_down": _gate(work, Transform3D(down, Vector3(0.0, 0.06, -half)), work.size.z)
		&"hurdle": _hurdle(work, Transform3D.IDENTITY, work.size.y)
		&"hurdle_down": _hurdle(work, Transform3D(down, Vector3(0.0, 0.05, -half)), work.size.z)
		&"hurdles_leaning": _stack(work)
		&"rail_fence": _rails(work, false)
		&"rail_fence_down": _rails(work, true)
		&"fence_posts": _posts(work)
		&"hay_rack": _rack(work)
		&"bean_poles": _bean_poles(work)


## Five bars, a heel, a head and a brace; `frame`: the middle of its foot.
static func _gate(work: KitWork, frame: Transform3D, high: float) -> void:
	var half: float = work.size.x * 0.5
	var burnt: Vector2 = Vector2(work.burn * 0.5, minf(work.burn * 1.5, 1.0))
	work.beam(
		frame * Vector3(-half, -0.0, 0.0), frame * Vector3(-half, high, 0.0), 0.1, 0.09,
		frame.basis.x
	)
	work.beam(
		frame * Vector3(half, 0.05, 0.0), frame * Vector3(half, high - 0.06, 0.0), 0.08, 0.07,
		frame.basis.x, burnt
	)
	var heights: PackedFloat32Array = [0.1, 0.32, 0.54, 0.78, 1.0]
	for index: int in heights.size():
		var is_gone: bool = index > 0 and index < 4 and work.rng.randf() < 0.16
		var y: float = heights[index] * (high - 0.1)
		var to: float = half if not is_gone else half * work.rng.randf_range(-0.4, 0.4)
		work.beam(
			frame * Vector3(-half, y, 0.0), frame * Vector3(to, y, 0.0), 0.09, 0.03, frame.basis.y,
			Vector2(burnt.x, 1.0 if is_gone else burnt.y)
		)
	work.beam(
		frame * Vector3(-half + 0.05, high * 0.1, 0.03),
		frame * Vector3(half * 0.9, high * 0.86, 0.03), 0.09, 0.028, frame.basis.y, burnt, false
	)
	for y: float in [0.12, 0.85]:
		work.iron(
			frame * Vector3(-half - 0.08, high * y, -0.03),
			frame * Vector3(-half + 0.5, high * y, -0.03), 0.05, 0.015, frame.basis.y, false
		)


static func _hurdle(work: KitWork, frame: Transform3D, high: float) -> void:
	var half: float = work.size.x * 0.5
	for side: float in [-1.0, 1.0]:
		work.pole(
			frame * Vector3(side * half * 0.96, 0.0, 0.0),
			frame * Vector3(side * half * 0.96, high, 0.0), 0.034, 0.028, Vector2(-1.0, -1.0), true,
			SceneryMaterials.TIMBER, 5
		)
	for bar: int in 6:
		var y: float = high * (0.12 + bar * 0.155)
		var left: float = half * (0.98 if work.rng.randf() > 0.14 else 0.2)
		work.beam(
			frame * Vector3(-half * 0.98, y, 0.0),
			frame * Vector3(left, y + work.rng.randf_range(-0.02, 0.02), 0.0), 0.055, 0.025,
			frame.basis.y, Vector2(work.burn * 0.6, 1.0 if left < half * 0.5 else work.burn)
		)
	work.beam(
		frame * Vector3(0.0, high * 0.06, 0.022), frame * Vector3(0.0, high * 0.94, 0.022), 0.05,
		0.02, frame.basis.x, Vector2(-1.0, -1.0), false
	)


## A few of them leant together, as they were left at the end of a day.
static func _stack(work: KitWork) -> void:
	for index: int in 4:
		var lean: Basis = Basis(Vector3.RIGHT, -0.2 - index * 0.035)
		_hurdle(
			work,
			Transform3D(
				lean,
				Vector3(work.rng.randf_range(-0.08, 0.08), 0.0, work.size.z * 0.5 - index * 0.09)
			),
			work.size.y
		)


static func _rails(work: KitWork, is_down: bool) -> void:
	var posts: int = maxi(roundi(work.size.x / 2.5) + 1, 2)
	var high: float = work.size.y if not is_down else 1.15
	var spots: Array[Transform3D] = []
	for index: int in posts:
		var x: float = (float(index) / (posts - 1) - 0.5) * (work.size.x - 0.14)
		var lean: Vector3 = Vector3(
			work.rng.randf_range(-0.05, 0.05), 0.0, work.rng.randf_range(-0.09, 0.09)
		)
		var frame: Transform3D = Transform3D(
			Basis.from_euler(Vector3(lean.z, 0.0, lean.x)), Vector3(x, 0.0, 0.0)
		)
		if is_down:
			frame = Transform3D(
				Basis(Vector3.RIGHT, PI * 0.5 - 0.02), Vector3(x, 0.09, -work.size.z * 0.5)
			)
		spots.append(frame)
		var foot: float = 0.0 if is_down else -0.4
		work.pole(
			frame * Vector3(0.0, foot, 0.0),
			frame * Vector3(0.0, high * (1.0 if not is_down else 0.86), 0.0), 0.075, 0.065,
			Vector2(work.burn * 0.2, minf(work.burn * 1.4, 1.0))
		)
	for index: int in posts - 1:
		for rail: int in 3:
			if work.rng.randf() < 0.12:
				continue
			var y: float = high * (0.3 + rail * 0.27)
			var from: Vector3 = spots[index] * Vector3(-0.08, y, 0.07)
			var to: Vector3 = spots[index + 1] * Vector3(0.08, y, 0.07)
			if not is_down and work.rng.randf() < 0.12 and rail > 0:
				# Off its nail at one end, its other on the ground.
				to = Vector3(to.x, 0.05, 0.32)
			work.beam(from, to, 0.1, 0.045, Vector3.UP if not is_down else Vector3.BACK)


## What is left of a stock fence: posts, some leaning, some burnt to a stump.
static func _posts(work: KitWork) -> void:
	var count: int = maxi(roundi(work.size.x / 2.0) + 1, 2)
	for index: int in count:
		var x: float = (float(index) / (count - 1) - 0.5) * (work.size.x - 0.2)
		var tilt: float = 0.07 if work.rng.randf() > 0.15 else 0.4
		var lean: Vector3 = Vector3(
			work.rng.randf_range(-tilt, tilt), 1.0, work.rng.randf_range(-tilt, tilt)
		).normalized()
		var high: float = work.size.y * work.rng.randf_range(0.82, 1.0)
		if work.rng.randf() < 0.14:
			high = 0.26
		work.pole(
			Vector3(x, 0.0, 0.0) - lean * 0.3, Vector3(x, 0.0, 0.0) + lean * high, 0.06, 0.05,
			Vector2(work.burn * 0.3, minf(work.burn * 1.5, 1.0)), true, SceneryMaterials.TIMBER, 5
		)


## A V of bars on two pairs of legs.
static func _rack(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	for x: float in [-0.92, 0.92]:
		for side: float in [-1.0, 1.0]:
			work.beam(
				Vector3(x * half.x, 0.0, -side * half.z * 0.7),
				Vector3(x * half.x, work.size.y, side * half.z), 0.07, 0.07
			)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-half.x, work.size.y - 0.03, side * half.z),
			Vector3(half.x, work.size.y - 0.03, side * half.z), 0.07, 0.05, Vector3.UP
		)
		for bar: int in 8:
			if work.rng.randf() < 0.14:
				continue
			var x: float = ((bar + 0.5) / 8.0 - 0.5) * work.size.x * 0.9
			work.beam(
				Vector3(x, work.size.y * 0.45, side * 0.06),
				Vector3(x, work.size.y - 0.02, side * half.z), 0.03, 0.03
			)
	work.beam(
		Vector3(-half.x * 0.96, work.size.y * 0.44, 0.0),
		Vector3(half.x * 0.96, work.size.y * 0.44, 0.0), 0.08, 0.08, Vector3.UP
	)


## Long thin poles that stood crossed over a row, all down one way.
static func _bean_poles(work: KitWork) -> void:
	for index: int in 11:
		var turn: float = work.rng.randf_range(-0.3, 0.3)
		var way: Vector3 = Vector3(
			cos(turn), work.rng.randf_range(-0.03, 0.05), sin(turn)
		) * work.size.x * work.rng.randf_range(0.3, 0.48)
		var middle: Vector3 = Vector3(
			work.rng.randf_range(-0.2, 0.2), work.rng.randf_range(0.04, 0.14),
			(index / 10.0 - 0.5) * work.size.z * 0.8
		)
		work.pole(
			middle - way, middle + way, 0.016, 0.01, Vector2(work.burn * 0.4, work.burn), false,
			SceneryMaterials.TIMBER, 4
		)
