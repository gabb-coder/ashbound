class_name AcrePlaythrough
extends StoryPlaythrough
## Plays Chapter 2 without the game, as StoryPlaythrough does Chapter 1: a
## crew of one who walks about the real places and holds E at the men, the
## coat and the note, with everything the farm will answer it with. Friends of
## theirs (`mates`) stand where they are put and do nothing.

enum Way {
	## Does what the order says, and goes where it points.
	STRAIGHT,
	## Runs for the farm, past every man and through the yard, and only does
	## what the chapter cannot do without.
	HASTY,
	## Goes to the last man and reads his note before anything else.
	NOTE_FIRST,
	## Goes to the coat before anything else.
	COAT_FIRST,
	## Does not move at all.
	STILL,
}

const RUN_SPEED: float = 6.0
const REACH: float = 1.0
const FALLEN_SECONDS: float = 16.0
const RAISE_SECONDS: float = 2.5
const COAT_SECONDS: float = 1.5
const READ_SECONDS: float = 1.0
## The farm's middle to the yard's lane: what one can see hooks from, m.
const HOOKS_SEEN_FROM: float = 3.4

var way: Way = Way.STRAIGHT
var at: Vector3
## Where the others stand, who are up as long as this one is.
var mates: Array[Vector3] = []
## Stands about this long before holding E on anything, s.
var hesitates: float = 0.0
var orders: Array[String] = []
var _places: ChapterPlaces
var _there_for: float = 0.0
var _up_again_at: float = -INF


func _init() -> void:
	super(ChapterData.named("ch2"), StoryChapters.prepared(&"ch2"))
	_places = chapter.places
	at = _places.start[0]


## Everybody goes down, and wakes after a while where the story says.
func fall() -> void:
	_up_again_at = now + FALLEN_SECONDS
	at = Vector3.INF


func is_up() -> bool:
	return now >= _up_again_at


func change_host(new_clock: float) -> void:
	super(new_clock)
	_up_again_at = -INF
	at = StoryStarts.start_point(chapter, state, 0)


func distance_to(place: StringName) -> float:
	return at.distance_to(_places.at[place])


func _act() -> void:
	if not at.is_finite():
		if is_up():
			at = StoryStarts.wake_point(chapter, state, 0)
		return
	var order: String = chapter.get_step(state.flag(StepRunner.STEP)).objective_text(state)
	if orders.is_empty() or orders.back() != order:
		orders.append(order)
	var goal: StringName = _goal()
	if goal == &"":
		return
	var speed: float = WALK_SPEED if way == Way.STRAIGHT else RUN_SPEED
	if distance_to(goal) > REACH:
		at = at.move_toward(_places.at[goal], speed * TICK)
		_there_for = 0.0
		return
	_there_for += TICK
	_hold(goal, _there_for - hesitates)


func _goal() -> StringName:
	match way:
		Way.STILL:
			return &""
		Way.NOTE_FIRST when state.flag(&"note.tag") != &"read":
			return &"man.tag"
		Way.COAT_FIRST when state.flag(&"coat") != &"seen":
			return &"coat"
		Way.HASTY when state.flag(StepRunner.STEP) in [&"walk_out", &"fallen_man", &"uphill"]:
			return &"yard"
	var step: StoryStep = chapter.get_step(state.flag(StepRunner.STEP))
	return step.objective_target(state) if step != null else &""


func _hold(goal: StringName, held_for: float) -> void:
	match goal:
		&"man.three" when held_for >= RAISE_SECONDS:
			state.apply({&"man.three": &"up"})
		&"coat" when held_for >= COAT_SECONDS:
			state.apply({&"coat": &"seen"})
		&"man.tag" when held_for >= READ_SECONDS:
			state.apply({&"note.tag": &"read"})


func _answer(key: StringName) -> void:
	times_called[key] = times_called.get(key, 0) + 1


func _is_quiet() -> bool:
	return super() and is_up()


func _facts() -> StoryFacts:
	var facts: StoryFacts = super()
	facts.near.clear()
	facts.in_view.clear()
	if at.is_finite():
		for id: StringName in _places.at:
			facts.near[id] = distance_to(id)
			for mate: Vector3 in mates:
				facts.near[id] = minf(facts.near[id], mate.distance_to(_places.at[id]))
		facts.in_view[&"hooks"] = distance_to(&"hooks") <= HOOKS_SEEN_FROM and _there_for >= hesitates
		if facts.in_view[&"hooks"]:
			facts.seen_from[&"hooks"] = distance_to(&"hooks")
	return facts
