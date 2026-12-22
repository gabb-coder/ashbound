class_name CombatCase
extends BrainCase
## Shared by the tests of a monster's attacks and staggers on the host
## (offline, baked ground): one monster facing a player it has spotted and
## hunts, close enough to lunge at, with the player's health entry on
## Combat's PlayerHealth. Every blow a player takes, every windup its pack
## counts and every attack token it gives back is noted, with its time.

const PEER: int = 2
## The player stands this far ahead of the monster, m: in lunge range.
const AHEAD: float = 2.6
## How long a test waits for the monster to spot and hunt the player, s.
const SPOT_SECONDS: float = 3.0
const SETTLE: int = 4
## A time on the pose stamp's clock matches another this closely, s.
const EXACT: float = 0.001
## At rest: moving across the ground slower than this, m/s.
const AT_REST: float = 0.05
const WINDUP: int = MonsterStateId.Id.WINDUP
const STRIKE: int = MonsterStateId.Id.STRIKE
const RECOVER: int = MonsterStateId.Id.RECOVER
const STAGGER: int = MonsterStateId.Id.STAGGER
const HUNT: int = MonsterStateId.Id.HUNT
const LUNGE: int = MonsterFixtures.LUNGE

## The player the monster hunts, drawn by the test.
var victim: Player
## Each blow a player took: [peer, amount, source, kind].
var blows: Array[Array] = []
## Each token the pack gave back: [id, peer, at, used].
var released: Array[Array] = []
## Each windup the pack counted on a token: [id, peer, at].
var windups: Array[Array] = []


func before_each() -> void:
	super.before_each()
	victim = null
	blows = []
	released = []
	windups = []
	EventBus.player_hurt.connect(_on_hurt)


func after_each() -> void:
	EventBus.player_hurt.disconnect(_on_hurt)
	super.after_each()


## A monster at STAND_AT facing −Z, hunting PEER, who stands still `ahead`
## m in front of it (turned `side` degrees round it, to the left), facing
## it, ALIVE with full health. Returns it in the first tick it hunts, before
## HUNT has ticked; null if it never got there.
func _engaged(ahead: float = AHEAD, side: float = 0.0) -> Monster:
	var monster: Monster = _brainy()
	if not await _until_baked():
		return null
	await wait_physics_frames(SETTLE)
	var health: PlayerHealth = Combat.player_health
	var full: float = health.settings.max_health
	health._roster.take_condition(PEER, PlayerCondition.Kind.ALIVE, full, 0.0, true)
	var out: Vector3 = (Vector3.FORWARD * ahead).rotated(Vector3.UP, deg_to_rad(side))
	victim = _player(PEER, STAND_AT + out, STAND, Vector3.ZERO, MonsterMotor.yaw_of(-out))
	if not await _until_in(monster, HUNT, SPOT_SECONDS):
		return null
	var coordinator: PackCoordinator = _brain(monster).coordinator
	coordinator.token_released.connect(_on_released)
	coordinator.windup_started.connect(_on_windup)
	return monster


## When `monster` last entered `state`, on the pose stamp's clock; NAN for
## never.
func _started(monster: Monster, state: int) -> float:
	var entry: Array = _last(monster, state)
	return entry[3] if not entry.is_empty() else NAN


## How fast `monster` moves across the ground, m/s.
static func _speed(monster: Monster) -> float:
	return Vector2(monster.velocity.x, monster.velocity.z).length()


func _on_hurt(peer_id: int, amount: float, source: Vector3, kind: StringName) -> void:
	blows.append([peer_id, amount, source, kind])


func _on_released(id: int, peer: int, at: float, used: bool) -> void:
	released.append([id, peer, at, used])


func _on_windup(id: int, peer: int, at: float) -> void:
	windups.append([id, peer, at])
