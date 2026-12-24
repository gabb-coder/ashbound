extends Node
## One scripted player among Cold Acre's blind fetchers, in the real main
## scene: it does what a person at the desk could (story_walkthrough_player.gd),
## this logs what the animals make of it, and films it. Until the farm is
## dressed the solids are put there and drawn as plain boxes. The chapter's
## director has no part in it: this starts the animals itself. Run it through
## farm_film_acre.sh.
##
## User arguments (after `--`): --play=NAME (below), --stills=FOLDER,
## --every=SECONDS, --eye=player|yard|barn|east|water|house|follow (whose eyes the film
## has), --from=SECONDS, --until=SECONDS, --seed=N (of the animals' own chance).
##
##   careful  from the ledge into the house by the north door; rings the water
##            house from the doorway, looks at the coat while they dig, and
##            goes along the drag marks to the note
##   miss     the same, but its round goes into the house's own wall: they come
##            to the shot, and it defends itself from the kitchen
##   in       goes in from the yard by the west doorway
##   ring     rings the barn from the ledge and watches
##   walk     walks over the tiles to the coat, ringing nothing, and defends
##            itself
##   sprint   the same at a sprint, and runs on to the note without a shot
##   crouch   the same, crouched
##   wind     stands at the note as the wind comes, with one of them beaten,
##            and leaves for the ledge: on the bangs, stopping in the lulls
##   rash     the same, but sets off at a sprint in the first lull
##   fight    shoots at them from the ledge until all have had enough

const SOLIDS: PackedScene = preload("res://src/world/story/cold_acre_solids.tscn")
const TIN: SoundSet = preload("res://src/audio/sets/impact_tin.tres")
const ROOF: SoundSet = preload("res://src/audio/sets/impact_tin_roof.tres")
const MIDDLE: Vector3 = Vector3(-620, 14, -600)
const NUMBERS: PackedInt32Array = [7, 8, 9]
const LEDGE: Vector2 = Vector2(75, -5)
const NORTH_DOOR: Vector2 = Vector2(9.5, -14.5)
## From where the doorway's middle is on the line to the water house.
const KITCHEN: Vector2 = Vector2(9.8, -5.7)
const DOORWAY: Vector2 = Vector2(6.6, -6)
const COAT: Vector2 = Vector2(-11.2, -5.2)
const GATE: Vector2 = Vector2(-4, 3.5)
const TAG: Vector2 = Vector2(22, 28)
const SHEET: Vector3 = Vector3(-9.5, 5, 29)
## Beside the west doorway, seen from inside: no tin.
const HOUSE_WALL: Vector3 = Vector3(8.0, 1.6, -4.2)
const WATER_WALL: Vector3 = Vector3(-30.5, 1.9, -13.4)
const BARN_WALL: Vector3 = Vector3(5, 2.5, 26)
const COLOURS: Dictionary[StringName, Color] = {
	&"stone": Color(0.4, 0.39, 0.37), &"wood": Color(0.36, 0.26, 0.17),
	&"tile": Color(0.38, 0.2, 0.15), &"tin": Color(0.45, 0.5, 0.54),
}
## Where the film is taken from and what it looks at (farm frame, m).
const EYES: Dictionary[String, Array] = {
	"yard": [Vector3(4.5, 3.4, 4.5), Vector3(-7, 0.4, -7)],
	"barn": [Vector3(12.5, 2.4, 17.5), Vector3(0, 0.7, 23.5)],
	"east": [Vector3(16.5, 2.4, 20.0), Vector3(5.5, 0.6, 27.5)],
	"water": [Vector3(-23, 2.0, -9.5), Vector3(-30.5, 0.6, -14)],
	"house": [Vector3(12.0, 1.7, -6.2), Vector3(-8, 0.4, -6.5)],
}
const DRAW_FRAMES: int = 2

var _options: Dictionary[String, String] = {"play": "careful", "every": "0.5", "from": "0", "until": "120", "eye": "player"}
var _walker: Hand = Hand.new()
var _animals: StoryPacks
var _standing: StoryStandingPack
var _camera: Camera3D
## How long it has run, s: a drawn frame takes far longer than it lasts.
var _seconds: float = 0.0
var _plays_from: float = INF
var _hp: float = -1.0
var _bangs_at: Array[float] = []
var _gust_ends: float = -1.0
var _since_still: float = 0.0
var _warmed: int = 0
var _number: int = 0
var _is_over: bool = false
var _shots: int = 0

## The story starts in a fresh one.
var _main: Node:
	get:
		return get_tree().get_first_node_in_group(StoryLauncher.MAIN_GROUP)


func _ready() -> void:
	process_physics_priority = -100
	for argument: String in OS.get_cmdline_user_args():
		_options[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	RenderingServer.render_loop_enabled = false
	await _until(func() -> bool: return _seconds > 1.0)
	Story.start_story(&"ch2")
	await EventBus.story_loaded
	await _until(func() -> bool: return _player() != null)
	var acre: Node3D = _main.find_child("ColdAcre", true, false)
	if acre.find_children("*", "StaticBody3D", true, false).is_empty():
		_put_solids(acre)
	_animals = _main.find_child("FarmAnimals", true, false).get_node(^"Animals")
	_standing = _main.find_child("FarmAnimals", true, false).get_node(^"Standing")
	EventBus.noise_made.connect(_on_noise)
	EventBus.player_downed.connect(func(_peer: int) -> void: _log("downed"))
	EventBus.story_changed.connect(func(key: StringName, value: Variant) -> void:
		if String(key).begins_with("fetcher"):
			_log("%s:%s" % [key, value]))
	if _options.has("stills"):
		_take_eye()
	_player().place(_at(TAG if _options["play"] in ["wind", "rash"] else LEDGE))
	await _until(func() -> bool: return not (_main.get_node(^"GroundVeil") as GroundVeil).is_down())
	_standing.start()
	_standing.start_over()
	await _until(func() -> bool: return _here().size() == 3)
	_walker.map = _standing.animals.packs.baker
	for monster: Monster in _here():
		if _options.has("seed"):
			MonsterBrain.of(monster).rng.seed = int(_options["seed"]) + monster.roster_number
		monster.state_entered.connect(_on_state.bind(monster))
	_plays_from = _seconds
	_log("starts")
	await call("_play_" + _options["play"])
	_log("ends")
	_finish()


func _play_careful() -> void:
	await _into_the_kitchen()
	await _ring(WATER_WALL)
	await _until(func() -> bool: return _digging() == 3, 14.0)
	_log("they_dig", "n=%d" % _digging())
	await _walk([DOORWAY, Vector2(0, -5.5), COAT], &"")
	await _wait(1.5)
	_log("coat_seen")
	await _walk([Vector2(-6, 0), GATE, Vector2(7, 13), TAG], &"")
	_log("at_the_note")
	await _wait(6.0)


func _play_miss() -> void:
	await _into_the_kitchen()
	await _ring(HOUSE_WALL)
	await _until(func() -> bool: return _hunting() > 0, 10.0)
	await _defend()


func _into_the_kitchen() -> void:
	await _walk([Vector2(38, 3), Vector2(27, -14)], &"")
	await _walk([NORTH_DOOR + Vector2(0, -2.5)], &"crouch")
	# The animals' map has no way through this door. Crouched, its step can
	# stop one dead (GroundFollower): one stride over it upright.
	_walker.is_straight = true
	await _walk([Vector2(9.5, -12.5)], &"crouch", false, 0.15)
	await _walk([Vector2(9.5, -10.6)], &"")
	await _walk([Vector2(9.5, -9), KITCHEN], &"crouch")
	_walker.is_straight = false
	await _wait(1.5)


func _play_ring() -> void:
	await _wait(4.0)
	await _ring(BARN_WALL)
	await _until(func() -> bool: return _digging() == 3, 20.0)
	_log("they_dig", "n=%d" % _digging())
	await _wait(38.0)


## In from the yard by the west doorway, over its step.
func _play_in() -> void:
	_player().place(_at(Vector2(4, -6)))
	await _walk([KITCHEN], &"crouch")
	_log("inside")


func _play_walk() -> void:
	await _to_the_doorway()
	await _walk([DOORWAY, Vector2(0, -5.5), COAT], &"", true)
	await _defend()


func _play_crouch() -> void:
	await _to_the_doorway()
	await _walk([DOORWAY, Vector2(0, -5.5), COAT], &"crouch", true)
	await _defend()


func _play_sprint() -> void:
	await _to_the_doorway()
	await _walk([DOORWAY, Vector2(0, -5.5), COAT], &"sprint")
	# As long as one holds E at the coat.
	await _wait(1.5)
	_log("coat_seen")
	await _walk([GATE, Vector2(7, 13), TAG], &"sprint")
	_log("at_the_note")
	await _walk([Vector2(38, 6), LEDGE], &"sprint")
	await _wait(5.0)


func _play_wind() -> void:
	await _in_the_wind(false)


func _play_rash() -> void:
	await _in_the_wind(true)


func _in_the_wind(is_rash: bool) -> void:
	_animals.get_animal(8).give_up()
	_animals.get_animal(8).set_state(MonsterStateId.Id.YIELD)
	await _wait(4.0)
	_log("wind")
	_plan_gusts(_seconds)
	_animals.call_pack(0, MIDDLE + Vector3(-2, 0, 28), NUMBERS, 0.75)
	await _wait(9.0)
	if is_rash:
		await _until(func() -> bool: return _here().any(func(monster: Monster) -> bool:
			return monster.state_aux == MonsterStateId.DIG_LISTENING and monster.state == MonsterStateId.Id.DIG), 30.0)
	# As one leaves by the marks: past the barn's corner to the gate and back.
	for goal: Vector2 in [Vector2(8, 14), Vector2(0, 6), Vector2(20, 12), Vector2(38, 6), LEDGE]:
		await _until(func() -> bool:
			var may_go: bool = is_rash or _seconds < _gust_ends + 0.2
			_press(&"sprint", is_rash)
			_press(&"crouch", false)
			if not may_go or not _is_alive():
				_walker.let_go()
				return not _is_alive()
			return _walker.go_to(_at(goal), 1.0))
		_log("passes", "at=%.0f,%.0f" % [goal.x, goal.y])
	_let_go()


func _play_fight() -> void:
	await _wait(2.0)
	await _defend(90.0)


func _to_the_doorway() -> void:
	_player().place(_at(KITCHEN) + Vector3.UP * 0.15)
	await _wait(2.0)


## Walks from point to point (farm frame) with `pace` held. With `wary` it
## stops once something hunts it.
func _walk(points: Array, pace: StringName, wary: bool = false, near: float = 0.6) -> void:
	for point: Vector2 in points:
		await _until(func() -> bool:
			if not _is_alive() or (wary and _hunting() > 0):
				return true
			if pace != &"":
				_press(pace, true)
			return _walker.go_to(_at(point), near))
	_let_go()


## Shoots once at `there` (farm frame), when its sights are on it.
func _ring(there: Vector3) -> void:
	var before: int = _shots
	await _until(func() -> bool:
		_walker.shoot(MIDDLE + there)
		return _shots > before, 6.0)
	_walker.let_go()


## Shoots what hunts it, nearest first, until it is over.
func _defend(seconds: float = 45.0) -> void:
	var by_itself: bool = seconds > 60.0
	await _until(func() -> bool:
		var worst: Monster = null
		for monster: Monster in _here():
			var is_foe: bool = not monster.has_given_up() and monster.damageable.is_alive()
			var is_near: bool = by_itself or monster.state in PackCueHerd.HUNTING
			if is_foe and is_near and (worst == null or _off(monster) < _off(worst)):
				worst = monster
		if worst == null:
			_walker.cease_fire()
		else:
			_walker.shoot(worst.get_world_position() + Vector3.UP * 0.75)
		return not _is_alive() or _here().all(func(m: Monster) -> bool:
			return m.has_given_up() or not m.damageable.is_alive()), seconds)
	_let_go()
	await _wait(3.0)


## The states run on the session's clock, which is set to the film's own.
func _physics_process(delta: float) -> void:
	_seconds += delta
	var now: float = NetManager.local_time()
	NetManager.clock.reset()
	NetManager.clock.add_answer(now, _seconds, now)
	var player: Player = _player()
	if player != null:
		_walker.take(player)
	while not _bangs_at.is_empty() and _bangs_at[0] <= _seconds:
		_bangs_at.pop_front()
		Sounds.make(ROOF, MIDDLE + SHEET)
	var hp: float = Combat.player_health.get_health(NetManager.local_player_id())
	if hp < _hp:
		_log("hurt", "hp=%.0f" % hp)
	_hp = hp
	if _seconds - _plays_from > float(_options["until"]):
		_log("out_of_time")
		_finish()


## Gusts of 3 to 6 bangs, 0.7 to 1.6 s apart, and lulls of 5 to 11 s.
func _plan_gusts(from: float) -> void:
	var at: float = from
	for gust: int in 12:
		for bang: int in 3 + (gust * 2) % 4:
			_bangs_at.append(at)
			at += 0.7 + 0.3 * ((bang + gust) % 4)
		at += minf(5.0 + gust * 0.8, 11.0)


func _on_noise(sound: SoundSet, at: Vector3, _loudness: float, _maker: int) -> void:
	if sound == ROOF:
		# The next that is more than 2 s off belongs to another gust.
		_gust_ends = _seconds
		for bang: float in _bangs_at:
			if bang - _gust_ends > 2.0:
				break
			_gust_ends = bang
		_log("bang", "until=%.1f" % (_gust_ends - _plays_from))
	elif String(sound.id).begins_with("impact_tin"):
		_log("tin", "at=%.1f,%.1f" % [at.x - MIDDLE.x, at.z - MIDDLE.z])
	elif sound.id == &"rifle_fire":
		_shots += 1
		_log("shot")


func _on_state(state: int, _at_: float, _param: Vector3, aux: int, _late: float, who: Monster) -> void:
	var off: Vector3 = who.get_world_position() - MIDDLE
	_log("%d:%s" % [who.roster_number, MonsterStateId.Id.keys()[state]], "aux=%d at=%.0f,%.0f off=%.0f" % [
		aux, off.x, off.z, _off(who)])


func _log(event: String, details: String = "") -> void:
	if event.ends_with("ROAM") and details.begins_with("aux=0") and _hunting() == 0 and _digging() == 0:
		return
	var player: Player = _player()
	var at: Vector3 = player.get_world_position() - MIDDLE if player != null else Vector3.ZERO
	print("acre: %6.1f %s %s me=%.0f,%.0f hp=%.0f" % [
		_seconds - _plays_from, event, details, at.x, at.z, _hp])


func _finish() -> void:
	if not _is_over:
		_is_over = true
		get_tree().quit()


func _here() -> Array[Monster]:
	var found: Array[Monster] = []
	for number: int in NUMBERS:
		if _animals.get_animal(number) != null:
			found.append(_animals.get_animal(number))
	return found


func _digging() -> int:
	return _here().filter(func(monster: Monster) -> bool:
		return monster.state == MonsterStateId.Id.DIG and monster.state_aux != 0).size()


func _hunting() -> int:
	return _here().filter(func(m: Monster) -> bool: return m.state in PackCueHerd.HUNTING).size()


func _off(monster: Monster) -> float:
	return monster.get_world_position().distance_to(_player().get_world_position())


func _is_alive() -> bool:
	return Combat.player_health.get_condition(NetManager.local_player_id()) == PlayerCondition.Kind.ALIVE


func _at(offset: Vector2) -> Vector3:
	var at: Vector3 = MIDDLE + Vector3(offset.x, 0, offset.y)
	return Vector3(at.x, ChunkManager.active.ground_height(at), at.z)


func _player() -> Player:
	return null if _main == null else (_main.get_node(^"Players") as PlayerSpawner).get_local_player()


func _let_go() -> void:
	_walker.let_go()
	_press(&"sprint", false)
	_press(&"crouch", false)


func _press(key: StringName, down: bool) -> void:
	if down != Input.is_action_pressed(key):
		if down:
			Input.action_press(key)
		else:
			Input.action_release(key)


func _wait(seconds: float) -> void:
	var over: float = _seconds + seconds
	await _until(func() -> bool: return _seconds >= over)


func _until(done: Callable, seconds: float = 100.0) -> void:
	var over: float = _seconds + seconds
	while not done.call() and _seconds < over:
		await get_tree().physics_frame


## The film's own camera, unless it is the player's eyes.
func _take_eye() -> void:
	if _options["eye"] == "player":
		return
	_camera = Camera3D.new()
	_camera.fov = 60.0
	_camera.far = 4000.0
	add_child(_camera)
	for layer: Node in _main.find_children("*", "CanvasLayer", true, false):
		if not layer is GroundVeil:
			(layer as CanvasLayer).visible = false
	_camera.make_current()


func _aim_eye() -> void:
	if _camera == null:
		return
	_camera.make_current()
	var from: Vector3 = MIDDLE + Vector3(0, 6, 8)
	var to: Vector3 = MIDDLE
	if EYES.has(_options["eye"]):
		from = MIDDLE + EYES[_options["eye"]][0]
		to = MIDDLE + EYES[_options["eye"]][1]
	elif not _here().is_empty():
		var one: Monster = _here()[0]
		to = one.get_world_position() + Vector3.UP * 0.6
		# From its left, a little ahead of it: head, paws and what it digs at.
		from = to + Vector3(-1.2, 0.7, 3.4).rotated(Vector3.UP, one.motor.facing - PI * 0.5)
	_camera.look_at_from_position(WorldOrigin.to_local(from), WorldOrigin.to_local(to))


func _process(delta: float) -> void:
	if not _options.has("stills") or _plays_from == INF:
		return
	_aim_eye()
	if _seconds - _plays_from < float(_options["from"]):
		RenderingServer.render_loop_enabled = false
		return
	_since_still += delta
	var draws: bool = _since_still >= float(_options["every"])
	RenderingServer.render_loop_enabled = draws
	if not draws:
		return
	_warmed += 1
	if _warmed < DRAW_FRAMES:
		return
	_warmed = 0
	_since_still = 0.0
	var path: String = "%s/still_%04d_%05.1fs.jpg" % [_options["stills"], _number, _seconds - _plays_from]
	_number += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(path, 0.9)


## The farm's solids, drawn as boxes coloured by what they are made of.
func _put_solids(acre: Node3D) -> void:
	var solids: Node3D = SOLIDS.instantiate()
	acre.add_child(solids)
	for holder: Node in solids.find_children("*", "CollisionShape3D", true, false):
		var shape: Shape3D = (holder as CollisionShape3D).shape
		var mesh: PrimitiveMesh = BoxMesh.new()
		if shape is BoxShape3D:
			(mesh as BoxMesh).size = (shape as BoxShape3D).size
		else:
			mesh = CylinderMesh.new()
			(mesh as CylinderMesh).height = (shape as CylinderShape3D).height
			(mesh as CylinderMesh).top_radius = (shape as CylinderShape3D).radius
			(mesh as CylinderMesh).bottom_radius = (shape as CylinderShape3D).radius
		var paint: StandardMaterial3D = StandardMaterial3D.new()
		paint.albedo_color = COLOURS[SurfaceMaterial.of(holder.get_parent()).id]
		paint.roughness = 0.85
		mesh.material = paint
		var figure: MeshInstance3D = MeshInstance3D.new()
		figure.mesh = mesh
		holder.add_child(figure)
	# The coat, for the eye: FARM makes the real one.
	var coat: MeshInstance3D = MeshInstance3D.new()
	coat.mesh = BoxMesh.new()
	(coat.mesh as BoxMesh).size = Vector3(1.7, 0.08, 0.6)
	coat.position = Vector3(-12, 0.07, -6)
	acre.add_child(coat)


## Turns as smoothly as a hand does. The film has one tick to a frame, and
## the mouse is taken in after it: the whole way at once would swing to and
## fro for good.
class Hand extends "res://tests/manual/story_walkthrough_player.gd":
	const SHARE: float = 0.25

	## Whether it walks straight at where it is told to go.
	var is_straight: bool = false

	func look_at_point(point: Vector3) -> float:
		var way: Vector3 = point - eyes()
		var off: Vector2 = Vector2(
			wrapf(_player.get_yaw() - atan2(-way.x, -way.z), -PI, PI),
			_player.get_pitch() - atan2(way.y, Vector2(way.x, way.z).length()))
		if _turned_on_frame != Engine.get_process_frames():
			_turned_on_frame = Engine.get_process_frames()
			var motion: InputEventMouseMotion = InputEventMouseMotion.new()
			motion.screen_relative = (off * SHARE).limit_length(FASTEST_TURN) / (
				(_player.get_node(^"PlayerInput") as PlayerInput).mouse_sensitivity)
			motion.relative = motion.screen_relative
			Input.parse_input_event(motion)
		return off.length()

	func _next_corner(point: Vector3) -> Vector3:
		return point if is_straight else super(point)
