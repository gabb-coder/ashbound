class_name PackCueHerd
extends RefCounted
## The called animals that are in the yard and not dead, by their numbers
## (FetcherRoster), and which of them are up: neither beaten nor back at rest
## for a while. StoryPacks keeps it. Times are on StoryPacks' clock, s.
##
## One that lives where it is (StoryStandingPack) was called by nobody: it
## stands about, goes to what it hears, and digs, all without being up. It is
## up only while it has a player to hunt.

## What one that lives there does when it has.
const HUNTING: Array[int] = [
	MonsterStateId.Id.HOWL, MonsterStateId.Id.HUNT, MonsterStateId.Id.WINDUP,
	MonsterStateId.Id.STRIKE, MonsterStateId.Id.RECOVER, MonsterStateId.Id.STAGGER,
]

var _here: Dictionary[int, Monster] = {}
## When each of those back at rest came back to it.
var _calm_since: Dictionary[int, float] = {}
var _lives_here: Dictionary[int, bool] = {}


func add(number: int, monster: Monster, lives_here: bool = false) -> void:
	_here[number] = monster
	if lives_here:
		_lives_here[number] = true


func forget(number: int) -> void:
	_here.erase(number)
	_calm_since.erase(number)
	_lives_here.erase(number)


func numbers() -> Array[int]:
	return _here.keys()


## Animal `number`, or null when it is not here.
func get_animal(number: int) -> Monster:
	if not is_instance_valid(_here.get(number)):
		return null
	return _here[number]


## Takes note at `now` of who has gone, and who has come back to rest or got
## up from it. Returns the numbers of those found dead, forgotten from now on.
func follow(now: float) -> PackedInt32Array:
	var dead: PackedInt32Array = PackedInt32Array()
	for number: int in numbers():
		var monster: Monster = get_animal(number)
		if monster == null:
			forget(number)
		elif not monster.damageable.is_alive():
			forget(number)
			dead.append(number)
		elif monster.state != MonsterStateId.Id.ROAM:
			_calm_since.erase(number)
		elif not _calm_since.has(number):
			_calm_since[number] = now
	return dead


## Whether animal `number` is here at `now` and neither beaten nor back at
## rest for `calm_seconds`.
func is_up(number: int, now: float, calm_seconds: float) -> bool:
	var monster: Monster = get_animal(number)
	if monster == null or monster.has_given_up():
		return false
	if _lives_here.has(number):
		return HUNTING.has(monster.state)
	# One sent off since follow() is up from that moment.
	if monster.state != MonsterStateId.Id.ROAM:
		return true
	return now - _calm_since.get(number, INF) < calm_seconds


func count_up(now: float, calm_seconds: float) -> int:
	var up: int = 0
	for number: int in _here:
		up += 1 if is_up(number, now, calm_seconds) else 0
	return up
