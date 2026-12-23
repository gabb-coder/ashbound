extends HealthCase
## The host judges a claim by whether its shooter was up when the round was
## fired, not by what the shooter's own peer let it do: a round fired before
## going down still counts, even once the shooter is up again, one fired
## while down or dead does not, and one fired after getting up counts again.
## The same goes for one fired with full hands in the story.

const DUMMY_SCENE: PackedScene = preload("res://src/enemies/target_dummy.tscn")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const DUMMY_DISTANCE: float = 10.0
const BODY: StringName = &"body"
const EYE: Vector3 = Vector3(0.0, 1.6, 0.0)
## How long ago a round fired "just now" was fired, s: long enough to have
## flown.
const SINCE_FIRED: float = 0.05
const SETTLE_TICKS: int = 10
## Ticks after which nothing said before can be a late word any more.
const LONG_TICKS: int = 30
const MEDIC: int = 2

var _damageable: Damageable
var _rejections: Array[HitValidator.Verdict] = []


func before_each() -> void:
	super()
	WorldOrigin.reset()
	Combat.forget_peer(LOCAL)
	_rejections.clear()
	Combat.claim_rejected.connect(_on_claim_rejected)
	var dummy: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(dummy)
	dummy.global_position = Vector3(0.0, 0.0, -DUMMY_DISTANCE)
	_damageable = dummy.get_node("Damageable")
	GameState.set_player_position(LOCAL, Vector3.ZERO)
	await wait_physics_frames(2)


func after_each() -> void:
	Combat.claim_rejected.disconnect(_on_claim_rejected)
	Story._messages.live.forget()
	GameState.world_kind = GameState.WorldKind.FREE
	super()
	WorldOrigin.reset()


func _on_claim_rejected(_peer_id: int, verdict: HitValidator.Verdict) -> void:
	_rejections.append(verdict)


func _rejected() -> Array[String]:
	var names: Array[String] = []
	for verdict: HitValidator.Verdict in _rejections:
		names.append(HitValidator.Verdict.keys()[verdict])
	return names


## Claims a body hit from this peer's own player for a round fired at
## `fire_time`, session s.
func _claim(fire_time: float) -> void:
	var aim_point: Vector3 = _damageable.get_hitboxes(BODY)[0].global_position
	Combat._process_claim(
		LOCAL, _damageable.target_id, BODY, WorldOrigin.to_world(EYE), EYE.direction_to(aim_point),
		fire_time, RIFLE.id,
	)


func test_a_round_fired_before_going_down_still_counts() -> void:
	var fired: float = now() - SINCE_FIRED
	put_down(LOCAL)
	_claim(fired)
	assert_eq(_rejected(), [])
	assert_eq(_damageable.health, _damageable.max_health - RIFLE.damage)


func test_a_round_fired_while_down_or_dead_does_not_count() -> void:
	var bleed_out: float = put_down(LOCAL)
	await wait_physics_frames(SETTLE_TICKS)
	_claim(now() - SINCE_FIRED)
	health.advance(bleed_out)
	assert_eq(health.get_condition(LOCAL), DEAD)
	_claim(now() - SINCE_FIRED)
	assert_eq(_rejected(), ["SHOOTER_DOWN", "SHOOTER_DOWN"])
	assert_eq(_damageable.health, _damageable.max_health)


func test_after_a_respawn_only_rounds_fired_since_count() -> void:
	health.advance(put_down(LOCAL))
	await wait_physics_frames(SETTLE_TICKS)
	var fired_dead: float = now() - SINCE_FIRED
	health.advance(health.get_vitals(LOCAL).timer_ends_at)
	assert_eq(health.get_condition(LOCAL), ALIVE)
	_claim(fired_dead)
	assert_eq(_rejected(), ["SHOOTER_DOWN"], "fired while dead")
	await wait_physics_frames(SETTLE_TICKS)
	_claim(now() - SINCE_FIRED)
	assert_eq(_rejected().size(), 1, "fired since it got up")
	assert_eq(_damageable.health, _damageable.max_health - RIFLE.damage)


func test_a_round_fired_before_going_down_still_counts_once_revived() -> void:
	add_teammate(MEDIC, Vector3.RIGHT)
	var fired: float = now() - SINCE_FIRED
	put_down(LOCAL)
	health._take_revive_request(MEDIC, LOCAL, true)
	health.advance(health.get_vitals(LOCAL).revive_ends_at)
	assert_eq(health.get_condition(LOCAL), ALIVE, "revived before the claim arrives")
	_claim(fired)
	assert_eq(_rejected(), [])
	assert_eq(_damageable.health, _damageable.max_health - RIFLE.damage)


func test_a_round_fired_with_a_lid_in_the_hands_does_not_count() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	var fired_before: float = now() - SINCE_FIRED
	Story.set_carry(&"lid.a", LOCAL, Vector3.ZERO, 0.0)
	_claim(fired_before)
	assert_eq(_rejected(), [], "fired before it was taken")
	await wait_physics_frames(LONG_TICKS)
	_claim(now() - SINCE_FIRED)
	assert_eq(_rejected(), ["HANDS_FULL"])
	Story.set_carry(&"lid.a", 0, Vector3.ZERO, 0.0)
	await wait_physics_frames(SETTLE_TICKS)
	_claim(now() - SINCE_FIRED)
	assert_eq(_rejected(), ["HANDS_FULL"], "put down again")
	assert_eq(_damageable.health, _damageable.max_health - 2.0 * RIFLE.damage)


func test_a_round_fired_while_at_a_hold_does_not_count() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	Story.set_hold(&"pack.vent.two", [LOCAL, MEDIC], now(), now() + 9.0, false)
	await wait_physics_frames(LONG_TICKS)
	_claim(now() - SINCE_FIRED)
	assert_eq(_rejected(), ["HANDS_FULL"])
	Story.set_hold(&"pack.vent.two", [MEDIC], now(), now() + 9.0, false)
	await wait_physics_frames(SETTLE_TICKS)
	_claim(now() - SINCE_FIRED)
	assert_eq(_rejected(), ["HANDS_FULL"], "the other goes on alone")


## As when the drag try-out is chosen with a lid in the hands.
func test_hands_are_free_once_the_story_is_given_up() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	Story.set_carry(&"lid.a", LOCAL, Vector3.ZERO, 0.0)
	await wait_physics_frames(LONG_TICKS)
	Story.forget()
	await wait_physics_frames(SETTLE_TICKS)
	_claim(now() - SINCE_FIRED)
	assert_eq(_rejected(), [])
