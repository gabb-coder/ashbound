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
## (PackCueSettings.most_at_once_alone), the rest waiting; one back at rest
## holds no place, and called again it waits for one like any other. Someone
## down still counts as living. While nobody is, nothing comes.

## The players have beaten animal `number`: it turns for home. Not raised for
## those send_home_all() sends.
signal gave_up(number: int)

## Every place's animals are in it: the yard's, and those of each site.
const GROUP: StringName = &"story_packs"
## What becomes of an animal (`fetcher.<number>` in the story's state).
const MET: StringName = &"met"
const HOME: StringName = &"home"
const KILLED: StringName = &"killed"
const STATE_KEY: String = "fetcher.%d"
## A called animal comes with this share of its health at the least.
const LEAST_SHARE: float = 0.05

## Where they live, for the story to call them by (StoryDirectorPack.site):
## empty for the yard, &"farm" for Cold Acre.
@export var site: StringName = &""
@export var settings: PackCueSettings = preload("res://src/story/default_pack_cue.tres")

## Told of every animal (its number) that is met, home or killed, as it
## happens. Unless replaced, it writes that into the story's state.
var report: Callable = _tell_story
## Takes a number, returns what became of that animal so far.
var status_of: Callable = _ask_story
## Where the animals live; left null, wherever EnemySync puts monsters.
var packs: MonsterPacks

var _waiting: Array[PackCue] = []
## The called animals that are here and not dead.
var _herd: PackCueHerd = PackCueHerd.new()
## Seconds of physics this has run.
var _clock: float = 0.0
var _last_busy: float = 0.0
## While send_home_all() is at it.
var _sending_home: bool = false
var _look_in: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	add_to_group(GROUP)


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
	for number: int in _herd.follow(_clock):
		report.call(number, KILLED)
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = settings.look_seconds
		_take_away_unseen()
	# One that is due breaks the quiet even if nothing comes of it.
	var was_quiet: bool = is_quiet()
	if container.baker.is_ready() and living > 0:
		_call_next(living == 1)
	if not (was_quiet and is_quiet()):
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
	return _herd.get_animal(number)


## Host: `monster`, of `packs`, is animal `number` from now on. One that
## `lives_here` is met once it has a player to hunt, and busy only while it does.
func adopt(number: int, monster: Monster, lives_here: bool = false) -> void:
	_herd.add(number, monster, lives_here)
	monster.gave_up.connect(_on_gave_up.bind(number))
	if lives_here:
		monster.state_entered.connect(
			func(state: int, _at: float, _param: Vector3, _aux: int, _late: float) -> void:
				if PackCueHerd.HUNTING.has(state) and status_of.call(number) != MET:
					report.call(number, MET))


## Host: animal `number` is taken away; nothing has become of it.
func release(number: int) -> void:
	var monster: Monster = get_animal(number)
	_herd.forget(number)
	if monster != null:
		_container().enemy_sync().despawn(monster)


## Whether animal `number` is up: here, not beaten, and not at rest.
func is_busy(number: int) -> bool:
	return _herd.is_up(number, _clock, settings.calm_seconds)


## Host: everyone has fallen, or the chapter is over. The living go home
## healed, and nothing that was still to come does.
func send_home_all() -> void:
	_waiting.clear()
	if not NetRole.is_host(self):
		return
	_sending_home = true
	for number: int in _herd.numbers():
		var monster: Monster = get_animal(number)
		if monster == null or not monster.damageable.is_alive():
			continue
		_container().enemy_sync().set_health(monster, monster.archetype.max_health)
		if YieldState.is_down(monster):
			# One getting up goes home once it is up.
			monster.give_up()
		elif monster.state != MonsterStateId.Id.YIELD:
			monster.set_state(MonsterStateId.Id.YIELD)
	_sending_home = false


func _take_away_unseen() -> void:
	var watch: PackCueWatch = _watch()
	for number: int in _herd.numbers():
		var monster: Monster = get_animal(number)
		var is_down: bool = (
			monster.state == MonsterStateId.Id.YIELD
			and monster.state_aux == MonsterStateId.YIELD_LYING
		)
		if is_down and not watch.is_minded(monster):
			release(number)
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
		var is_up: bool = is_busy(cue.number)
		if alone and not is_up and _busy_count() >= settings.most_at_once_alone:
			continue
		if monster == null:
			_bring_in(cue)
		elif not _rouse(monster, cue):
			continue
		_waiting.erase(cue)
		return


## Whether `monster`, still in the yard, could answer `cue` now: a beaten one
## not while it is being knocked about or lying down (YieldState.rouse).
func _rouse(monster: Monster, cue: PackCue) -> bool:
	if not monster.has_given_up():
		if monster.state == MonsterStateId.Id.ROAM:
			_send(monster, cue)
		return true
	if not YieldState.rouse(monster, cue.heard_by(monster, _rng)):
		return false
	var health: float = monster.archetype.max_health * cue.health_share
	_container().enemy_sync().set_health(monster, health)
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
	var monster: Monster = container.spawn_here(cue.den_index, at, facing, cue.number, health)
	if monster == null:
		return
	adopt(cue.number, monster)
	_send(monster, cue)
	report.call(cue.number, MET)


## `monster`, called by `cue`, goes to look into what it heard.
func _send(monster: Monster, cue: PackCue) -> void:
	var heard_at: Vector3 = cue.heard_by(monster, _rng)
	monster.set_state(MonsterStateId.Id.INVESTIGATE, heard_at, Percept.Kind.THREAT)


## How many are up: neither beaten nor back at rest for calm_seconds.
func _busy_count() -> int:
	return _herd.count_up(_clock, settings.calm_seconds)


func _watch() -> PackCueWatch:
	return PackCueWatch.new(settings, _container())


func _container() -> MonsterPacks:
	return packs if is_instance_valid(packs) else Combat.enemies.get_container()


func _on_gave_up(number: int) -> void:
	if not _sending_home:
		gave_up.emit(number)


static func _tell_story(number: int, status: StringName) -> void:
	Story.change({StringName(STATE_KEY % number): status})


static func _ask_story(number: int) -> StringName:
	return Story.state.flag(StringName(STATE_KEY % number))
