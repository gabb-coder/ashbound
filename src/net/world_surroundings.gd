class_name WorldSurroundings
extends MovementSurroundings
## The host's own world, as MovementJudge asks about it. The height of
## streamed ground is worked out (ChunkManager), so it is known everywhere;
## what stands on it is found with physics queries. In a scene without
## streamed ground nothing is known, and no one is judged by it.

## A disc a little narrower than a player is let down from this far above the
## feet, m, to find what the player stands on. Narrower, so that a wall the
## player only leans on is not found.
const DISC_LIFT: float = 0.4
const DISC_RADIUS: float = 0.3
const DISC_THICKNESS: float = 0.05
## Rays go down round the feet this far out, m, just past the player's own
## width: a player climbing over a ledge hangs beside it.
const RING_RADIUS: float = 0.5
const RING_RAYS: int = 8

var _world: World3D
var _monster_query: PhysicsShapeQueryParameters3D
var _disc_query: PhysicsShapeQueryParameters3D
## The physics frame in which the local origin last moved. Until the next one
## queries can find bodies where they were before it, so they are not asked.
var _shifted_in_frame: int = -2


func _init(world: World3D, limits: MovementLimits) -> void:
	_world = world
	var reach: SphereShape3D = SphereShape3D.new()
	reach.radius = limits.monster_reach
	_monster_query = PhysicsShapeQueryParameters3D.new()
	_monster_query.shape = reach
	_monster_query.collision_mask = PhysicsLayers.ENEMY_BODY
	var disc: CylinderShape3D = CylinderShape3D.new()
	disc.radius = DISC_RADIUS
	disc.height = DISC_THICKNESS
	_disc_query = PhysicsShapeQueryParameters3D.new()
	_disc_query.shape = disc
	_disc_query.collision_mask = PhysicsLayers.WORLD
	EventBus.world_origin_shifted.connect(_on_world_origin_shifted)


func is_in_world(at: Vector3) -> bool:
	var ground: ChunkManager = ChunkManager.active
	return ground == null or Vector2(at.x, at.z).length() <= ground.terrain.rim_end


func ground_height(at: Vector3) -> float:
	var ground: ChunkManager = ChunkManager.active
	return ground.ground_height(at) if ground != null else -INF


func is_held_up(at: Vector3, reach: float) -> bool:
	if ChunkManager.active == null or _is_origin_moving():
		return true
	var space: PhysicsDirectSpaceState3D = _world.direct_space_state
	var top: Vector3 = WorldOrigin.to_local(at) + Vector3.UP * DISC_LIFT
	var down: Vector3 = Vector3.DOWN * (DISC_LIFT + reach)
	_disc_query.transform = Transform3D(Basis.IDENTITY, top)
	_disc_query.motion = down
	# The share of the way the disc gets: all of it if it meets nothing.
	if space.cast_motion(_disc_query)[0] < 1.0:
		return true
	for ray: int in RING_RAYS:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * ray / RING_RAYS) * RING_RADIUS
		if not WorldRay.cast(space, top + out, top + out + down).is_empty():
			return true
	return false


func is_near_monster(at: Vector3) -> bool:
	if _is_origin_moving():
		return true
	_monster_query.transform = Transform3D(Basis.IDENTITY, WorldOrigin.to_local(at))
	return not _world.direct_space_state.intersect_shape(_monster_query, 1).is_empty()


func _is_origin_moving() -> bool:
	return Engine.get_physics_frames() - _shifted_in_frame <= 1


func _on_world_origin_shifted(_shift: Vector3) -> void:
	_shifted_in_frame = Engine.get_physics_frames()
