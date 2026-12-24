extends EnemySyncCase
## A client's copy of a host monster across a real ENet connection: hidden,
## and nothing strikes it, until it is first drawn; drawn where the host's
## snapshots put it, with its hitboxes where MonsterPose has them at the
## view; each state entered once the view reaches its start, a late one at
## once and that much into it; a corpse never collides; and its canonical
## place kept when the local origin moves.

const COPIES_PORT: int = 47802
## The host's head yaw, sent with each snapshot, radians.
const HEAD_YAW: float = 0.35
## Long enough for the client's clock, its view delay and a first pose, ticks.
const DRAW_TICKS: int = 150
## Long enough for a state started a little ahead of the view, ticks.
const STATE_TICKS: int = 60
## How far ahead of the client's view a state starts, and how far behind a
## late one does, s.
const AHEAD: float = 0.3
const LATE: float = 0.4
const SHIFT: Vector3i = Vector3i(600, 0, -600)
const NEARBY: float = 0.001

var _entered: Array[Dictionary] = []


func _port() -> int:
	return COPIES_PORT


## A copy of COPY_ID with `health`, in `state` since `started_at`, that the
## host draws from snapshots at MOVER_AT with its head turned HEAD_YAW.
func _copy(health: float, state: int, started_at: float) -> Monster:
	_register_client_packs()
	_send_copy(COPY_ID, health, state, started_at)
	await _until(func() -> bool: return _client_sync.get_monster(COPY_ID) != null)
	var copy: Monster = _client_sync.get_monster(COPY_ID)
	copy.state_entered.connect(_note_entered.bind(copy))
	return copy


func _draw(copy: Monster) -> Node3D:
	var host_root: Node3D = _host_mover(COPY_ID)
	(host_root.get_child(0) as ReplicatedMotion).aux_source = func() -> float: return HEAD_YAW
	_sync_client_clock()
	assert_true(await _until(func() -> bool: return copy.visible, DRAW_TICKS), "drawn")
	return host_root


func _note_entered(
	state: int, started_at: float, _param: Vector3, _aux: int, late_by: float, copy: Monster
) -> void:
	var view: float = _client_motion.view_time()
	_entered.append({
		"state": state, "started_at": started_at, "late_by": late_by, "view": view,
		"posed_before": copy.pose_time,
	})


func _entered_state(state: int) -> Dictionary:
	for entry: Dictionary in _entered:
		if entry["state"] == state:
			return entry
	return {}


func _has_entered(state: int) -> bool:
	return not _entered_state(state).is_empty()


## The host tells the client COPY_ID entered `state` at `started_at`.
func _send_state(state: int, started_at: float, aux: int) -> void:
	Combat.enemies._set_state.rpc_id(_client_id(), COPY_ID, state, started_at, Vector3.ZERO, aux)


func _hitboxes_off(copy: Monster) -> bool:
	for slot: int in MonsterPose.COUNT:
		if copy.hitboxes.get_hitbox(slot).collision_layer != 0:
			return false
	return true


func before_each() -> void:
	_entered.clear()
	await super()


func test_a_copy_is_hidden_and_untouchable_until_first_drawn() -> void:
	var when_made: Array[bool] = []
	var note: Callable = func(id: int, _kind: StringName, _at: Vector3) -> void:
		var made: Monster = _client_sync.get_monster(id)
		when_made.append(made.visible or made.collision_layer != 0 or not _hitboxes_off(made))
	EventBus.enemy_spawned.connect(note)
	var copy: Monster = await _copy(180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	EventBus.enemy_spawned.disconnect(note)
	assert_eq(when_made, [false], "hidden from the moment it is made")
	await wait_physics_frames(10)
	assert_false(copy.visible, "no snapshot yet")
	assert_eq(copy.collision_layer, 0, "its body blocks nothing")
	assert_true(_hitboxes_off(copy), "rounds pass through")
	_host_mover(COPY_ID)
	_sync_client_clock()
	var shown_unposed: int = 0
	for tick: int in DRAW_TICKS:
		await wait_physics_frames(1)
		var touchable: bool = copy.visible or copy.collision_layer != 0
		if touchable and is_nan(copy.pose_time):
			shown_unposed += 1
	assert_eq(shown_unposed, 0, "never shown before it is posed")
	assert_true(copy.visible)
	assert_eq(copy.collision_layer, PhysicsLayers.ENEMY_BODY)
	for slot: int in MonsterPose.COUNT:
		assert_eq(copy.hitboxes.get_hitbox(slot).collision_layer, PhysicsLayers.HITBOX)


func test_a_drawn_copy_stands_where_the_host_has_it_and_is_posed_at_the_view() -> void:
	var copy: Monster = await _copy(180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	await _draw(copy)
	await wait_physics_frames(2)
	assert_almost_eq(copy.get_world_position(), MOVER_AT, Vector3.ONE * NEARBY)
	assert_almost_eq(copy.global_rotation.y, MOVER_YAW, NEARBY)
	assert_almost_eq(copy.head_yaw, HEAD_YAW, NEARBY, "the host's head yaw")
	assert_almost_eq(copy.pose_time, _client_motion.view_time(), 0.000001, "posed at the view")
	var centres: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	MonsterPose.apply(
		copy.archetype, copy.state, copy.pose_time - copy.state_started_at, copy.state_aux,
		copy.state_param, copy.head_yaw, centres, radii,
	)
	for slot: int in MonsterPose.COUNT:
		var hitbox: Hitbox = copy.hitboxes.get_hitbox(slot)
		var expected: Vector3 = copy.global_transform * centres[slot]
		assert_almost_eq(hitbox.global_position, expected, Vector3.ONE * EXACT, "%s" % hitbox.name)
		assert_almost_eq(hitbox.radius, radii[slot], EXACT)


func test_a_state_starts_when_the_view_reaches_it_and_a_late_one_that_far_in() -> void:
	var copy: Monster = await _copy(180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	await _draw(copy)
	var hunt_at: float = _client_motion.view_time() + AHEAD
	_send_state(MonsterStateId.Id.HUNT, hunt_at, 0)
	assert_true(await _until(_has_entered.bind(MonsterStateId.Id.HUNT), STATE_TICKS), "entered")
	var hunt: Dictionary = _entered_state(MonsterStateId.Id.HUNT)
	assert_gte(hunt["view"], hunt_at, "not before its start")
	assert_lt(hunt["posed_before"], hunt_at, "on the first view that reached it")
	assert_almost_eq(hunt["late_by"], hunt["view"] - hunt_at, 0.000001)
	assert_eq(copy.state_started_at, hunt_at, "the host's moment, not the arrival")
	await _until(func() -> bool: return _client_motion.view_time() > hunt_at + LATE * 2.0)
	var windup_at: float = _client_motion.view_time() - LATE
	_send_state(MonsterStateId.Id.WINDUP, windup_at, MonsterFixtures.LUNGE)
	var winding: Callable = _has_entered.bind(MonsterStateId.Id.WINDUP)
	assert_true(await _until(winding, STATE_TICKS), "a late state is entered")
	var windup: Dictionary = _entered_state(MonsterStateId.Id.WINDUP)
	assert_gte(windup["late_by"], LATE, "this late")
	assert_almost_eq(windup["late_by"], windup["view"] - windup_at, 0.000001)
	var throat: Hitbox = copy.hitboxes.get_hitbox(MonsterPose.THROAT)
	assert_gt(throat.radius, copy.archetype.pose.throat_radius, "shown that far in: swelling")


func test_a_corpse_copy_is_drawn_but_never_collides() -> void:
	var died_at: float = NetManager.session_time() - 5.0
	var copy: Monster = await _copy(0.0, MonsterStateId.Id.DEAD, died_at)
	assert_false(copy.damageable.is_alive())
	assert_eq(copy.collision_layer, 0)
	assert_true(_hitboxes_off(copy))
	await _draw(copy)
	await wait_physics_frames(2)
	assert_eq(copy.state, MonsterStateId.Id.DEAD)
	assert_eq(copy.collision_layer, 0, "drawn, it still blocks nothing")
	assert_true(_hitboxes_off(copy), "and takes no rounds")


func test_a_copy_killed_stops_colliding_at_once() -> void:
	var copy: Monster = await _copy(180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	await _draw(copy)
	copy.damageable.set_health(0.0)
	assert_eq(copy.collision_layer, 0)
	assert_true(_hitboxes_off(copy))
	assert_eq(copy.state, MonsterStateId.Id.ROAM, "its state still waits for the host")


## The host's DEAD means a corpse, so the copy is one once it enters it,
## whatever health has reached it.
func test_a_copy_entering_dead_is_a_corpse() -> void:
	var copy: Monster = await _copy(180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	await _draw(copy)
	assert_eq(copy.collision_layer, PhysicsLayers.ENEMY_BODY, "drawn, it is solid")
	_send_state(MonsterStateId.Id.DEAD, _client_motion.view_time(), 0)
	assert_true(await _until(_has_entered.bind(MonsterStateId.Id.DEAD), STATE_TICKS), "entered")
	assert_eq(copy.collision_layer, 0, "its body blocks nothing")
	assert_true(_hitboxes_off(copy), "and takes no rounds")


## A container taken out of the tree and put back makes the spawns held
## meanwhile whole: ready, with the health and states they were sent with. A
## session starting while it is out does it no harm.
func test_a_container_put_back_makes_the_copies_it_was_held_whole() -> void:
	_register_client_packs()
	_client_root.remove_child(_client_packs)
	assert_false(NetRole.is_host(_client_packs), "out of the tree, no host")
	EventBus.session_started.emit()
	_send_copy(COPY_ID, 0.0, MonsterStateId.Id.DEAD, NetManager.session_time())
	assert_true(await _until(func() -> bool: return _client_sync._held.has(COPY_ID)), "held")
	_client_root.add_child(_client_packs)
	var copy: Monster = _client_sync.get_monster(COPY_ID)
	assert_not_null(copy, "made")
	assert_eq(copy.damageable.health, 0.0, "with its health")
	assert_eq(copy._replica.waiting_count(), 1, "and its state, waiting for the view")
	assert_true(_hitboxes_off(copy), "a corpse")


## Its container follows the shift first; the copy then puts itself back
## where it was drawn, so it is moved once, not twice.
func test_a_copy_keeps_its_place_when_the_origin_moves() -> void:
	var copy: Monster = await _copy(180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	var host_root: Node3D = await _draw(copy)
	var drawn_at: Vector3 = copy.get_world_position()
	_shift_origin(host_root)
	assert_almost_eq(copy.get_world_position(), drawn_at, Vector3.ONE * NEARBY, "not twice")


func test_a_copy_keeps_its_place_by_itself_under_a_container_that_stays() -> void:
	var copy: Monster = await _copy(180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	var follower: OriginShiftFollower = _client_packs.get_node("OriginShiftFollower")
	EventBus.world_origin_shifted.disconnect(follower._on_world_origin_shifted)
	var host_root: Node3D = await _draw(copy)
	var drawn_at: Vector3 = copy.get_world_position()
	_shift_origin(host_root)
	assert_almost_eq(copy.get_world_position(), drawn_at, Vector3.ONE * NEARBY, "same place")


## Moves this process's origin by SHIFT, as WorldOrigin.update_origin does,
## keeping the host's mover where it was in canonical space.
func _shift_origin(host_root: Node3D) -> void:
	WorldOrigin.offset += SHIFT
	host_root.global_position -= Vector3(SHIFT)
	EventBus.world_origin_shifted.emit(Vector3(SHIFT))
