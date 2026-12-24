extends "res://tests/manual/slope_walk.gd"
## Films blind fetchers at the test farm, with their real brains: their heads
## beside a seeing fetcher's, three of them called to dig at the tin barn, and
## one hunting a player on the steepest ground there. Prints where they stood
## and what they went through. SCENE=farm_film slope_walk.sh OUT runs it;
## --dig leaves out all but the digging.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const MAP: SiteNav = preload("res://tests/support/test_farm_nav.res")
const Id = MonsterStateId.Id
const DENS: Array[Vector2] = [Vector2(-10, -4), Vector2(-3, -9), Vector2(3, -2)]

var _farm: TestFarm
var _eye: Vector3 = Vector3.ZERO
var _at: Vector3 = Vector3.ZERO
var _every: float = STILL_EVERY
var _filming: bool = false
## How long the film has run, s.
var _seconds: float = 0.0


func _ready() -> void:
	super()
	process_physics_priority = -100


func _look_at_place(_place: SlopeGround.Place, bumpy: bool) -> void:
	if not bumpy:
		return
	_camera.fov = 50.0
	WorldOrigin.update_origin(WorldOrigin.to_local(TestFarm.middle()))
	GameState.set_player_position(NetManager.local_player_id(), TestFarm.middle())
	_manager.require(TestFarm.middle())
	while not _manager.is_ready_round(TestFarm.middle()):
		await get_tree().process_frame
	_farm = TestFarm.new()
	add_child(_farm)
	_farm.global_position = WorldOrigin.to_local(TestFarm.middle())
	_draw_solids()
	for index: int in DENS.size():
		var den: Marker3D = Marker3D.new()
		_farm.add_child(den)
		den.global_position = WorldOrigin.to_local(TestFarm.ground_at(DENS[index]))
		den.add_to_group(&"film_dens")
	var packs: MonsterPacks = MonsterPacks.new()
	packs.archetype = load("res://src/enemies/archetypes/fetcher_blind.tres")
	packs.automatic = false
	packs.den_group = &"film_dens"
	packs.site_nav = MAP
	add_child(packs)
	while not packs.baker.is_ready():
		await get_tree().physics_frame
	if not OS.get_cmdline_user_args().has("--dig"):
		await _heads(packs)
		await _hunt(packs)
	await _dig(packs)


func _draw_solids() -> void:
	for body: Node in _farm.get_children():
		if body is StaticBody3D:
			var mesh: MeshInstance3D = MeshInstance3D.new()
			mesh.mesh = BoxMesh.new()
			(mesh.mesh as BoxMesh).size = ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
			var paint: StandardMaterial3D = StandardMaterial3D.new()
			paint.albedo_color = Color(0.45, 0.42, 0.38)
			paint.roughness = 0.8
			mesh.material_override = paint
			body.add_child(mesh)


func _heads(packs: MonsterPacks) -> void:
	var here: Vector2 = Vector2(4, 24)
	var blind: Monster = packs.spawn_here(-1, TestFarm.ground_at(here), 0.0)
	var seeing: Monster = Combat.enemies.spawn(
		MonsterKinds.FETCHER, -1, TestFarm.ground_at(here + Vector2(1.6, 0)), 0.0
	)
	for shot: Array in [
		["heads_front", Vector2(0.8, -4.2), 1.1], ["heads_side", Vector2(-2.6, -2.2), 1.0],
		["heads_close", Vector2(-1.0, -2.3), 1.1],
	]:
		_look(here + shot[1], shot[2], here + Vector2(0.5, -0.8), 0.8)
		await _roll(shot[0], 0.8, 0.4)
	print("slope: heads: blind yaw %.2f, seeing %.2f" % [blind.head_yaw, seeing.head_yaw])
	Combat.enemies.despawn(blind)
	Combat.enemies.despawn(seeing)


func _dig(packs: MonsterPacks) -> void:
	var pack: Array[Monster] = []
	for index: int in DENS.size():
		pack.append(packs.spawn_here(index, TestFarm.ground_at(DENS[index]), 0.0, index + 7))
		pack[index].state_entered.connect(
			func(state: int, at: float, _param: Vector3, aux: int, _late: float) -> void:
				print("slope: %d enters %s %d at %.2f" % [index + 7, Id.keys()[state], aux, at]))
	await get_tree().create_timer(0.5, true, true).timeout
	var ring: SoundSet = SoundSet.new()
	ring.id = &"impact_tin"
	ring.hearing_radius = 120.0
	Sounds.make(ring, TestFarm.ground_at(TestFarm.BARN + Vector2(7, 0.5)) + Vector3.UP * 1.5)
	_look(TestFarm.BARN + Vector2(18, 9), 3.0, TestFarm.BARN + Vector2(9, -2), 0.8)
	await _roll("dig_come", 7.0, 0.5)
	while pack.any(func(monster: Monster) -> bool:
		return monster.state_aux != MonsterStateId.DIG_DIGGING):
		await get_tree().physics_frame
	_look(TestFarm.BARN + Vector2(8.6, 6.6), 0.9, TestFarm.BARN + Vector2(7.9, 1.5), 0.5)
	await _roll("dig_side", 4.4, 0.1)
	_look(TestFarm.BARN + Vector2(12.4, 4.6), 1.8, TestFarm.BARN + Vector2(7.4, 1.0), 0.4)
	await _roll("dig_behind", 2.0, 0.1)
	for monster: Monster in pack:
		var off: Vector3 = monster.get_world_position() - TestFarm.middle()
		print("slope: digs at %.2f, %.2f from the barn" % [
			off.x - TestFarm.BARN.x, off.z - TestFarm.BARN.y
		])
		Combat.enemies.despawn(monster)


func _hunt(packs: MonsterPacks) -> void:
	var here: Vector2 = Vector2(32, 34)
	print("slope: hunt on %.1f degrees" % rad_to_deg(
		_manager.ground_normal(TestFarm.ground_at(here)).angle_to(Vector3.UP)
	))
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(1)
	add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	player.global_position = WorldOrigin.to_local(TestFarm.ground_at(here))
	var monster: Monster = packs.spawn_here(-1, TestFarm.ground_at(here + Vector2(0, 3.2)), 0.0)
	_look(here + Vector2(6, 3), 1.8, here + Vector2(0, 1), 0.7)
	_camera.make_current()
	await _roll("hunt", 8.0, 0.2)
	player.queue_free()
	Combat.enemies.despawn(monster)


## The states run on the session's clock, which is set to the film's own: a
## frame takes many times longer to draw here than it lasts.
func _physics_process(delta: float) -> void:
	_seconds += delta
	var now: float = NetManager.local_time()
	NetManager.clock.reset()
	NetManager.clock.add_answer(now, _seconds, now)


## Puts the camera `up` m over the ground at `from` and turns it to `to`.
func _look(from: Vector2, up: float, to: Vector2, to_up: float) -> void:
	_eye = TestFarm.ground_at(from) + Vector3.UP * up
	_at = TestFarm.ground_at(to) + Vector3.UP * to_up


func _roll(label: String, seconds: float, every: float) -> void:
	_label = label
	_every = every
	_filming = true
	await get_tree().create_timer(seconds, true, true).timeout
	_filming = false


func _process(delta: float) -> void:
	_since_still += delta
	RenderingServer.render_loop_enabled = _filming and _since_still >= _every
	if not RenderingServer.render_loop_enabled:
		return
	_since_still = 0.0
	_camera.look_at_from_position(WorldOrigin.to_local(_eye), WorldOrigin.to_local(_at))
	var name_of: String = "%s/%s_%03d.jpg" % [_folder(), _label, _drawn]
	_drawn += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(name_of, 0.9)


func _folder() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--stills="):
			return argument.trim_prefix("--stills=")
	return ""
