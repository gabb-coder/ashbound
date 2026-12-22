extends GutTest
## More of a pack's attack tokens, on the pure coordinator: who counts as a
## flanker (outside the quarry's flank_angle cone), and when a member's
## attack_cooldown runs: from the end of an attack that struck, but not from
## a stagger that cut the windup short, so it may wind up again at once.
## The rest is in test_pack_coordinator.gd.

const PEER: int = 7
const TICK: float = 1.0 / 60.0
const START: float = 100.0
## The quarry, canonical, facing −Z (yaw 0).
const QUARRY: Vector3 = Vector3(10.0, 0.0, -20.0)
const WINDUP: int = MonsterStateId.Id.WINDUP
const STRIKE: int = MonsterStateId.Id.STRIKE
const STAGGER: int = MonsterStateId.Id.STAGGER
const HUNT: int = MonsterStateId.Id.HUNT
## How far off the quarry's front two members stand, degrees: one well
## inside the half-cone, one just outside it; and how far from the quarry, m
## (the one in front the nearer).
const FRONTAL_ANGLE: float = 20.0
const FLANKING_ANGLE: float = 40.0
const FRONTAL_DISTANCE: float = 3.0
const FLANKING_DISTANCE: float = 5.0
## A member beside the quarry stands this far off its front, degrees.
const BESIDE: float = 90.0
## Past the windup gap, within the cooldown, s.
const SOON_AFTER: float = 1.0

var _archetype: MonsterArchetype
var _pack: PackCoordinator
var _now: float = START
var _at: Dictionary[int, Vector3] = {}
## [id, peer, at] per windup counted, and [id, peer, at, used] per release.
var _windups: Array[Array] = []
var _releases: Array[Array] = []


func before_each() -> void:
	_archetype = MonsterFixtures.ashmaw()
	_pack = PackCoordinator.new(_archetype)
	_now = START
	_at.clear()
	_windups.clear()
	_releases.clear()
	_pack.windup_started.connect(
		func(id: int, peer: int, at: float) -> void: _windups.append([id, peer, at])
	)
	_pack.token_released.connect(
		func(id: int, peer: int, at: float, used: bool) -> void:
			_releases.append([id, peer, at, used])
	)


func test_flank_angle_sets_who_counts_as_a_flanker() -> void:
	var half: float = _archetype.flank_angle * 0.5
	assert_lt(FRONTAL_ANGLE, half, "the near one stands inside the cone")
	assert_gt(FLANKING_ANGLE, half, "the far one just outside it")
	_place(1, _off_front(FRONTAL_ANGLE, FRONTAL_DISTANCE))
	_place(2, _off_front(FLANKING_ANGLE, FLANKING_DISTANCE))
	for id: int in [1, 2]:
		_pack.request_token(id, PEER, _info(), _now)
	_now += TICK
	_pack.request_token(1, PEER, _info(), _now)
	assert_eq(_pack.token_peer(2), PEER, "the flanker, though farther")
	assert_eq(_pack.token_peer(1), 0, "not the one in its face")


func test_a_stagger_that_cuts_a_windup_short_starts_no_cooldown() -> void:
	_place(1, _off_front(BESIDE, FRONTAL_DISTANCE))
	_wind_up(1)
	var wound_up_at: float = _now
	_now += TICK
	_pack.release_token(1, _now, true)
	_state(1, STAGGER)
	assert_eq(_pack.token_peer(1), 0, "its token went back")
	assert_eq(_releases.size(), 1)
	_now = wound_up_at + SOON_AFTER
	assert_gt(_now - wound_up_at, _archetype.windup_gap, "past the windup gap")
	assert_lt(_now - wound_up_at, _archetype.attack_cooldown, "within the cooldown")
	_state(1, HUNT)
	assert_true(_ask(1), "granted again: it never struck")
	_state(1, WINDUP)
	assert_eq(_windups.size(), 2, "and it winds up again")


func test_a_stagger_after_the_strike_starts_the_cooldown() -> void:
	_place(1, _off_front(BESIDE, FRONTAL_DISTANCE))
	_wind_up(1)
	_now += TICK
	_state(1, STRIKE)
	_now += TICK
	_pack.release_token(1, _now, true)
	_state(1, STAGGER)
	assert_eq(_pack.token_peer(1), 0, "its token went back")
	_now += SOON_AFTER
	_state(1, HUNT)
	assert_false(_ask(1), "it struck: the cooldown runs")


func test_an_attack_that_struck_starts_the_cooldown() -> void:
	_place(1, _off_front(BESIDE, FRONTAL_DISTANCE))
	_wind_up(1)
	_now += TICK
	_state(1, STRIKE)
	_now += TICK
	_pack.release_token(1, _now)
	_now += SOON_AFTER
	_state(1, HUNT)
	assert_false(_ask(1), "within its cooldown")


## A point `distance` m from the quarry, `degrees` off its front (−Z),
## round to its right.
func _off_front(degrees: float, distance: float) -> Vector3:
	return (Vector3.FORWARD * distance).rotated(Vector3.UP, -deg_to_rad(degrees))


## Member `id` hunting PEER from `offset` off the quarry.
func _place(id: int, offset: Vector3) -> void:
	_at[id] = QUARRY + offset
	_pack.update_member(id, _at[id], 0.0, HUNT, _now)
	_pack.join_engagement(id, PEER)


func _state(id: int, state: int) -> void:
	_pack.update_member(id, _at[id], 0.0, state, _now)


func _info() -> Dictionary:
	return {
		PackCoordinator.POSITION: QUARRY, PackCoordinator.YAW: 0.0,
		PackCoordinator.VELOCITY: Vector3.ZERO, PackCoordinator.TIME: _now,
		PackCoordinator.ALIVE: true, PackCoordinator.PROTECTED: false,
		PackCoordinator.SIGHT: true,
	}


## `id` asks now and a tick on; whether it then holds the token.
func _ask(id: int) -> bool:
	_pack.request_token(id, PEER, _info(), _now)
	_now += TICK
	return _pack.request_token(id, PEER, _info(), _now)


func _wind_up(id: int) -> void:
	assert_true(_ask(id), "member %d gets its token" % id)
	_state(id, WINDUP)
