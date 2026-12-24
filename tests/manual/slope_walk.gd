extends Node3D
## Walks one fetcher up, down and across real generated ground of several
## slopes and over bumps, and prints how it stands: how fast it goes for how
## fast it is asked to, how far its root is off the ground, how far its paws
## that are down float or sink, and how deep its hitboxes are in the hill.
## slope_walk.sh runs it.
##
##   --slopes=0,10,20   which slopes, degrees
##   --speeds=1.4,4.5   how fast it is asked to go, m/s
##   --stills=FOLDER    films it from the side as well, a picture each 0.2 s

const SLOPES: Array[float] = [0.0, 5.0, 10.0, 15.0, 20.0, 25.0, 30.0, 35.0]
const SEED: int = 77
const SPEEDS: Array[float] = [1.4, 4.5, 6.5]
const WARM_SECONDS: float = 1.2
const WATCH_SECONDS: float = 1.6
const CAMERA_OFF: float = 4.6
const STILL_EVERY: float = 0.2

var _slopes: Array[float] = SLOPES.duplicate()
var _speeds: Array[float] = SPEEDS.duplicate()
var _stills: String = ""
var _manager: ChunkManager
var _packs: MonsterPacks
var _monster: Monster
var _camera: Camera3D
## What the animal is asked to do now, m/s.
var _wanted: Vector3 = Vector3.ZERO
var _watching: bool = false
var _seen: Dictionary = {}
var _label: String = ""
var _drawn: int = 0
var _since_still: float = 0.0


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--slopes="):
			_slopes.clear()
			for part: String in argument.trim_prefix("--slopes=").split(","):
				_slopes.append(float(part))
		elif argument.begins_with("--stills="):
			_stills = argument.trim_prefix("--stills=")
		elif argument.begins_with("--speeds="):
			_speeds.clear()
			for part: String in argument.trim_prefix("--speeds=").split(","):
				_speeds.append(float(part))
	process_priority = 100
	process_physics_priority = 100
	GameState.ground_seed = SEED
	_manager = ChunkManager.new()
	add_child(_manager)
	_packs = MonsterPacks.new()
	_packs.automatic = false
	add_child(_packs)
	if _stills != "":
		_light()
	await get_tree().physics_frame
	var places: Array[SlopeGround.Place] = SlopeGround.find(_manager.generator, _slopes)
	print("slope: real   way     asked   went   root off ground   airborne   paws off ground 5 50 95 %   deepest hitbox")
	for place: SlopeGround.Place in places:
		if place != null:
			await _look_at_place(place, place == places.back())
	get_tree().quit()


func _look_at_place(place: SlopeGround.Place, bumpy: bool) -> void:
	await _settle_at(place)
	var name_of: String = "bumps" if bumpy else "%5.1f" % place.slope
	print("slope: %s at %.0f, %.0f strays %.2f m" % [name_of, place.at.x, place.at.z, place.stray])
	var side: Vector3 = place.up.cross(Vector3.UP)
	for way: Array in [["up", place.up], ["down", -place.up], ["across", side]]:
		for speed: float in _speeds:
			_label = "%s_%s_%.1f" % [name_of.strip_edges(), way[0], speed]
			await _walk(place, way[1], speed)
			_report(name_of, way[0], speed)


## The world moved to `place`, with its ground there.
func _settle_at(place: SlopeGround.Place) -> void:
	WorldOrigin.update_origin(WorldOrigin.to_local(place.at))
	GameState.set_player_position(NetManager.local_player_id(), place.at)
	_manager.require(place.at)
	while not _manager.is_ready_round(place.at):
		await get_tree().process_frame


func _walk(place: SlopeGround.Place, way: Vector3, speed: float) -> void:
	var length: float = speed * (WARM_SECONDS * 0.6 + WATCH_SECONDS)
	var from: Vector3 = place.at - way * length * 0.5
	from.y = _manager.ground_height(from)
	_monster = Combat.enemies.spawn(MonsterKinds.FETCHER, -1, from, MonsterMotor.yaw_of(way))
	_monster.thinking.connect(_drive)
	_wanted = way * speed
	_seen = {"root": [], "paw": [], "deep": [], "air": 0, "ticks": 0, "from": Vector3.ZERO}
	await get_tree().create_timer(WARM_SECONDS, true, true).timeout
	_seen["from"] = _monster.get_world_position()
	_watching = true
	await get_tree().create_timer(WATCH_SECONDS, true, true).timeout
	_watching = false
	_seen["to"] = _monster.get_world_position()
	Combat.enemies.despawn(_monster)
	await get_tree().process_frame


func _drive(delta: float) -> void:
	var facing: float = MonsterMotor.yaw_of(_wanted)
	_monster.drive(_wanted, facing, delta)


func _physics_process(_delta: float) -> void:
	if not _watching or not _seen.has("root"):
		return
	var at: Vector3 = _monster.get_world_position()
	_seen["ticks"] += 1
	_seen["air"] += 0 if _monster.leg.standing else 1
	(_seen["root"] as Array).append(at.y - _manager.ground_height(at))
	var deepest: float = INF
	for slot: int in MonsterPose.COUNT:
		var hitbox: Hitbox = _monster.hitboxes.get_hitbox(slot)
		var centre: Vector3 = WorldOrigin.to_world(hitbox.global_position)
		var normal: Vector3 = _manager.ground_normal(centre)
		deepest = minf(deepest, (centre.y - _manager.ground_height(centre)) * normal.y - hitbox.radius)
	(_seen["deep"] as Array).append(deepest)


func _process(delta: float) -> void:
	if not is_instance_valid(_monster):
		return
	if _watching and _seen.has("paw"):
		var figure: MonsterFigure = _monster.get_node(^"Figure")
		var skeleton: Skeleton3D = figure.find_children("*", "Skeleton3D", true, false)[0]
		for leg: int in MonsterGait.LEGS:
			if not figure.legs.paws.is_down(leg):
				continue
			var paw: Transform3D = figure.global_transform * skeleton.get_bone_pose(
				MonsterBones.leg_bone(leg, MonsterBones.Part.PAW)
			)
			var canonical: Vector3 = WorldOrigin.to_world(paw.origin)
			(_seen["paw"] as Array).append(canonical.y - _manager.ground_height(canonical))
	if _camera != null:
		_film(delta)


func _report(name_of: String, way: String, speed: float) -> void:
	var gone: Vector3 = (_seen["to"] as Vector3) - (_seen["from"] as Vector3)
	var went: float = Vector2(gone.x, gone.z).length() / WATCH_SECONDS
	var paws: Array = _seen["paw"]
	paws.sort()
	print("slope: %s  %-6s  %4.1f  %5.2f   %6.3f %6.3f   %3d/%3d   %6.3f %6.3f %6.3f   %6.3f" % [
		name_of, way, speed, went, (_seen["root"] as Array).min(), (_seen["root"] as Array).max(),
		_seen["air"], _seen["ticks"], paws[paws.size() / 20], paws[paws.size() / 2],
		paws[paws.size() * 19 / 20], (_seen["deep"] as Array).min(),
	])


func _light() -> void:
	var view: TerrainView = TerrainView.new()
	add_child(view)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 40.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.55, 0.6, 0.65)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.6, 0.62, 0.65)
	add_child(world)
	_camera = Camera3D.new()
	_camera.fov = 45.0
	add_child(_camera)
	_camera.make_current()


func _film(delta: float) -> void:
	var middle: Vector3 = _monster.global_position + Vector3.UP * 0.5
	var side: Vector3 = _wanted.normalized().cross(Vector3.UP)
	var eye: Vector3 = middle + side * CAMERA_OFF + Vector3.UP * 0.5
	var ground: float = _manager.ground_height(WorldOrigin.to_world(eye))
	eye.y = maxf(eye.y, ground + 0.4 - WorldOrigin.offset.y)
	_camera.look_at_from_position(eye, middle)
	_since_still += delta
	# Only what is kept is drawn: the rest costs seconds without a graphics card.
	RenderingServer.render_loop_enabled = _watching and _since_still >= STILL_EVERY
	if RenderingServer.render_loop_enabled:
		_since_still = 0.0
		await RenderingServer.frame_post_draw
		var picture: Image = get_viewport().get_texture().get_image()
		picture.save_jpg("%s/%s_%03d.jpg" % [_stills, _label, _drawn], 0.9)
		_drawn += 1
