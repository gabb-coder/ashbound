class_name MonsterHeadBuilder
extends RefCounted
## The Ashmaw's head, for MonsterFigureBuilder: a long skull capped in ash
## plate, a hinged jaw, teeth, dull bulging eyes, and the pale sac under it
## all. Metres; the skull rests at its hitbox's centre, the rest in their
## bones' own space.

## The lumps over one eye: middle, from the skull's, and half sizes, m.
const EYE_CRUST: Array[Array] = [
	[Vector3(0.088, 0.062, -0.075), Vector3(0.03, 0.044, 0.062)],
	[Vector3(0.098, 0.038, -0.04), Vector3(0.022, 0.03, 0.04)],
	[Vector3(0.078, 0.05, -0.125), Vector3(0.022, 0.028, 0.036)],
]
const Bone = MonsterBones.Bone
const SKULL_SIDES: int = 18
const JAW_SIDES: int = 10
const SMALL_SIDES: int = 6
const SAC_SIDES: int = 36


## A long wedge of a skull under a cap of plate swept up into a crest, and ears
## like shards of slate.
static func add_skull(tubes: TubeBuilder, head: Vector3) -> void:
	var place: Transform3D = Transform3D(Basis.IDENTITY, head)
	tubes.add_tube([
		TubeBuilder.ring(Vector3(0.0, 0.03, 0.17), 0.05, 0.045, Bone.HEAD),
		TubeBuilder.ring(Vector3(0.0, 0.035, 0.11), 0.115, 0.1, Bone.HEAD),
		TubeBuilder.ring(Vector3(0.0, 0.035, 0.0), 0.13, 0.11, Bone.HEAD),
		TubeBuilder.ring(Vector3(0.0, 0.02, -0.08), 0.1, 0.085, Bone.HEAD),
		TubeBuilder.ring(Vector3(0.0, -0.005, -0.155), 0.068, 0.056, Bone.HEAD),
		TubeBuilder.ring(Vector3(0.0, -0.02, -0.215), 0.052, 0.04, Bone.HEAD),
		TubeBuilder.ring(Vector3(0.0, -0.026, -0.25), 0.028, 0.022, Bone.HEAD),
	], SKULL_SIDES, Vector3.RIGHT, place)
	tubes.add_plate(head + Vector3(0.0, 0.128, -0.01), 0.12, 0.15, 17.0, Bone.HEAD)
	for bone: int in [Bone.EAR_LEFT, Bone.EAR_RIGHT]:
		tubes.add_tube([
			TubeBuilder.ring(Vector3(0.0, -0.02, 0.0), 0.034, 0.014, bone),
			TubeBuilder.ring(Vector3(0.0, 0.04, 0.0), 0.036, 0.012, bone),
			TubeBuilder.ring(Vector3(0.0, 0.1, 0.012), 0.022, 0.008, bone),
			TubeBuilder.ring(Vector3(0.0, 0.145, 0.026), 0.004, 0.003, bone),
		], SMALL_SIDES)


## The lower jaw, from its hinge.
static func add_jaw(tubes: TubeBuilder) -> void:
	tubes.add_tube([
		TubeBuilder.ring(Vector3(0.0, 0.0, 0.03), 0.06, 0.03, Bone.JAW),
		TubeBuilder.ring(Vector3(0.0, -0.012, -0.03), 0.09, 0.036, Bone.JAW),
		TubeBuilder.ring(Vector3(0.0, -0.02, -0.12), 0.07, 0.03, Bone.JAW),
		TubeBuilder.ring(Vector3(0.0, -0.018, -0.2), 0.046, 0.022, Bone.JAW),
		TubeBuilder.ring(Vector3(0.0, -0.012, -0.262), 0.02, 0.012, Bone.JAW),
	], JAW_SIDES)


## Two eyes on the sides of the skull at `head`.
static func add_eyes(tubes: TubeBuilder, head: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		var eye: Vector3 = head + Vector3(side * 0.098, 0.05, -0.08)
		tubes.add_ball(Bone.HEAD, eye, Vector3(0.022, 0.03, 0.045), SMALL_SIDES)


## Lumps of ash plate grown over where the eyes were, on the skull at `head`.
static func add_eye_crust(tubes: TubeBuilder, head: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		for lump: Array in EYE_CRUST:
			var at: Vector3 = lump[0]
			tubes.add_ball(
				Bone.HEAD, head + Vector3(side * at.x, at.y, at.z), lump[1], SMALL_SIDES
			)


## A row down each side of the jaw, and one down the skull to meet it.
static func add_teeth(tubes: TubeBuilder, head: Vector3) -> void:
	for index: int in 5:
		var along: float = -0.11 - 0.03 * index
		var out: float = lerpf(0.068, 0.034, index / 4.0)
		var length: float = 0.045 if index == 3 else 0.026
		for side: float in [-1.0, 1.0]:
			_add_tooth(tubes, Bone.JAW, Vector3(side * out * 0.8, 0.0, along), length)
			var above: Vector3 = head + Vector3(side * out * 0.95, -0.045, along + 0.05)
			_add_tooth(tubes, Bone.HEAD, above, -length)


static func _add_tooth(tubes: TubeBuilder, bone: int, root: Vector3, length: float) -> void:
	tubes.add_tube([
		TubeBuilder.ring(root - Vector3.UP * length * 0.3, 0.007, 0.007, bone),
		TubeBuilder.ring(root + Vector3.UP * length, 0.001, 0.001, bone),
	], SMALL_SIDES)


## The sac: a pleated bag, its hitbox's sphere for a radius of 1, drawn out
## behind and above to where it hangs from the neck.
static func add_throat(tubes: TubeBuilder) -> void:
	var rings: Array[TubeBuilder.Ring] = []
	for row: Vector4 in [
		# Along it, how high its middle, half width, half depth.
		Vector4(-0.98, 0.25, 0.12, 0.12), Vector4(-0.88, 0.16, 0.42, 0.42),
		Vector4(-0.62, 0.05, 0.72, 0.76), Vector4(-0.25, -0.02, 0.9, 0.96),
		Vector4(0.2, -0.02, 0.92, 0.98), Vector4(0.65, 0.05, 0.8, 0.84),
		Vector4(1.1, 0.16, 0.62, 0.62), Vector4(1.6, 0.3, 0.4, 0.38), Vector4(2.0, 0.42, 0.1, 0.1),
	]:
		var middle: Vector3 = Vector3(0.0, row.y, row.x)
		var fold: TubeBuilder.Ring = TubeBuilder.ring(middle, row.z, row.w, Bone.THROAT)
		fold.pleat = 0.035
		rings.append(fold)
	tubes.add_tube(rings, SAC_SIDES)
