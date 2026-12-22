class_name SightCase
extends GutTest
## Shared by the tests of what a monster perceives on the host (offline
## here): a floor with the local origin moved off the canonical one (as past
## 512 m), monsters with a Brain/Perception of their own, and other peers'
## players on the real player scene, placed, posed and held by the test.
## Players' health is Combat's own, put back after each test.

const MONSTER_SCENE: PackedScene = preload("res://src/enemies/monster.tscn")
const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
## Where monsters stand, canonical, on a floor whose top is there.
const STAND_AT: Vector3 = Vector3(604.0, 0.0, -598.0)
const SHIFTED_ORIGIN: Vector3i = Vector3i(600, 0, -600)
const FLOOR_SIZE: Vector3 = Vector3(120.0, 1.0, 120.0)
const SETTLE_FRAMES: int = 4
## A condition's timer set by a test runs out this far off, s.
const TIMER_FAR_OFF: float = 1000.0
## Network ids for monsters made here, clear of EnemySync's and the other
## monster tests'.
const FIRST_ID: int = 13 << 40
const STAND: PlayerStance.Kind = PlayerStance.Kind.STAND
const CROUCH: PlayerStance.Kind = PlayerStance.Kind.CROUCH
const SPRINT: PlayerStance.Kind = PlayerStance.Kind.SPRINT
const DOWNED: PlayerStance.Kind = PlayerStance.Kind.DOWNED

var _world: Node3D
var _made: int = 0


func before_each() -> void:
	WorldOrigin.offset = SHIFTED_ORIGIN
	Combat.player_health._reset_entries()
	_world = Node3D.new()
	add_child_autofree(_world)
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = PhysicsLayers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = FLOOR_SIZE
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = WorldOrigin.to_local(STAND_AT + Vector3.DOWN * FLOOR_SIZE.y * 0.5)
	_world.add_child(floor_body)


func after_each() -> void:
	Combat.player_health._reset_entries()
	WorldOrigin.reset()


## A monster at `at` (canonical) facing `yaw`, with the scene's
## Brain/Perception. Its brain has no MonsterPacks to think in, so left
## alone it stands. `archetype` replaces the scene's.
func _monster(
	archetype: MonsterArchetype = null, at: Vector3 = STAND_AT, yaw: float = 0.0
) -> Monster:
	var monster: Monster = MONSTER_SCENE.instantiate()
	if archetype != null:
		monster.archetype = archetype
	_made += 1
	monster.prepare(FIRST_ID + _made, &"ashmaw", -1, false, Combat.enemies)
	monster.transform = Transform3D(Basis(Vector3.UP, yaw), WorldOrigin.to_local(at))
	_world.add_child(monster)
	return monster


func _perception(monster: Monster) -> Perception:
	return Perception.of(monster)


## Another peer's player, `peer`, drawn by the test: placed at `at` (its
## feet, canonical), in `stance`, moving at `velocity`, facing `yaw`.
func _player(
	peer: int, at: Vector3, stance: PlayerStance.Kind = STAND,
	velocity: Vector3 = Vector3.ZERO, yaw: float = 0.0
) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(peer)
	_world.add_child(player)
	# The test draws it; its own updates would pose it from nothing.
	player.set_process(false)
	_pose(player, at, stance, velocity, yaw)
	return player


## Draws `player` at `at` (canonical feet) in `stance`, moving at
## `velocity`, facing `yaw`, as the host draws another peer's player.
func _pose(
	player: Player, at: Vector3, stance: PlayerStance.Kind = STAND,
	velocity: Vector3 = Vector3.ZERO, yaw: float = 0.0
) -> void:
	player.global_position = WorldOrigin.to_local(at)
	player.rotation.y = yaw
	var low: bool = stance == CROUCH or stance == DOWNED
	var movement: RemoteMovement = player._remote.movement
	movement.stance.force(stance, 1.0 if low else 0.0)
	movement.state.stance = stance
	movement.state.velocity = velocity


## Where to put feet (canonical) for `perception` to see a player in
## `stance` with its chest `distance` m from the eye and `angle` degrees to
## the left of where the head looks, on the floor.
func _feet_for(
	perception: Perception, distance: float, angle: float, stance: PlayerStance.Kind = STAND
) -> Vector3:
	var eye: Vector3 = WorldOrigin.to_world(perception.head_position())
	var chest_height: float = Awareness.chest_height(stance, perception.settings)
	var rise: float = STAND_AT.y + chest_height - eye.y
	var along: float = sqrt(maxf(distance * distance - rise * rise, 0.0))
	var ahead: Vector3 = perception.sight.look_direction()
	var direction: Vector3 = ahead.rotated(Vector3.UP, deg_to_rad(angle))
	return Vector3(eye.x, STAND_AT.y, eye.z) + direction * along


## Sets player `peer`'s condition, as the host's PlayerHealth holds it,
## with its timer (bleeding out, respawning) far off.
func _set_condition(peer: int, condition: PlayerCondition.Kind) -> void:
	var ends_at: float = NetManager.session_time() + TIMER_FAR_OFF
	Combat.player_health._roster.take_condition(peer, condition, 0.0, ends_at, true)


## Waits a physics frame at a time until `done` returns true, for at most
## `limit` frames; returns how many frames passed (more than `limit` if it
## never did). Each frame is checked as it starts, after the last one's
## physics.
func _frames_until(done: Callable, limit: int) -> int:
	var frames: int = 0
	while not done.call() and frames <= limit:
		await get_tree().physics_frame
		frames += 1
	return frames


func _seconds(frames: int) -> float:
	return float(frames) / Engine.physics_ticks_per_second


func _ticks(seconds: float) -> int:
	return ceili(seconds * Engine.physics_ticks_per_second)


## A wall of the World layer, `size`, centred at `at` (canonical).
func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = WorldOrigin.to_local(at)
	_world.add_child(body)
	return body
