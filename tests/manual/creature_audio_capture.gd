extends Node
## Plays one Ashmaw through its sounds, a few metres in front of the
## listener, while the engine's movie writer records the mix, and prints the
## movie time each state was entered. creature_audio_capture.sh runs it and
## measures the recording: no speakers, and no ears, are needed. Each attack
## is taken standing, and again straight after stalking up, when its paws are
## still coming to rest as it breathes in.

const MONSTER_SCENE: PackedScene = preload("res://src/enemies/monster.tscn")
const DIRECTOR_SCENE: PackedScene = preload("res://src/audio/audio_director.tscn")
const DIRT: SurfaceMaterial = preload("res://src/world/surfaces/dirt.tres")
## Where the monster stands from the listener, m.
const AWAY: Vector3 = Vector3(0.0, 0.0, -3.0)
const SETTLE_SECONDS: float = 1.0
## Silence left between one thing and the next, s.
const GAP_SECONDS: float = 1.5
const GROUND: Vector3 = Vector3(20.0, 1.0, 20.0)
const BREATHING_SECONDS: float = 4.0
## How long it stalks before an attack, s.
const STALK_SECONDS: float = 0.8
const TAKES: int = 6
const MONSTER_ID: int = 1 << 42

var _monster: Monster
var _way: Vector3 = Vector3.ZERO
## When the movie began, on the real clock, s.
var _began: float = -1.0


func _ready() -> void:
	add_child(DIRECTOR_SCENE.instantiate())
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = GROUND
	shape.shape = box
	shape.position.y = -GROUND.y * 0.5
	ground.add_child(shape)
	ground.set_meta(&"surface", DIRT)
	add_child(ground)
	var camera: Camera3D = Camera3D.new()
	camera.position = Vector3(0.0, 1.6, 0.0)
	add_child(camera)
	camera.current = true
	_monster = MONSTER_SCENE.instantiate()
	_monster.prepare(MONSTER_ID, &"ashmaw", -1, false, Combat.enemies)
	_monster.position = AWAY
	_monster.get_node(^"Brain").process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_monster)
	_run()


## The movie writer runs as fast as it can, but the monster goes by the
## session clock, which is the real one: hold the frames back to it.
func _process(_delta: float) -> void:
	if _began < 0.0:
		_began = NetManager.local_time() - _movie_time()
	var early: float = _movie_time() + _began - NetManager.local_time()
	if early > 0.0:
		OS.delay_usec(int(early * 1000000.0))


func _run() -> void:
	await _wait(SETTLE_SECONDS)
	print("CAPTURE breathing %.4f" % _movie_time())
	await _wait(BREATHING_SECONDS)
	print("CAPTURE walking %.4f" % _movie_time())
	await _walk(STALK_SECONDS * 2.0)
	await _wait(GAP_SECONDS)
	for index: int in _monster.archetype.attacks.size():
		var attack: MonsterAttack = _monster.archetype.attacks[index]
		for take: int in TAKES:
			if take % 2 == 1:
				await _walk(STALK_SECONDS)
			_enter("windup_%s" % attack.id, MonsterStateId.Id.WINDUP, index)
			print("CAPTURE commit_%s %.4f" % [
				attack.id, _movie_time() + attack.commit_at
			])
			await _wait(attack.windup_seconds)
			_enter("strike_%s" % attack.id, MonsterStateId.Id.STRIKE, index)
			await _strike(attack)
			# Quiet: HUNT makes no sound of its own.
			_enter("hunt", MonsterStateId.Id.HUNT, 0)
			await _wait(GAP_SECONDS)
	_enter("huff", MonsterStateId.Id.INVESTIGATE, 0)
	await _wait(GAP_SECONDS)
	_enter("howl", MonsterStateId.Id.HOWL, 0)
	await _wait(_monster.archetype.howl_seconds + GAP_SECONDS)
	_enter("stagger", MonsterStateId.Id.STAGGER, MonsterStateId.STAGGER_HEAVY)
	await _wait(GAP_SECONDS)
	_monster.damageable.set_health(0.0)
	print("CAPTURE dead %.4f" % _movie_time())
	await _wait(_monster.archetype.corpse_seconds)
	print("CAPTURE sink %.4f" % _movie_time())
	await _wait(GAP_SECONDS)
	get_tree().quit()


## Walks at a stalk, nearer and farther by turns.
func _walk(seconds: float) -> void:
	for tick: int in roundi(seconds * Engine.physics_ticks_per_second):
		var way: float = -1.0 if _monster.global_position.z > AWAY.z else 1.0
		if tick == 0:
			_way = Vector3(0.0, 0.0, way)
		_monster.drive(
			_way * _monster.archetype.stalk_speed, 0.0, get_physics_process_delta_time()
		)
		await get_tree().physics_frame


## The strike's travel, which it lands from still going.
func _strike(attack: MonsterAttack) -> void:
	var delta: float = get_physics_process_delta_time()
	var side: float = -1.0 if _monster.global_position.x > 0.0 else 1.0
	for tick: int in roundi(attack.travel_seconds / delta):
		var speed: float = MonsterMotor.lunge_velocity(attack, tick * delta)
		_monster.travel(Vector3(side, 0.0, 0.0) * speed, delta)
		await get_tree().physics_frame


func _enter(what: String, state: int, aux: int) -> void:
	print("CAPTURE %s %.4f" % [what, _movie_time()])
	_monster.set_state(state, Vector3.FORWARD, aux)


func _movie_time() -> float:
	var fps: float = ProjectSettings.get_setting("editor/movie_writer/fps", 60)
	return Engine.get_process_frames() / fps


## Waits on the physics clock, which the movie writer keeps in step.
func _wait(seconds: float) -> void:
	for tick: int in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
