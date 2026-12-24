extends RefCounted
## For story_walkthrough.gd and story_acre_smoke.gd: how a player goes about
## what Chapter 2 asks, one tick at a time, with the keys and the mouse of
## story_walkthrough_player.gd. Over the hills it follows places.tres; in the
## farm it goes by corners known to be clear.
##
## `way`: "" does what the order says, with some care; "run" sprints all the
## way, past the fallen man and through the yard, and takes no care; "note"
## goes from the ledge to the note first and searches the house after it; "fall" lets the animals of the yard have it, once;
## "kill" shoots all of them first, the beaten too as long as it sees them;
## "still" does not move in the wind.

const PLACES: String = "res://src/story/content/ch2/places.tres"
## Where the farm's frame has its middle, canonical, m.
const FARM: Vector3 = Vector3(-620.0, 14.0, -600.0)
## Further east of it than this it comes from the ledge, m.
const OUTSIDE: float = 22.0
## A corner, or the goal, is reached this near, m.
const CORNER: float = 0.8
## In the farm: its north door is a metre wide.
const FARM_CORNER: float = 0.2
const THERE: float = 0.5
## It passes every Standing Man on the right, so far from him, m.
const PAST: float = 1.8
## Farm frame, m. From the ledge to the kitchen, by the north door, which it
## takes in the middle: its step holds up whoever brushes the wall there.
const TO_HOUSE: Array[Vector3] = [
	Vector3(24.0, 0.0, -14.5), Vector3(9.5, 0.0, -15.0), Vector3(9.5, 0.0, -10.3),
]
const BY_HOOKS: Vector3 = Vector3(13.6, 0.0, -9.4)
## From the kitchen out by the west doorway, where the water house can be hit.
const TO_YARD: Array[Vector3] = [Vector3(9.6, 0.0, -9.4), Vector3(9.6, 0.0, -6.0)]
const AT_DOORWAY: Vector3 = Vector3(8.0, 0.0, -6.0)
const IN_DOORWAY: float = 8.6
const BY_COAT: Vector3 = Vector3(-10.6, 0.0, -6.0)
const IN_YARD: Vector3 = Vector3(-4.0, 0.0, -7.0)
const IN_THE_AIR: Vector3 = Vector3(0.0, 30.0, -30.0)
const WATER_HOUSE: Vector3 = Vector3(-30.6, 2.1, -13.0)
## Along the drag marks, and round by the track for whoever comes from the ledge.
const TO_NOTE: Array[Vector3] = [Vector3(-4.0, 0.0, 2.0), Vector3(8.0, 0.0, 14.0)]
const TO_NOTE_ROUND: Array[Vector3] = [Vector3(68.0, 0.0, 2.0), Vector3(45.0, 0.0, 14.0)]
const BY_NOTE: Vector3 = Vector3(23.2, 0.0, 26.8)
const AWAY: Array[Vector3] = [
	Vector3(45.0, 0.0, 14.0), Vector3(70.0, 0.0, -1.0), Vector3(80.0, 0.0, -11.0),
]
const ON: Vector3 = Vector3(148.0, 0.0, -30.0)
## How long it shoots at the tin at most, and waits for them to go there, s.
const RING_SECONDS: float = 8.0
const LET_THEM_GO: float = 9.0
const HILL_MEN: Array[StringName] = [
	&"man.one", &"man.two", &"man.three", &"man.four", &"man.five", &"man.ledge",
]

var way: String = ""
var has_fallen: bool = false

var _walker: RefCounted
var _work: RefCounted
var _places: ChapterPlaces = load(PLACES)
var _goal: String = ""
var _corners: Array[Vector3] = []
## The next of HILL_MEN.
var _next_man: int = 0
var _ringing_since: float = INF
var _rang_at: float = INF


func _init(walker: RefCounted, work: RefCounted) -> void:
	_walker = walker
	_work = work


## It has been put down somewhere else: the way there begins again.
func begin_again() -> void:
	_goal = ""


func play(step: StringName) -> void:
	_walker.finds_ways = false
	_walker.crouch(false)
	if way == "run":
		_walker.sprint(true)
		if step in [&"walk_out", &"fallen_man", &"uphill"]:
			_go_over_the_hills(HILL_MEN.size())
			return
	match step:
		&"walk_out":
			_go_over_the_hills(3)
		&"fallen_man":
			_work.hold("raise.three")
		&"uphill":
			_go_over_the_hills(HILL_MEN.size())
		&"house" when way == "note" and not _has_read():
			_read_note()
		&"house":
			if _go("hooks", _to_house(), BY_HOOKS):
				_walker.look_at_point(_places.at[&"hooks"] + Vector3.UP * 1.2)
		&"tile_yard":
			_cross_the_yard()
		&"marks":
			_read_note()
		&"wind" when way != "still":
			_walker.sprint(true)
			var corners: Array[Vector3] = AWAY
			if _frame(_walker.at()).x > AWAY[1].x:
				corners = [AWAY[2]]
			_go("on", corners, ON)
		_:
			_walker.let_go()


## Shoots who is_target() says. False for nobody to shoot.
func fight() -> bool:
	return not waits_to_fall() and _work.fight(is_target)


## Whether `monster` (alive) is to be shot: whoever hunts it. The rest are left
## alone, unless it has come to kill them.
func is_target(monster: Monster) -> bool:
	if way == "kill" and Story.state.flag(&"step") == &"tile_yard":
		return true
	return PackCueHerd.HUNTING.has(monster.state) and not monster.has_given_up()


## Whether it lets the animals have it now.
func waits_to_fall() -> bool:
	return way == "fall" and not has_fallen and Story.state.flag(&"step") == &"tile_yard"


## On through the men, up to but not with number `before`.
func _go_over_the_hills(before: int) -> void:
	_walker.sprint(true)
	# After falling it starts again from the last one that is behind it.
	if _goal != "hills":
		_goal = "hills"
		_next_man = _man_ahead()
	if _next_man < before and _walker.go_to(_beside(_next_man), CORNER):
		_next_man += 1
	elif _next_man >= before:
		_walker.go_to(_beside(before - 1), CORNER)


## Beside man number `index`, where the way on does not lead through him.
func _beside(index: int) -> Vector3:
	var from: Vector3 = _places.start[0] if index == 0 else _places.at[HILL_MEN[index - 1]]
	var way: Vector3 = _places.at[HILL_MEN[index]] - from
	return _places.at[HILL_MEN[index]] + way.cross(Vector3.UP).normalized() * PAST


## The first of the men that is not further back than where it stands.
func _man_ahead() -> int:
	var nearest: int = 0
	for index: int in HILL_MEN.size():
		var away: float = _walker.at().distance_to(_places.at[HILL_MEN[index]])
		if away < _walker.at().distance_to(_places.at[HILL_MEN[nearest]]):
			nearest = index
	var is_start: bool = nearest == 0 and _walker.at().z > _places.at[HILL_MEN[0]].z
	return 0 if is_start else mini(nearest + 1, HILL_MEN.size() - 1)


func _cross_the_yard() -> void:
	if waits_to_fall():
		if _go("fall", _to_yard(), IN_YARD):
			# They are blind: they have to be told that somebody is there.
			_walker.shoot(_walker.eyes() + IN_THE_AIR)
	elif way == "kill" and _living() > 0:
		if _go("doorway", _to_yard(), AT_DOORWAY):
			_walker.let_go()
	elif way == "run" or _has_rung():
		_walker.crouch(way != "run")
		if _go("coat", _to_yard(), BY_COAT):
			_work.hold("look.coat")


## From the doorway, and waits until they have gone there.
func _has_rung() -> bool:
	if way == "kill" or _rang_at != INF:
		return NetManager.local_time() >= _rang_at + LET_THEM_GO or way == "kill"
	if not _go("doorway", _to_yard(), AT_DOORWAY):
		return false
	var now: float = NetManager.local_time()
	if _ringing_since == INF:
		_ringing_since = now
	if Story.state.flag(&"tin") == &"rung" or now >= _ringing_since + RING_SECONDS:
		_walker.cease_fire()
		_rang_at = now
		return false
	_walker.shoot(FARM + WATER_HOUSE)
	return false


func _has_read() -> bool:
	return Story.state.flag(&"note.tag") == &"read"


## Once: the story may still have something to say before it goes on.
func _read_note() -> void:
	if _has_read():
		_walker.let_go()
	elif _go("note", TO_NOTE_ROUND if _is_outside() else TO_NOTE, BY_NOTE):
		_walker.sprint(false)
		_work.hold("read.tag")


## Nothing, for whoever is out of the house already or in its doorway.
func _to_yard() -> Array[Vector3]:
	var none: Array[Vector3] = []
	return none if _frame(_walker.at()).x < IN_DOORWAY else _to_house() + TO_YARD


## Nothing, for whoever is in the farm already.
func _to_house() -> Array[Vector3]:
	var none: Array[Vector3] = []
	return TO_HOUSE if _is_outside() else none


## Walks to `at` by `corners`, all in the farm's frame. True once there.
func _go(goal: String, corners: Array[Vector3], at: Vector3) -> bool:
	if _goal != goal:
		_goal = goal
		_corners = corners.duplicate()
	while not _corners.is_empty() and _walker.go_to(FARM + _corners[0], FARM_CORNER):
		_corners.remove_at(0)
	return _corners.is_empty() and _walker.go_to(FARM + at, THERE)


func _is_outside() -> bool:
	return _frame(_walker.at()).x > OUTSIDE


func _living() -> int:
	return Combat.enemies.get_monsters().filter(func(monster: Monster) -> bool:
		return monster.damageable.is_alive() and not monster.has_given_up()).size()


static func _frame(at: Vector3) -> Vector3:
	return at - FARM
