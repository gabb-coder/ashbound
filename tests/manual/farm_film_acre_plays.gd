extends RefCounted
## What the player in farm_film_acre.gd can be told to do (--play=NAME), and
## the steps it is made of.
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

const Film := preload("res://tests/manual/farm_film_acre.gd")
const LEDGE: Vector2 = Vector2(75, -5)
const NORTH_DOOR: Vector2 = Vector2(9.5, -14.5)
## From where the doorway's middle is on the line to the water house.
const KITCHEN: Vector2 = Vector2(9.8, -5.7)
const DOORWAY: Vector2 = Vector2(6.6, -6)
const COAT: Vector2 = Vector2(-11.2, -5.2)
const GATE: Vector2 = Vector2(-4, 3.5)
const TAG: Vector2 = Vector2(22, 28)
## Beside the west doorway, seen from inside: no tin.
const HOUSE_WALL: Vector3 = Vector3(8.0, 1.6, -4.2)
const WATER_WALL: Vector3 = Vector3(-30.5, 1.9, -13.4)
const BARN_WALL: Vector3 = Vector3(5, 2.5, 26)

var film: Film


func _init(for_film: Film) -> void:
	film = for_film


func play_careful() -> void:
	await _into_the_kitchen()
	await _ring(WATER_WALL)
	await until(func() -> bool: return film.digging() == 3, 14.0)
	film.note("they_dig", "n=%d" % film.digging())
	await _walk([DOORWAY, Vector2(0, -5.5), COAT], &"")
	await wait(1.5)
	film.note("coat_seen")
	await _walk([Vector2(-6, 0), GATE, Vector2(7, 13), TAG], &"")
	film.note("at_the_note")
	await wait(6.0)


func play_miss() -> void:
	await _into_the_kitchen()
	await _ring(HOUSE_WALL)
	await until(func() -> bool: return film.hunting() > 0, 10.0)
	await _defend()


func _into_the_kitchen() -> void:
	await _walk([Vector2(38, 3), Vector2(27, -14)], &"")
	await _walk([NORTH_DOOR + Vector2(0, -2.5)], &"crouch")
	# The animals' map has no way through this door. Crouched, its step can
	# stop one dead (GroundFollower): one stride over it upright.
	film.walker.is_straight = true
	await _walk([Vector2(9.5, -12.5)], &"crouch", false, 0.15)
	await _walk([Vector2(9.5, -10.6)], &"")
	await _walk([Vector2(9.5, -9), KITCHEN], &"crouch")
	film.walker.is_straight = false
	await wait(1.5)


func play_ring() -> void:
	await wait(4.0)
	await _ring(BARN_WALL)
	await until(func() -> bool: return film.digging() == 3, 20.0)
	film.note("they_dig", "n=%d" % film.digging())
	await wait(38.0)


## In from the yard by the west doorway, over its step.
func play_in() -> void:
	film.get_player().place(film.place_of(Vector2(4, -6)))
	await _walk([KITCHEN], &"crouch")
	film.note("inside")


func play_walk() -> void:
	await _to_the_doorway()
	await _walk([DOORWAY, Vector2(0, -5.5), COAT], &"", true)
	await _defend()


func play_crouch() -> void:
	await _to_the_doorway()
	await _walk([DOORWAY, Vector2(0, -5.5), COAT], &"crouch", true)
	await _defend()


func play_sprint() -> void:
	await _to_the_doorway()
	await _walk([DOORWAY, Vector2(0, -5.5), COAT], &"sprint")
	# As long as one holds E at the coat.
	await wait(1.5)
	film.note("coat_seen")
	await _walk([GATE, Vector2(7, 13), TAG], &"sprint")
	film.note("at_the_note")
	await _walk([Vector2(38, 6), LEDGE], &"sprint")
	await wait(5.0)


func play_wind() -> void:
	await _in_the_wind(false)


func play_rash() -> void:
	await _in_the_wind(true)


func _in_the_wind(is_rash: bool) -> void:
	film.animals.get_animal(8).give_up()
	film.animals.get_animal(8).set_state(MonsterStateId.Id.YIELD)
	await wait(4.0)
	film.note("wind")
	film.gusts.plan(film.seconds)
	film.animals.call_pack(0, film.MIDDLE + Vector3(-2, 0, 28), film.NUMBERS, 0.75)
	await wait(9.0)
	if is_rash:
		await until(func() -> bool: return film.here().any(func(monster: Monster) -> bool:
			return monster.state_aux == MonsterStateId.DIG_LISTENING and monster.state == MonsterStateId.Id.DIG), 30.0)
	# As one leaves by the marks: past the barn's corner to the gate and back.
	for goal: Vector2 in [Vector2(8, 14), Vector2(0, 6), Vector2(20, 12), Vector2(38, 6), LEDGE]:
		await until(func() -> bool:
			var may_go: bool = is_rash or film.seconds < film.gusts.ends_at + 0.2
			_press(&"sprint", is_rash)
			_press(&"crouch", false)
			if not may_go or not film.is_alive():
				film.walker.let_go()
				return not film.is_alive()
			return film.walker.go_to(film.place_of(goal), 1.0))
		film.note("passes", "at=%.0f,%.0f" % [goal.x, goal.y])
	_let_go()


func play_fight() -> void:
	await wait(2.0)
	await _defend(90.0)


func _to_the_doorway() -> void:
	film.get_player().place(film.place_of(KITCHEN) + Vector3.UP * 0.15)
	await wait(2.0)


## Walks from point to point (farm frame) with `pace` held. With `wary` it
## stops once something hunts it.
func _walk(points: Array, pace: StringName, wary: bool = false, near: float = 0.6) -> void:
	for point: Vector2 in points:
		await until(func() -> bool:
			if not film.is_alive() or (wary and film.hunting() > 0):
				return true
			if pace != &"":
				_press(pace, true)
			return film.walker.go_to(film.place_of(point), near))
	_let_go()


## Shoots once at `there` (farm frame), when its sights are on it.
func _ring(there: Vector3) -> void:
	var before: int = film.shots
	await until(func() -> bool:
		film.walker.shoot(film.MIDDLE + there)
		return film.shots > before, 6.0)
	film.walker.let_go()


## Shoots what hunts it, nearest first, until it is over.
func _defend(seconds: float = 45.0) -> void:
	var by_itself: bool = seconds > 60.0
	await until(func() -> bool:
		var worst: Monster = null
		for monster: Monster in film.here():
			var is_foe: bool = not monster.has_given_up() and monster.damageable.is_alive()
			var is_near: bool = by_itself or monster.state in PackCueHerd.HUNTING
			if is_foe and is_near and (worst == null or film.distance_to(monster) < film.distance_to(worst)):
				worst = monster
		if worst == null:
			film.walker.cease_fire()
		else:
			film.walker.shoot(worst.get_world_position() + Vector3.UP * 0.75)
		return not film.is_alive() or film.here().all(func(m: Monster) -> bool:
			return m.has_given_up() or not m.damageable.is_alive()), seconds)
	_let_go()
	await wait(3.0)


func _let_go() -> void:
	film.walker.let_go()
	_press(&"sprint", false)
	_press(&"crouch", false)


func _press(key: StringName, down: bool) -> void:
	if down != Input.is_action_pressed(key):
		if down:
			Input.action_press(key)
		else:
			Input.action_release(key)


func wait(seconds: float) -> void:
	var over: float = film.seconds + seconds
	await until(func() -> bool: return film.seconds >= over)


func until(done: Callable, seconds: float = 100.0) -> void:
	var over: float = film.seconds + seconds
	while not done.call() and film.seconds < over:
		await film.get_tree().physics_frame
