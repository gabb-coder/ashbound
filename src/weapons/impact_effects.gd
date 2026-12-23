class_name ImpactEffects
extends Node
## Shows what a round does to the surface it strikes: the burst, the mark,
## the sound and the push all come from that surface's material. Cosmetic, and the same on
## every peer, since every peer flies every round.

## Marks kept at once; the oldest goes when another is made.
@export var max_decals: int = 48
## How long a mark takes to fade out at the end of its time, s.
@export var decal_fade_seconds: float = 2.0
## How far into the surface a mark reaches, m.
@export var decal_depth: float = 0.08
## A round at or below this share of its muzzle velocity throws the least
## debris and makes the least noise.
@export_range(0.0, 1.0) var weakest_burst: float = 0.35

## Whether marks are Decals, which take on the shape of what they are on, or
## ImpactMarks.
var uses_decals: bool = not ImpactMark.is_needed()

var _decals: Array[Node3D] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## A round of `weapon` moving at `velocity` struck what `hit` describes.
func show_impact(hit: HitscanResult, velocity: Vector3, weapon: WeaponData) -> void:
	var surface: SurfaceMaterial = SurfaceMaterial.at(hit.collider, hit.normal)
	if surface == null:
		return
	var facing: Basis = basis_facing(hit.normal)
	var speed: float = velocity.length()
	var strength: float = clampf(speed / weapon.muzzle_velocity, weakest_burst, 1.0)
	if surface.impact_scene != null:
		var burst: ImpactBurst = surface.impact_scene.instantiate()
		burst.strength = strength
		get_tree().root.add_child(burst)
		burst.global_transform = Transform3D(facing, hit.end_position)
	if surface.decal_texture != null:
		_leave_mark(surface, hit, facing)
	var body: RigidBody3D = hit.collider as RigidBody3D
	if body != null:
		var push: Vector3 = velocity.normalized() * weapon.round_momentum(speed)
		body.apply_impulse(push * surface.impulse_share, hit.end_position - body.global_position)
	var struck_at: Vector3 = WorldOrigin.to_world(hit.end_position)
	EventBus.surface_struck.emit(struck_at, surface.id, speed)
	Sounds.make(surface.impact_sound, struck_at, strength, 0, "a round striking %s" % surface.id)


func get_decal_count() -> int:
	_forget_freed_decals()
	return _decals.size()


## A basis whose Y axis points along `normal`.
static func basis_facing(normal: Vector3) -> Basis:
	var up: Vector3 = normal.normalized()
	var side: Vector3 = up.cross(Vector3.FORWARD)
	if side.is_zero_approx():
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	return Basis(side, up, side.cross(up))


## The mark belongs to what was struck, so it moves and goes with it.
func _leave_mark(surface: SurfaceMaterial, hit: HitscanResult, facing: Basis) -> void:
	_forget_freed_decals()
	while _decals.size() >= max_decals:
		_decals.pop_front().queue_free()
	var decal: Node3D = _make_mark(surface)
	var holder: Node = hit.collider as Node3D
	(holder if holder != null else get_tree().root).add_child(decal)
	decal.global_transform = Transform3D(
		facing.rotated(facing.y, _rng.randf() * TAU), hit.end_position
	)
	_decals.append(decal)
	var fade: Tween = decal.create_tween()
	fade.tween_interval(maxf(surface.decal_seconds - decal_fade_seconds, 0.0))
	var share: NodePath = ^"albedo_mix" if uses_decals else ^"amount"
	fade.tween_property(decal, share, 0.0, decal_fade_seconds)
	fade.tween_callback(decal.queue_free)


func _make_mark(surface: SurfaceMaterial) -> Node3D:
	if not uses_decals:
		return ImpactMark.new(surface.decal_texture, surface.decal_size)
	var decal: Decal = Decal.new()
	decal.texture_albedo = surface.decal_texture
	decal.size = Vector3(surface.decal_size, decal_depth, surface.decal_size)
	return decal


func _forget_freed_decals() -> void:
	var kept: Array[Node3D] = []
	for decal: Node3D in _decals:
		if is_instance_valid(decal) and not decal.is_queued_for_deletion():
			kept.append(decal)
	_decals = kept
