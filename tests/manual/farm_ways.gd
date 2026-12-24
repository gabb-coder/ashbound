extends "res://tests/manual/farm_film_acre.gd"
## The three ways through the tile yard, played by one scripted player as
## well, or as badly, as a person might, and what each costs: a line `ways:`
## with the time, the rounds, the health lost and whether any animal hunted.
## The loose sheet bangs as it does in the chapter. Run it through
## farm_ways.sh; it takes farm_film_acre.gd's arguments and
## --skill=good|clumsy.
##
##   quiet   from the kitchen to the coat, crouched, then out by the gate to
##           the note: good along the south wall, clumsy straight across
##   water   rings the water house from the doorway first, and walks
##   fight   fights from the doorway: good in bursts, stepping back from a
##           windup; clumsy with the trigger held down, standing still
##   spray   stands in the doorway with the trigger held down from the start
##   four    four stand in the yard and one of them shoots; the health lost
##           is that of all four together

const LANE: Array[Vector2] = [Vector2(7, -6), Vector2(4, -0.5), Vector2(-8, 0.5), Vector2(-10.8, -3.9)]
## Out by the gate, to beside the man with the note.
const OUT: Array[Vector2] = [
	Vector2(-8, 0.4), Vector2(-4, 0.6), GATE, Vector2(7, 13), Vector2(20, 25.5),
]
const FOUR: Array[Vector2] = [Vector2(4.5, -6), Vector2(4.5, -3), Vector2(3, -8.5), Vector2(1.5, -5.5)]
## How far off the aim is, degrees, and on top of that at any range, m (the
## target moves); how long until the first shot at a new target, s; and how
## long the trigger is down and up, s.
const AIM: Dictionary[String, float] = {"good": 1.5, "clumsy": 4.0}
const SWAY: Dictionary[String, float] = {"good": 0.15, "clumsy": 0.3}
const REACTS: Dictionary[String, float] = {"good": 0.35, "clumsy": 0.6}
const BURST: Dictionary[String, Vector2] = {"good": Vector2(0.45, 0.3), "clumsy": Vector2(100.0, 0.0)}
const NEW_AIM_SECONDS: float = 0.4
const YARD: Rect2 = Rect2(-18.0, -14.0, 25.0, 16.0)
const LONGEST_FIGHT: float = 75.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _foe: Monster
var _foe_since: float = 0.0
var _aim_off: Vector2 = Vector2.ZERO
var _aim_until: float = 0.0
var _lost: float = 0.0
var _was: Dictionary[int, float] = {}
var _was_hunted: bool = false
var _hits_from: Array[String] = []
var _rang_at: float = INF
var _quiet_for: float = INF
var _to_coat: float = INF


func _ready() -> void:
	_options["skill"] = "good"
	_options["until"] = "150"
	super()


func _physics_process(delta: float) -> void:
	super(delta)
	if _player() == null or _plays_from == INF:
		return
	for peer: int in [NetManager.local_player_id(), 2, 3, 4]:
		var now: float = Combat.player_health.get_health(peer)
		_lost += maxf(_was.get(peer, now) - now, 0.0)
		_was[peer] = now
	_was_hunted = _was_hunted or _hunting() > 0
	var is_busy: bool = _here().any(func(m: Monster) -> bool:
		var at: Vector3 = m.get_world_position() - MIDDLE
		return YARD.has_point(Vector2(at.x, at.z)) and not m.has_given_up())
	if _rang_at < INF and _quiet_for == INF and _seconds > _rang_at + 8.0 and is_busy:
		_quiet_for = _seconds - _rang_at


func _begin() -> void:
	_rng.seed = int(_options.get("seed", "1"))
	_player().place(_at(KITCHEN) + Vector3.UP * 0.15)
	Story.change({StoryState.STEP: &"tile_yard", &"tin": &"silent"})
	await _wait(1.0)
	_plays_from = _seconds
	Story.change({&"cue.sheet": StoryCue.FIRED, &"cue.sheet.at": NetManager.session_time() + 4.0})


func _end() -> void:
	var left: int = _here().filter(func(m: Monster) -> bool:
		return not m.has_given_up() and m.damageable.is_alive()).size()
	print("ways: %s %s seed %s time %.0f coat %.0f rounds %d lost %.0f hunted %s animals_left %d alive %s quiet %.0f" % [
		_options["play"], _options["skill"], _options.get("seed", "1"), _seconds - _plays_from,
		_to_coat, _shots, _lost, _was_hunted, left, _is_alive(), _quiet_for])


func _play_quiet() -> void:
	await _begin()
	var way: Array = LANE if _options["skill"] == "good" else [Vector2(7, -6), COAT]
	await _to_the_coat_and_out(way, &"crouch")
	_end()


func _play_water() -> void:
	await _begin()
	while _rang_at == INF and _seconds < _plays_from + 30.0:
		await _until(func() -> bool:
			if Story.state.flag(&"tin") == &"rung":
				_rang_at = _seconds
				return true
			_aim_at(MIDDLE + WATER_WALL, 0.35)
			return false, 30.0)
	_walker.let_go()
	var wait: float = 9.0 if _options["skill"] == "good" else 4.0
	await _wait(wait)
	await _to_the_coat_and_out([DOORWAY, Vector2(0, -5.5), COAT], &"")
	await _until(func() -> bool: return _quiet_for < INF, 60.0)
	_end()


func _to_the_coat_and_out(way: Array, pace: StringName) -> void:
	await _walk(way, pace, true)
	if _hunting() == 0:
		_to_coat = _seconds - _plays_from
		await _wait(1.5)
		await _walk(OUT, pace, true)
	if _hunting() > 0:
		await _fight(false)


func _play_fight() -> void:
	await _begin()
	await _fight(true)
	_end()


func _play_spray() -> void:
	_options["skill"] = "clumsy"
	await _begin()
	await _walk([Vector2(8.6, -6)], &"")
	await _fight(true)
	_end()


func _play_four() -> void:
	await _begin()
	_player().place(_at(FOUR[0]))
	for index: int in 3:
		var other: Player = preload("res://src/player/player.tscn").instantiate()
		other.set_multiplayer_authority(index + 2)
		_main.get_node(^"Players").add_child(other)
		other.set_process(false)
		other.set_physics_process(false)
		other.global_position = WorldOrigin.to_local(_at(FOUR[index + 1]))
		var health: float = Combat.player_health.settings.max_health
		Combat.player_health._roster.take_condition(
			index + 2, PlayerCondition.Kind.ALIVE, health, 0.0, true)
	await _fight(true)
	_end()


## Until none is left that would fight, or it is down.
func _fight(starts_it: bool) -> void:
	await _until(func() -> bool:
		_choose(starts_it)
		if _foe == null:
			_walker.cease_fire()
			_step_back(false)
			return _seconds > _foe_since + 20.0 or not _is_alive()
		_foe_since = _foe_since if _foe_since > 0.0 else _seconds
		_aim_at(_foe.get_world_position() + Vector3.UP * 0.72, 0.45)
		_step_back(_options["skill"] == "good" and _foe.state == MonsterStateId.Id.WINDUP and _off(_foe) < 3.6)
		return not _is_alive(), LONGEST_FIGHT)
	_let_go()
	_step_back(false)


## The nearest it can see; while it starts it, any, else what hunts it or
## comes.
func _choose(starts_it: bool) -> void:
	var space: PhysicsDirectSpaceState3D = _player().get_world_3d().direct_space_state
	var best: Monster = null
	for monster: Monster in _here():
		if monster.has_given_up() or not monster.damageable.is_alive():
			continue
		var is_wild: bool = starts_it or _hunting() > 0
		var there: Vector3 = WorldOrigin.to_local(monster.get_world_position() + Vector3.UP * 0.72)
		if not is_wild or WorldRay.is_blocked(space, WorldOrigin.to_local(_walker.eyes()), there):
			continue
		if best == null or _off(monster) < _off(best):
			best = monster
	if best != _foe:
		_foe = best
		_foe_since = _seconds


## Aims at `point` as well as its skill has it, off by a while at a time.
func _aim_at(point: Vector3, leeway: float) -> void:
	var skill: String = _options["skill"]
	if _seconds > _aim_until:
		_aim_until = _seconds + NEW_AIM_SECONDS
		_aim_off = Vector2(_rng.randfn(), _rng.randfn() * 0.6)
	var way: Vector3 = point - _walker.eyes()
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	var wide: float = SWAY[skill] + way.length() * tan(deg_to_rad(AIM[skill]))
	var wrong: Vector3 = point + (side * _aim_off.x + Vector3.UP * _aim_off.y) * wide
	_press(&"aim", true)
	var off: float = _walker.look_at_point(wrong)
	var burst: Vector2 = BURST[skill]
	var is_down: bool = fmod(_seconds, burst.x + burst.y) < burst.x
	var is_ready: bool = _seconds > _foe_since + REACTS[skill]
	var weapon: Weapon = _walker._weapon()
	_press(&"reload", weapon.ammo_in_magazine == 0)
	_press(&"fire", off * way.length() < leeway * 2.0 and is_down and is_ready and not weapon.is_reloading())


func _step_back(is_on: bool) -> void:
	_press(&"move_back", is_on)
