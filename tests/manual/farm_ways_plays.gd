extends "res://tests/manual/farm_film_acre_plays.gd"
## What farm_ways.gd's player can be told to do (--play=NAME), good or clumsy:
##
##   quiet   from the kitchen to the coat, crouched, then out by the gate to
##           the note: good along the south wall, clumsy straight across
##   water   rings the water house from the doorway first, and walks
##   fight   fights from the doorway: good in bursts, stepping back from a
##           windup; clumsy with the trigger held down, standing still
##   spray   stands in the doorway with the trigger held down from the start
##   four    four stand in the yard and one of them shoots; the health lost
##           is that of all four together

const Report := preload("res://tests/manual/farm_ways.gd")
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
const LONGEST_FIGHT: float = 75.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _foe: Monster
var _foe_since: float = 0.0
var _aim_off: Vector2 = Vector2.ZERO
var _aim_until: float = 0.0


func _ways() -> Report:
	return film as Report


func _begin() -> void:
	_rng.seed = int(film.options.get("seed", "1"))
	film.get_player().place(film.place_of(KITCHEN) + Vector3.UP * 0.15)
	Story.change({StoryState.STEP: &"tile_yard", &"tin": &"silent"})
	await wait(1.0)
	film.plays_from = film.seconds
	Story.change({&"cue.sheet": StoryCue.FIRED, &"cue.sheet.at": NetManager.session_time() + 4.0})


func play_quiet() -> void:
	await _begin()
	var way: Array = LANE if film.options["skill"] == "good" else [Vector2(7, -6), COAT]
	await _to_the_coat_and_out(way, &"crouch")
	_ways().report()


func play_water() -> void:
	await _begin()
	while _ways().rang_at == INF and film.seconds < film.plays_from + 30.0:
		await until(func() -> bool:
			if Story.state.flag(&"tin") == &"rung":
				_ways().rang_at = film.seconds
				return true
			_aim_at(film.MIDDLE + WATER_WALL, 0.35)
			return false, 30.0)
	film.walker.let_go()
	var pause: float = 9.0 if film.options["skill"] == "good" else 4.0
	await wait(pause)
	await _to_the_coat_and_out([DOORWAY, Vector2(0, -5.5), COAT], &"")
	await until(func() -> bool: return _ways().quiet_for < INF, 60.0)
	_ways().report()


func _to_the_coat_and_out(way: Array, pace: StringName) -> void:
	await _walk(way, pace, true)
	if film.hunting() == 0:
		_ways().to_coat = film.seconds - film.plays_from
		await wait(1.5)
		await _walk(OUT, pace, true)
	if film.hunting() > 0:
		await _fight(false)


func play_fight() -> void:
	await _begin()
	await _fight(true)
	_ways().report()


func play_spray() -> void:
	film.options["skill"] = "clumsy"
	await _begin()
	await _walk([Vector2(8.6, -6)], &"")
	await _fight(true)
	_ways().report()


func play_four() -> void:
	await _begin()
	film.get_player().place(film.place_of(FOUR[0]))
	for index: int in 3:
		var other: Player = preload("res://src/player/player.tscn").instantiate()
		other.set_multiplayer_authority(index + 2)
		film.main.get_node(^"Players").add_child(other)
		other.set_process(false)
		other.set_physics_process(false)
		other.global_position = WorldOrigin.to_local(film.place_of(FOUR[index + 1]))
		var health: float = Combat.player_health.settings.max_health
		Combat.player_health._roster.take_condition(
			index + 2, PlayerCondition.Kind.ALIVE, health, 0.0, true)
	await _fight(true)
	_ways().report()


## Until none is left that would fight, or it is down.
func _fight(starts_it: bool) -> void:
	await until(func() -> bool:
		_choose(starts_it)
		if _foe == null:
			film.walker.cease_fire()
			_step_back(false)
			return film.seconds > _foe_since + 20.0 or not film.is_alive()
		_foe_since = _foe_since if _foe_since > 0.0 else film.seconds
		_aim_at(_foe.get_world_position() + Vector3.UP * 0.72, 0.45)
		_step_back(film.options["skill"] == "good" and _foe.state == MonsterStateId.Id.WINDUP and film.distance_to(_foe) < 3.6)
		return not film.is_alive(), LONGEST_FIGHT)
	_let_go()
	_step_back(false)


## The nearest it can see; while it starts it, any, else what hunts it or
## comes.
func _choose(starts_it: bool) -> void:
	var space: PhysicsDirectSpaceState3D = film.get_player().get_world_3d().direct_space_state
	var best: Monster = null
	for monster: Monster in film.here():
		if monster.has_given_up() or not monster.damageable.is_alive():
			continue
		var is_wild: bool = starts_it or film.hunting() > 0
		var there: Vector3 = WorldOrigin.to_local(monster.get_world_position() + Vector3.UP * 0.72)
		if not is_wild or WorldRay.is_blocked(space, WorldOrigin.to_local(film.walker.eyes()), there):
			continue
		if best == null or film.distance_to(monster) < film.distance_to(best):
			best = monster
	if best != _foe:
		_foe = best
		_foe_since = film.seconds


## Aims at `point` as well as its skill has it, off by a while at a time.
func _aim_at(point: Vector3, leeway: float) -> void:
	var skill: String = film.options["skill"]
	if film.seconds > _aim_until:
		_aim_until = film.seconds + NEW_AIM_SECONDS
		_aim_off = Vector2(_rng.randfn(), _rng.randfn() * 0.6)
	var way: Vector3 = point - film.walker.eyes()
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	var wide: float = SWAY[skill] + way.length() * tan(deg_to_rad(AIM[skill]))
	var wrong: Vector3 = point + (side * _aim_off.x + Vector3.UP * _aim_off.y) * wide
	_press(&"aim", true)
	var off: float = film.walker.look_at_point(wrong)
	var burst: Vector2 = BURST[skill]
	var is_down: bool = fmod(film.seconds, burst.x + burst.y) < burst.x
	var is_ready: bool = film.seconds > _foe_since + REACTS[skill]
	var weapon: Weapon = film.walker._weapon()
	_press(&"reload", weapon.ammo_in_magazine == 0)
	_press(&"fire", off * way.length() < leeway * 2.0 and is_down and is_ready and not weapon.is_reloading())


func _step_back(is_on: bool) -> void:
	_press(&"move_back", is_on)
