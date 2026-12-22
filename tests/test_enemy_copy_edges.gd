extends EnemySyncCase
## A client's copies at the edges of their lives, across a real ENet
## connection. A drawn copy never moves itself, so the leg ray that carries
## a host monster over ledges stays in, and nothing of the copy stands under
## its belly where the local player's body would meet it. A container that
## leaves the tree takes its copies with it: they are forgotten and freed,
## so putting it back brings none back, and the host sending the same
## monster again (as after a rejoin's catch-up) makes one copy, not two.

const EDGES_PORT: int = 47805
## Long enough for the client's clock, its view delay and a first pose, ticks.
const DRAW_TICKS: int = 150
## Long enough for a drawn copy to settle, ticks.
const SETTLE_TICKS: int = 3
## A ball under the belly that only the leg ray (0.8 m down from 0.8 m up)
## reaches: its height above the root and its radius, m.
const UNDER_BELLY: float = 0.25
const BALL_RADIUS: float = 0.12

var _despawned: Array[int] = []


func _port() -> int:
	return EDGES_PORT


func before_each() -> void:
	await super()
	_despawned.clear()
	EventBus.enemy_despawned.connect(_note_despawned)


func after_each() -> void:
	EventBus.enemy_despawned.disconnect(_note_despawned)
	super()


func test_a_drawn_copy_keeps_its_leg_in() -> void:
	var copy: Monster = await _spawned_copy()
	_host_mover(COPY_ID)
	_sync_client_clock()
	assert_true(await _until(func() -> bool: return copy.visible, DRAW_TICKS), "drawn")
	await wait_physics_frames(SETTLE_TICKS)
	assert_true((copy.get_node(^"LegRay") as CollisionShape3D).disabled, "its leg is in")
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = BALL_RADIUS
	var under: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	under.shape = ball
	under.transform = Transform3D(Basis(), copy.global_position + Vector3.UP * UNDER_BELLY)
	under.collision_mask = PhysicsLayers.ENEMY_BODY
	var space: PhysicsDirectSpaceState3D = copy.get_world_3d().direct_space_state
	assert_eq(space.intersect_shape(under).size(), 0, "nothing under its belly")


func test_a_container_leaving_takes_its_copies_with_it() -> void:
	var copy: Monster = await _spawned_copy()
	_client_root.remove_child(_client_packs)
	assert_eq(_client_sync.get_monsters().size(), 0, "forgotten")
	assert_eq(_despawned, [COPY_ID], "said once")
	assert_true(copy.is_queued_for_deletion(), "and freed")
	await wait_physics_frames(SETTLE_TICKS)
	_client_root.add_child(_client_packs)
	assert_eq(_monsters_under_packs(), 0, "none comes back")
	_send_copy(COPY_ID, 180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	assert_true(await _until(func() -> bool: return _client_sync.get_monster(COPY_ID) != null))
	assert_eq(_monsters_under_packs(), 1, "sent again, one copy")


func _spawned_copy() -> Monster:
	_register_client_packs()
	_send_copy(COPY_ID, 180.0, MonsterStateId.Id.ROAM, NetManager.session_time())
	assert_true(await _until(func() -> bool: return _client_sync.get_monster(COPY_ID) != null))
	return _client_sync.get_monster(COPY_ID)


func _note_despawned(id: int) -> void:
	_despawned.append(id)


func _monsters_under_packs() -> int:
	return _client_packs.get_children().filter(func(child: Node) -> bool: return child is Monster).size()
