class_name MonsterFigureBuilder
extends RefCounted
## Builds the Ashmaw's body: one skinned mesh over MonsterBones, with a
## surface for each thing it is covered in (hide, ash plates, throat sac,
## claws and teeth, eyes), so a monster costs five draws. A deep chest
## and lean hindquarters like a hyena's, a sloping back under overlapping
## plates of ash, a long skull, and a pale sac
## under the jaw.
##
## The numbers here are the shape itself, as a modelled mesh's vertices
## would be: metres, in the root's space for the spine and in each bone's
## own for the rest, with limbs hanging down their -Y.

const Bone = MonsterBones.Bone
const Part = MonsterBones.Part
const BODY_SIDES: int = 18
const LIMB_SIDES: int = 10
const SMALL_SIDES: int = 6
## The legs' thickness, upper part, lower part and foot: how far down the
## part (a share of its length), half width and half depth, m.
const FORE_PROFILE: Array[Array] = [
	[
		Vector3(-0.42, 0.02, 0.05), Vector3(-0.3, 0.05, 0.1), Vector3(0.0, 0.08, 0.135),
		Vector3(0.35, 0.082, 0.125), Vector3(0.7, 0.06, 0.085), Vector3(0.9, 0.05, 0.066),
	],
	[
		Vector3(0.0, 0.05, 0.066), Vector3(0.15, 0.052, 0.064),
		Vector3(0.5, 0.042, 0.05), Vector3(0.88, 0.035, 0.038),
	],
	[Vector3(0.0, 0.038, 0.04), Vector3(0.45, 0.036, 0.036), Vector3(0.85, 0.042, 0.04)],
]
const HIND_PROFILE: Array[Array] = [
	[
		Vector3(-0.45, 0.02, 0.06), Vector3(-0.3, 0.05, 0.12), Vector3(0.0, 0.08, 0.165),
		Vector3(0.4, 0.082, 0.15), Vector3(0.75, 0.062, 0.1), Vector3(0.92, 0.052, 0.075),
	],
	[
		Vector3(0.0, 0.05, 0.072), Vector3(0.2, 0.052, 0.07),
		Vector3(0.55, 0.038, 0.048), Vector3(0.88, 0.026, 0.034),
	],
	[
		Vector3(0.0, 0.028, 0.042), Vector3(0.2, 0.027, 0.034),
		Vector3(0.6, 0.027, 0.03), Vector3(0.88, 0.036, 0.034),
	],
]
## Drawn this far beyond the body's own box in any pose, m, so it is never
## culled in the middle of a leap.
const BOUNDS: AABB = AABB(Vector3(-1.4, -1.0, -2.0), Vector3(2.8, 3.0, 4.0))


## The body for a monster whose hitboxes rest as `pose` has them, covered in
## `settings`' materials, drawn on `skeleton` (MonsterBones.make_skeleton).
static func make_body(
	pose: MonsterPoseSettings, settings: MonsterFigureSettings
) -> MeshInstance3D:
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh_for(pose, settings)
	body.custom_aabb = BOUNDS
	body.visibility_range_end = settings.visibility_range_end
	body.visibility_range_end_margin = settings.visibility_fade_margin
	body.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return body


## The one mesh every such body shares, built the first time it is asked for:
## tens of milliseconds, so ask while the level loads.
static func mesh_for(pose: MonsterPoseSettings, settings: MonsterFigureSettings) -> ArrayMesh:
	if not settings.built.has(pose):
		settings.built[pose] = _build(pose, settings)
	return settings.built[pose]


static func _build(pose: MonsterPoseSettings, settings: MonsterFigureSettings) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var hide: TubeBuilder = TubeBuilder.new()
	_add_trunk(hide, pose)
	for leg: int in MonsterGait.LEGS:
		_add_leg(hide, leg)
	MonsterHeadBuilder.add_jaw(hide)
	hide.commit(mesh, settings.hide_material)
	var plates: TubeBuilder = TubeBuilder.new()
	_add_plates(plates, pose)
	MonsterHeadBuilder.add_skull(plates, pose.head_centre)
	plates.commit(mesh, settings.plate_material)
	var throat: TubeBuilder = TubeBuilder.new()
	MonsterHeadBuilder.add_throat(throat)
	throat.commit(mesh, settings.throat_material)
	var claws: TubeBuilder = TubeBuilder.new()
	_add_claws(claws)
	MonsterHeadBuilder.add_teeth(claws, pose.head_centre)
	claws.commit(mesh, settings.claw_material)
	var eyes: TubeBuilder = TubeBuilder.new()
	if settings.eyes_crusted:
		MonsterHeadBuilder.add_eye_crust(eyes, pose.head_centre)
	else:
		MonsterHeadBuilder.add_eyes(eyes, pose.head_centre)
	eyes.commit(mesh, settings.plate_material if settings.eyes_crusted else settings.eye_material)
	return mesh


## Tail to skull in one skin, each ring shared by the bones either side.
static func _add_trunk(tubes: TubeBuilder, pose: MonsterPoseSettings) -> void:
	var haunch: Vector3 = pose.haunch_centre
	var belly: Vector3 = pose.belly_centre
	var chest: Vector3 = pose.chest_centre
	var neck: Vector3 = MonsterBones.neck_between(chest, pose.head_centre)
	var tail: Vector3 = haunch + MonsterBones.TAIL_ROOT
	var tip: Vector3 = tail + Vector3(0.0, 0.0, MonsterBones.TAIL_LENGTH)
	var rings: Array[TubeBuilder.Ring] = [
		TubeBuilder.ring(tip + Vector3(0.0, 0.0, 0.2), 0.008, 0.008, Bone.TAIL_TIP),
		TubeBuilder.ring(tip + Vector3(0.0, 0.0, 0.1), 0.022, 0.024, Bone.TAIL_TIP),
		TubeBuilder.ring(tip, 0.034, 0.038, Bone.TAIL, Bone.TAIL_TIP, 0.5),
		TubeBuilder.ring(tail + Vector3(0.0, 0.0, 0.1), 0.044, 0.05, Bone.TAIL),
		TubeBuilder.ring(tail, 0.07, 0.08, Bone.HAUNCH, Bone.TAIL, 0.5),
		TubeBuilder.ring(haunch + Vector3(0.0, 0.04, 0.27), 0.14, 0.16, Bone.HAUNCH),
		TubeBuilder.ring(haunch + Vector3(0.0, 0.0, 0.13), 0.19, 0.225, Bone.HAUNCH),
		TubeBuilder.ring(haunch + Vector3(0.0, 0.0, -0.05), 0.19, 0.225, Bone.HAUNCH),
		TubeBuilder.ring(haunch + Vector3(0.0, 0.03, -0.22), 0.165, 0.185, Bone.HAUNCH, Bone.BELLY, 0.45),
		TubeBuilder.ring(belly + Vector3(0.0, 0.05, 0.04), 0.175, 0.195, Bone.BELLY),
		TubeBuilder.ring(belly + Vector3(0.0, 0.04, -0.15), 0.21, 0.24, Bone.BELLY, Bone.CHEST, 0.4),
		TubeBuilder.ring(chest + Vector3(0.0, -0.03, 0.22), 0.245, 0.285, Bone.CHEST, Bone.BELLY, 0.2),
		TubeBuilder.ring(chest + Vector3(0.0, -0.01, 0.05), 0.265, 0.315, Bone.CHEST),
		TubeBuilder.ring(chest + Vector3(0.0, 0.0, -0.1), 0.255, 0.3, Bone.CHEST),
		TubeBuilder.ring(chest + Vector3(0.0, 0.03, -0.23), 0.2, 0.245, Bone.CHEST, Bone.NECK, 0.35),
		TubeBuilder.ring(neck + Vector3(0.0, 0.0, 0.03), 0.145, 0.185, Bone.NECK),
		TubeBuilder.ring(neck + Vector3(0.0, 0.02, -0.12), 0.125, 0.15, Bone.NECK, Bone.HEAD, 0.55),
		TubeBuilder.ring(pose.head_centre + Vector3(0.0, 0.0, 0.06), 0.1, 0.105, Bone.HEAD),
	]
	tubes.add_tube(rings, BODY_SIDES)


## Seven plates from the brow of the neck to the rump, each lying over the
## one behind it, widest over the shoulders.
static func _add_plates(tubes: TubeBuilder, pose: MonsterPoseSettings) -> void:
	var chest: Vector3 = pose.chest_centre
	var belly: Vector3 = pose.belly_centre
	var haunch: Vector3 = pose.haunch_centre
	tubes.add_plate(haunch + Vector3(0.0, 0.215, 0.1), 0.13, 0.15, 6.0, Bone.HAUNCH)
	tubes.add_plate(haunch + Vector3(0.0, 0.22, -0.09), 0.14, 0.15, 6.0, Bone.HAUNCH)
	tubes.add_plate(belly + Vector3(0.0, 0.235, 0.14), 0.14, 0.15, 4.0, Bone.BELLY)
	tubes.add_plate(belly + Vector3(0.0, 0.265, -0.06), 0.16, 0.16, 8.0, Bone.BELLY)
	tubes.add_plate(chest + Vector3(0.0, 0.265, 0.23), 0.19, 0.16, 6.0, Bone.CHEST)
	tubes.add_plate(chest + Vector3(0.0, 0.305, 0.05), 0.21, 0.18, 4.0, Bone.CHEST)
	tubes.add_plate(chest + Vector3(0.0, 0.275, -0.15), 0.18, 0.17, -12.0, Bone.CHEST)


## A leg in one skin, hung straight down from the origin as its bones rest,
## and its paw. Each row is how far down a part it is (in lengths of the part),
## and its half width and half depth there.
static func _add_leg(tubes: TubeBuilder, leg: int) -> void:
	var profile: Array[Array] = FORE_PROFILE if MonsterBones.is_fore(leg) else HIND_PROFILE
	var lengths: Vector3 = MonsterBones.leg_lengths(leg)
	var rings: Array[TubeBuilder.Ring] = []
	var top: float = 0.0
	for part: int in Part.PAW:
		var bone: int = MonsterBones.leg_bone(leg, part)
		for row: Vector3 in profile[part]:
			var at: Vector3 = Vector3.DOWN * (top + row.x * lengths[part])
			# A joint's own ring, and those close to it, bend with both parts.
			var above: float = clampf(0.5 - row.x * 3.0, 0.0, 0.5) if part > 0 else 0.0
			var below: float = clampf(0.5 - (1.0 - row.x) * 3.0, 0.0, 0.5)
			if below > 0.0:
				rings.append(TubeBuilder.ring(at, row.y, row.z, bone, bone + 1, below))
			else:
				rings.append(TubeBuilder.ring(at, row.y, row.z, bone, bone - 1 if part > 0 else -1, above))
		top += lengths[part]
	tubes.add_tube(rings, LIMB_SIDES)
	var paw: int = MonsterBones.leg_bone(leg, Part.PAW)
	tubes.add_tube([
		TubeBuilder.ring(Vector3(0.0, 0.035, 0.05), 0.025, 0.02, paw),
		TubeBuilder.ring(Vector3(0.0, 0.036, 0.02), 0.048, 0.034, paw),
		TubeBuilder.ring(Vector3(0.0, 0.03, -0.05), 0.06, 0.03, paw),
		TubeBuilder.ring(Vector3(0.0, 0.022, -0.1), 0.05, 0.022, paw),
		TubeBuilder.ring(Vector3(0.0, 0.016, -0.125), 0.03, 0.012, paw),
	], LIMB_SIDES, Vector3.RIGHT, _paw_rest(leg))


static func _add_claws(tubes: TubeBuilder) -> void:
	for leg: int in MonsterGait.LEGS:
		var paw: int = MonsterBones.leg_bone(leg, Part.PAW)
		for x: float in [-0.036, -0.013, 0.013, 0.036]:
			var root: Vector3 = Vector3(x, 0.024, -0.105 + absf(x) * 0.5)
			tubes.add_tube([
				TubeBuilder.ring(root + Vector3(0.0, 0.0, 0.02), 0.009, 0.01, paw),
				TubeBuilder.ring(root + Vector3(0.0, 0.004, -0.025), 0.007, 0.008, paw),
				TubeBuilder.ring(root + Vector3(0.0, -0.018, -0.058), 0.0015, 0.002, paw),
			], SMALL_SIDES, Vector3.RIGHT, _paw_rest(leg))


## Where `leg`'s paw rests: at the end of the straight leg.
static func _paw_rest(leg: int) -> Transform3D:
	var lengths: Vector3 = MonsterBones.leg_lengths(leg)
	return Transform3D(Basis.IDENTITY, Vector3.DOWN * (lengths.x + lengths.y + lengths.z))
