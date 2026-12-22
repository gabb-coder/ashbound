extends GutTest
## A pack's attack tokens, howls and forgetting a player, on the pure
## coordinator: no scene, times passed in. Its slots and spacing are in
## test_pack_slots.gd.

const PEER: int = 7
const OTHER_PEER: int = 8
const TICK: float = 1.0 / 60.0
const START: float = 100.0
## The quarry, canonical, facing −Z (yaw 0).
const QUARRY: Vector3 = Vector3(10.0, 0.0, -20.0)
const WINDUP: int = MonsterStateId.Id.WINDUP
const STRIKE: int = MonsterStateId.Id.STRIKE
const RECOVER: int = MonsterStateId.Id.RECOVER
const HUNT: int = MonsterStateId.Id.HUNT
const TOLERANCE: float = 0.0001

var _archetype: MonsterArchetype
var _pack: PackCoordinator
var _now: float = START
var _at: Dictionary[int, Vector3] = {}
## [id, peer, at] per grant, and [id, peer, at, used] per release.
var _grants: Array[Array] = []
var _releases: Array[Array] = []


func before_each() -> void:
	_archetype = MonsterFixtures.ashmaw()
	_pack = PackCoordinator.new(_archetype)
	_now = START
	_at.clear()
	_grants.clear()
	_releases.clear()
	_pack.token_granted.connect(
		func(id: int, peer: int, at: float) -> void: _grants.append([id, peer, at])
	)
	_pack.token_released.connect(
		func(id: int, peer: int, at: float, used: bool) -> void:
			_releases.append([id, peer, at, used])
	)


## Member `id` hunting `peer` from `offset` off the quarry.
func _place(id: int, offset: Vector3, peer: int = PEER) -> void:
	_at[id] = QUARRY + offset
	_pack.update_member(id, _at[id], 0.0, HUNT, _now)
	_pack.join_engagement(id, peer)


func _state(id: int, state: int) -> void:
	_pack.update_member(id, _at[id], 0.0, state, _now)


func _info(alive: bool = true, shielded: bool = false, sight: bool = true) -> Dictionary:
	return {
		PackCoordinator.POSITION: QUARRY, PackCoordinator.YAW: 0.0,
		PackCoordinator.VELOCITY: Vector3.ZERO, PackCoordinator.TIME: _now,
		PackCoordinator.ALIVE: alive, PackCoordinator.PROTECTED: shielded,
		PackCoordinator.SIGHT: sight,
	}


## `id` asks now (with `info`, else an open quarry in sight); a tick on,
## whether it holds the token.
func _ask(id: int, peer: int = PEER, info: Dictionary = {}) -> bool:
	if info.is_empty():
		info = _info()
	_pack.request_token(id, peer, info, _now)
	_now += TICK
	return _pack.request_token(id, peer, info, _now)


## Has member `id` take a token and start its windup now.
func _wind_up(id: int, peer: int = PEER) -> void:
	assert_true(_ask(id, peer), "member %d gets its token" % id)
	_state(id, WINDUP)



func test_asks_in_one_tick_are_settled_at_the_next() -> void:
	_place(1, Vector3(0.0, 0.0, -4.0))
	assert_false(_pack.request_token(1, PEER, _info(), _now), "none in the asking tick")
	_now += TICK
	assert_true(_pack.request_token(1, PEER, _info(), _now))
	assert_eq(_pack.token_peer(1), PEER)
	assert_eq(_grants, [[1, PEER, _now]])


func test_flankers_come_first_then_the_nearest() -> void:
	_place(1, Vector3(0.0, 0.0, -3.0))  # in front, nearest
	_place(2, Vector3(-7.0, 0.0, 0.0))  # flanking on the left
	_place(3, Vector3(5.0, 0.0, 2.0))  # flanking, behind on the right, nearer
	for id: int in [1, 2, 3]:
		_pack.request_token(id, PEER, _info(), _now)
	_now += TICK
	_pack.request_token(1, PEER, _info(), _now)
	assert_eq(_pack.token_peer(3), PEER, "the nearer flanker first")
	assert_eq(_pack.token_peer(2), 0)
	assert_eq(_pack.token_peer(1), 0, "not the frontal one, however near")


func test_among_frontal_members_the_nearest_goes_first() -> void:
	_place(1, Vector3(1.0, 0.0, -6.0))
	_place(2, Vector3(-0.5, 0.0, -3.0))
	_pack.request_token(1, PEER, _info(), _now)
	_pack.request_token(2, PEER, _info(), _now)
	_now += TICK
	_pack.request_token(1, PEER, _info(), _now)
	assert_eq([_pack.token_peer(1), _pack.token_peer(2)], [0, PEER])


func test_windups_on_one_quarry_start_the_gap_apart() -> void:
	_place(1, Vector3(-6.0, 0.0, 0.0))
	_place(2, Vector3(6.0, 0.0, 0.0))
	_wind_up(1)
	var first_windup: float = _now
	var granted_at: float = NAN
	for _tick: int in 60:
		_now += TICK
		if _pack.request_token(2, PEER, _info(), _now):
			granted_at = _now
			break
	var gap: float = _archetype.windup_gap
	assert_between(granted_at - first_windup, gap, gap + 2.0 * TICK)


func test_no_second_token_while_one_on_the_quarry_waits_for_its_windup() -> void:
	_place(1, Vector3(-6.0, 0.0, 0.0))
	_place(2, Vector3(6.0, 0.0, 0.0))
	assert_true(_ask(1))
	_now += 1.5
	assert_false(_ask(2), "member 1 has not wound up yet")


func test_no_more_than_two_hold_tokens_on_one_quarry() -> void:
	for id: int in [1, 2, 3]:
		_place(id, MonsterMotor.forward_of(id * 2.0) * 5.0)
	_wind_up(1)
	_now += _archetype.windup_gap
	_wind_up(2)
	_state(1, STRIKE)
	_now += _archetype.windup_gap
	assert_false(_ask(3), "two hold tokens: one striking, one winding up")
	_state(1, RECOVER)
	assert_true(_ask(3), "member 1's token came back as it recovered")


func test_no_more_than_two_wind_up_across_the_pack() -> void:
	_place(1, Vector3(-6.0, 0.0, 0.0))
	_place(2, Vector3(6.0, 0.0, 0.0), OTHER_PEER)
	_place(3, Vector3(0.0, 0.0, 6.0))
	_wind_up(1)
	_wind_up(2, OTHER_PEER)
	_now += _archetype.windup_gap
	assert_false(_ask(3), "two windups going")
	_state(2, STRIKE)
	assert_true(_ask(3))


func test_a_token_still_to_be_used_counts_as_a_windup() -> void:
	_place(1, Vector3(-6.0, 0.0, 0.0))
	_place(2, Vector3(6.0, 0.0, 0.0), OTHER_PEER)
	_place(3, Vector3(0.0, 0.0, 6.0), OTHER_PEER)
	assert_true(_ask(1))
	_wind_up(2, OTHER_PEER)
	_now += _archetype.windup_gap
	assert_false(_ask(3, OTHER_PEER), "member 1 may wind up at any moment")


func test_a_member_waits_its_cooldown_after_an_attack() -> void:
	_place(1, Vector3(-6.0, 0.0, 0.0))
	_wind_up(1)
	_now += 1.0
	_state(1, STRIKE)
	_now += 0.45
	_pack.release_token(1, _now)
	var ended: float = _now
	assert_eq(_releases.back(), [1, PEER, ended, true])
	_state(1, HUNT)
	var granted_at: float = NAN
	while _now < ended + 2.0 * _archetype.attack_cooldown and is_nan(granted_at):
		_now += TICK
		if _pack.request_token(1, PEER, _info(), _now):
			granted_at = _now
	var cooldown: float = _archetype.attack_cooldown
	assert_between(granted_at - ended, cooldown, cooldown + 2.0 * TICK)


func test_an_unused_token_lapses_at_the_timeout_without_a_cooldown() -> void:
	_place(1, Vector3(-6.0, 0.0, 0.0))
	assert_true(_ask(1))
	var granted_at: float = _now
	_now = granted_at + _archetype.token_timeout - TICK
	_state(1, HUNT)
	assert_eq(_pack.token_peer(1), PEER)
	_now = granted_at + _archetype.token_timeout + TOLERANCE
	_state(1, HUNT)
	assert_eq(_pack.token_peer(1), 0)
	assert_eq(_releases, [[1, PEER, _now, false]])
	assert_true(_ask(1), "a lapsed token starts no cooldown")


func test_no_token_on_a_quarry_that_is_down_protected_unseen_or_far() -> void:
	_place(1, Vector3(-6.0, 0.0, 0.0))
	assert_false(_ask(1, PEER, _info(false)), "not ALIVE")
	assert_false(_ask(1, PEER, _info(true, true)), "protected")
	assert_false(_ask(1, PEER, _info(true, false, false)), "out of sight")
	_place(1, Vector3(-_archetype.token_max_distance - 0.1, 0.0, 0.0))
	assert_false(_ask(1), "too far")
	assert_false(_ask(2), "not in the pack")
	_place(1, Vector3(-6.0, 0.0, 0.0))
	assert_false(_ask(1, OTHER_PEER), "not hunting that player")
	assert_eq(_grants, [] as Array[Array], "none was granted only to be taken back")
	assert_true(_ask(1))


func test_an_unused_token_is_taken_back_when_its_quarry_closes() -> void:
	_place(1, Vector3(-6.0, 0.0, 0.0))
	assert_true(_ask(1))
	assert_false(_pack.request_token(1, PEER, _info(false), _now), "its quarry went down")
	assert_eq(_releases, [[1, PEER, _now, false]])
	assert_true(_ask(1))
	_place(1, Vector3(-_archetype.token_max_distance - 0.5, 0.0, 0.0))
	assert_false(_pack.request_token(1, PEER, _info(), _now), "it fell too far behind")


func test_the_pack_howls_at_most_once_per_cooldown() -> void:
	assert_true(_pack.may_howl(_now))
	_pack.note_howl(_now)
	assert_false(_pack.may_howl(_now + _archetype.howl_cooldown - TICK))
	assert_true(_pack.may_howl(_now + _archetype.howl_cooldown))


func test_forgetting_a_player_drops_their_hunt_and_tokens() -> void:
	_place(1, Vector3(-6.0, 0.0, 0.0))
	_place(2, Vector3(6.0, 0.0, 0.0), OTHER_PEER)
	_wind_up(1)
	var wound_up_at: float = _now
	_wind_up(2, OTHER_PEER)
	_state(2, STRIKE)
	assert_true(_pack.slot_index_for(1, PEER, _info(), _now) >= 0)
	_pack.forget_peer(PEER)
	assert_eq(_pack.token_peer(1), 0)
	assert_eq(_pack.slot_index_for(1, PEER, _info(), _now), -1)
	assert_eq(_releases, [[1, PEER, wound_up_at, true]], "as of its last word")
	assert_eq(_pack.token_peer(2), OTHER_PEER, "another player's hunt goes on")
	_state(1, HUNT)
	_place(3, Vector3(0.0, 0.0, 6.0))
	assert_true(_ask(3), "no windup gap is remembered for a player who left")
