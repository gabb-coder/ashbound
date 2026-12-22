class_name StrikeCase
extends GutTest
## Shared by the tests of the host's bite judgement: a monster standing on a
## floor with the local origin moved off the canonical one, players of the
## real player scene put where the test says, and a StrikeJudge that reads
## made-up trails and pose ages and records the blows it deals instead of
## hurting anyone. The test drives its clock (process(now)).

## Stands in for LagCompensation: the test writes the trails and pose ages.
class FakeLag:
	extends LagCompensation
	var ages: Dictionary[int, float] = {}
	var now: float = 0.0

	func pose_age_for(peer_id: int, _at_time: float) -> float:
		return ages.get(peer_id, 0.0)

	func stamp() -> float:
		return now

## Stands in for PlayerHealth: conditions and protection the test sets, and
## each blow dealt kept as [peer, amount, source, kind].
class FakeHealth:
	extends PlayerHealth
	var conditions: Dictionary[int, PlayerCondition.Kind] = {}
	var shielded: Dictionary[int, bool] = {}
	var blows: Array[Array] = []

	func damage(peer_id: int, amount: float, source_position: Vector3, kind: StringName) -> bool:
		blows.append([peer_id, amount, source_position, kind])
		return true

	func get_condition(peer_id: int) -> PlayerCondition.Kind:
		return conditions.get(peer_id, PlayerCondition.Kind.ALIVE)

	func is_protected(peer_id: int) -> bool:
		return shielded.get(peer_id, false)

const MONSTER_SCENE: PackedScene = preload("res://src/enemies/monster.tscn")
const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const MOVEMENT: PlayerMovementSettings = preload("res://src/player/default_movement_settings.tres")
## Where the monster stands, canonical, facing −Z; the local origin is moved
## off the canonical one, as past 512 m.
const STAND_AT: Vector3 = Vector3(604.0, 0.0, -598.0)
const SHIFTED_ORIGIN: Vector3i = Vector3i(600, 0, -600)
## Its head and the lunge's bite at the contact, canonical.
const HEAD: Vector3 = STAND_AT + Vector3(0.0, 0.85, -1.0)
const BITE: Vector3 = STAND_AT + Vector3(0.0, 0.8, -1.3)
## Feet whose capsule the bite reaches squarely (0.6 m from its centre),
## and feet a sidestep of 1.0 m away from them, which it misses.
const IN_REACH: Vector3 = STAND_AT + Vector3(0.0, 0.0, -1.9)
const SIDESTEP: Vector3 = Vector3(1.0, 0.0, 0.0)
const CLIENT: int = 5
const OTHER_CLIENT: int = 6
## When the jaws close, the host's session clock, s, and how old the poses
## the clients see are.
const CONTACT: float = 100.0
const POSE_AGE: float = 0.2
## How often a client's position arrives, s.
const REPORT_EVERY: float = 0.05
const TRAIL_CAPACITY: int = 64
## Network ids for monsters made here, clear of EnemySync's.
const FIRST_ID: int = 1 << 42

var lag: FakeLag
var health: FakeHealth
var judge: StrikeJudge
var monster: Monster
var lunge: MonsterAttack
var _world: Node3D
var _made: int = 0


func before_each() -> void:
	WorldOrigin.offset = SHIFTED_ORIGIN
	_world = Node3D.new()
	add_child_autofree(_world)
	add_wall(STAND_AT + Vector3.DOWN * 0.5, Vector3(40.0, 1.0, 40.0))
	lag = autofree(FakeLag.new())
	lag.trails = PlayerTrails.new(TRAIL_CAPACITY)
	lag.ages = {CLIENT: POSE_AGE, OTHER_CLIENT: POSE_AGE}
	health = autofree(FakeHealth.new())
	judge = StrikeJudge.new()
	judge.lag_compensation = lag
	judge.player_health = health
	add_child_autofree(judge)
	judge.set_physics_process(false)
	monster = MONSTER_SCENE.instantiate()
	_made += 1
	monster.prepare(FIRST_ID + _made, &"ashmaw", -1, false, Combat.enemies)
	monster.transform = Transform3D(Basis.IDENTITY, WorldOrigin.to_local(STAND_AT))
	_world.add_child(monster)
	lunge = monster.archetype.get_attack(MonsterFixtures.LUNGE)


func after_each() -> void:
	WorldOrigin.reset()


## A box of WORLD geometry `size` big centred on `centre` (canonical).
func add_wall(centre: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = WorldOrigin.to_local(centre)
	_world.add_child(body)


## The player of `peer`, drawn standing on `feet` (canonical) and still: the
## host's own for the host's id, another peer's otherwise.
func add_player(peer: int, feet: Vector3) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(peer)
	player.position = WorldOrigin.to_local(feet)
	_world.add_child(player)
	player.add_to_group(StrikeJudge.PLAYER_GROUP)
	player.set_process(false)
	player.set_physics_process(false)
	return player


## `peer` reports standing on `feet` every REPORT_EVERY from `from` to
## `until` (session s, both included).
func report(peer: int, feet: Vector3, from: float, until: float) -> void:
	var height: float = PlayerStance.height_for(PlayerStance.Kind.STAND, MOVEMENT)
	var count: int = roundi((until - from) / REPORT_EVERY)
	for step: int in count + 1:
		lag.trails.record(peer, from + step * REPORT_EVERY, feet, height)


## The lunge closes on BITE at CONTACT, biting from HEAD.
func bite() -> void:
	judge.queue(monster, lunge, CONTACT, BITE, lunge.bite_radius, HEAD)


## Who has been bitten, by peer, in order.
func bitten() -> Array[int]:
	var peers: Array[int] = []
	for blow: Array in health.blows:
		peers.append(blow[0])
	return peers
