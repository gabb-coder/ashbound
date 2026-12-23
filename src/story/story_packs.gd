class_name StoryPacks
extends Node
## The yard's animals in the story, on the host: none is there until the
## story calls it. Each is one of the FetcherRoster's, by number, and there
## is never more than one of it. A called animal comes in out of every
## player's sight (PackCuePlace) and goes to look into what it heard, placing
## it no better than its ears would have; from there it acts only on what it
## senses. One still in the yard is not made again: beaten, it gets up and
## goes from where it is; one that never gave up joins in as it is. One that
## was killed never comes.
##
## A beaten one goes home and lies down (YieldState), and is taken away once
## no living player sees it or is near.
##
## With one living player it goes easier: they give up sooner
## (MonsterPacks.one_player), and only so many are up at once
## (PackCueSettings.most_at_once_alone), the rest waiting; those back at rest
## do not hold a place. Someone down still counts as living. While nobody is,
## nothing comes.

## Animal `number` has had enough and turns for home.
signal gave_up(number: int)

## What becomes of an animal (`fetcher.<number>` in the story's state).
const MET: StringName = &"met"
const HOME: StringName = &"home"
const KILLED: StringName = &"killed"
const STATE_KEY: String = "fetcher.%d"
## A called animal comes with this share of its health at the least.
const LEAST_SHARE: float = 0.05

@export var settings: PackCueSettings = preload("res://src/story/default_pack_cue.tres")

## Told of every animal (its number) that is met, home or killed, as it
## happens. Unless replaced, it writes that into the story's state.
var report: Callable = _tell_story
## Takes a number, returns what became of that animal so far.
var status_of: Callable = _ask_story
## Where the animals live; left null, wherever EnemySync puts monsters.
var packs: MonsterPacks

var _waiting: Array[PackCue] = []
## The called animals that are here and not dead, by number.
var _here: Dictionary[int, Monster] = {}
## When each of those back at rest came back to it, on the clock.
var _calm_since: Dictionary[int, float] = {}
## Seconds of physics this has run.
var _clock: float = 0.0
var _last_busy: float = 0.0
var _look_in: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _exit_tree() -> void:
	var container: MonsterPacks = _container()
	if container != null:
		container.one_player = false


func _physics_process(delta: float) -> void:
	var container: MonsterPacks = _container()
	if container == null or not NetRole.is_host(self):
		return
	_clock += delta
	var living: int = _watch().players(true).size()
	container.one_player = living == 1
	_follow_all()
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = settings.look_seconds
		_take_away_unseen()
	if container.baker.is_ready() and living > 0:
		_call_next(living == 1)
	if not is_quiet():
		_last_busy = _clock


## Host: the animals `roster_numbers` of den `den_index` heard something at
## `ring_position` (canonical), and come `delay` s from now, with
## `health_share` of their health (0 to 1). Those killed, or on their way
## already, are left out.
func call_pack(
	den_index: int, ring_position: Vector3, roster_numbers: PackedInt32Array,
	health_share: float = 1.0, delay: float = 0.0
) -> void:
	for number: int in roster_numbers:
		if _waiting.any(func(cue: PackCue) -> bool: return cue.number == number):
			continue
		if status_of.call(number) != KILLED:
			_waiting.append(PackCue.new(
				number, den_index, ring_position, clampf(health_share, LEAST_SHARE, 1.0), _clock + delay
			))


## How many have been called and have yet to come.
func waiting_count() -> int:
	return _waiting.size()


## Whether every animal called so far is dead, taken away, beaten (wherever
## it is), or back at rest for calm_seconds. One whose time to come is up but
## is held back counts; one called for later does not.
func is_quiet() -> bool:
	if _waiting.any(func(cue: PackCue) -> bool: return cue.due_at <= _clock):
		return false
	return _busy_count() == 0


## For how long it has been quiet, s.
func quiet_for() -> float:
	return _clock - _last_busy if is_quiet() else 0.0


## Animal `number` where it is in the yard, or null.
func get_animal(number: int) -> Monster:
	if not is_instance_valid(_here.get(number)):
		return null
	return _here[number]


## Host: everyone has fallen. The living go home healed, and nothing that
## was still to come does.
func send_home_all() -> void:
	_waiting.clear()
	if not NetRole.is_host(self):
		return
	for number: int in _here:
		var monster: Monster = get_animal(number)
		if monster == null or not monster.damageable.is_alive():
			continue
		_container().enemy_sync().set_health(monster, monster.archetype.max_health)
		if monster.state != MonsterStateId.Id.YIELD:
			monster.set_state(MonsterStateId.Id.YIELD)


## Takes note of who has died, gone, or come back to rest.
func _follow_all() -> void:
	for number: int in _here.keys():
		var monster: Monster = get_animal(number)
		if monster == null or not monster.damageable.is_alive():
			_forget(number)
			if monster != null:
				report.call(number, KILLED)
		elif monster.state != MonsterStateId.Id.ROAM:
			_calm_since.erase(number)
		elif not _calm_since.has(number):
			_calm_since[number] = _clock


func _take_away_unseen() -> void:
	var watch: PackCueWatch = _watch()
	for number: int in _here.keys():
		var monster: Monster = get_animal(number)
		var is_down: bool = (
			monster.state == MonsterStateId.Id.YIELD
			and monster.state_aux == MonsterStateId.YIELD_LYING
		)
		if is_down and not watch.is_minded(monster):
			_forget(number)
			_container().enemy_sync().despawn(monster)
			report.call(number, HOME)


## Has the first animal that is due and may come do so: one a tick, so that
## looking for a place never holds a frame up for a whole pack.
func _call_next(alone: bool) -> void:
	for cue: PackCue in _waiting:
		if cue.due_at > _clock:
			continue
		if status_of.call(cue.number) == KILLED:
			_waiting.erase(cue)
			return
		var monster: Monster = get_animal(cue.number)
		var joins: bool = monster != null and not monster.has_given_up()
		if alone and not joins and _busy_count() >= settings.most_at_once_alone:
			continue
		if monster == null:
			_bring_in(cue)
		elif not _rouse(monster, cue):
			continue
		_waiting.erase(cue)
		return


## Whether `monster`, still in the yard, could answer `cue` now: not while it
## is being knocked about.
func _rouse(monster: Monster, cue: PackCue) -> bool:
	if not monster.has_given_up():
		if monster.state == MonsterStateId.Id.ROAM:
			_send(monster, cue.ring_position)
		return true
	if monster.state != MonsterStateId.Id.YIELD:
		return false
	var health: float = monster.archetype.max_health * cue.health_share
	_container().enemy_sync().set_health(monster, health)
	_send(monster, cue.ring_position)
	report.call(cue.number, MET)
	return true


func _bring_in(cue: PackCue) -> void:
	var container: MonsterPacks = _container()
	var at: Vector3 = _watch().place_for(cue.den_index, cue.ring_position)
	if not at.is_finite():
		push_warning("Animal %d has no way to %s" % [cue.number, cue.ring_position])
		return
	var facing: float = MonsterMotor.yaw_of(cue.ring_position - at)
	var health: float = container.archetype.max_health * cue.health_share
	var monster: Monster = container.enemy_sync().spawn(
		container.archetype.id, cue.den_index, at, facing, cue.number, health
	)
	if monster == null:
		return
	_here[cue.number] = monster
	monster.gave_up.connect(gave_up.emit.bind(cue.number))
	_send(monster, cue.ring_position)
	report.call(cue.number, MET)


## `monster` goes to look into what it heard at `ring`, misplaced as a sound
## that far off is.
func _send(monster: Monster, ring: Vector3) -> void:
	var distance: float = monster.get_world_position().distance_to(ring)
	var off: Vector3 = NoiseRules.misplacement(distance, _rng, monster.archetype.perception)
	monster.set_state(MonsterStateId.Id.INVESTIGATE, ring + off, Percept.Kind.THREAT)


## How many are here and neither beaten nor back at rest for calm_seconds.
func _busy_count() -> int:
	var busy: int = 0
	for number: int in _here:
		var monster: Monster = get_animal(number)
		if monster == null or monster.has_given_up():
			continue
		# One not at rest has yet to come back to it.
		if _clock - _calm_since.get(number, INF) < settings.calm_seconds:
			busy += 1
	return busy


func _forget(number: int) -> void:
	_here.erase(number)
	_calm_since.erase(number)


func _watch() -> PackCueWatch:
	return PackCueWatch.new(settings, _container())


func _container() -> MonsterPacks:
	return packs if is_instance_valid(packs) else Combat.enemies.get_container()


static func _tell_story(number: int, status: StringName) -> void:
	Story.change({StringName(STATE_KEY % number): status})


static func _ask_story(number: int) -> StringName:
	return Story.state.flag(StringName(STATE_KEY % number))
