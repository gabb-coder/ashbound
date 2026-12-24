class_name StoryStarts
extends RefCounted
## Where the story puts a player down: a chapter's start, and the last place
## the crew has reached to wake at. Read by whoever places players
## (PlayerSpawner, VitalsRoster), on the host. Pure but for here(), wake(),
## face() and turn().

## Told instead of a place when the story has none: free roam's holds.
const NONE: Vector3 = Vector3.INF


## Where the crew's player number `index` (0 for the first) starts as the
## story stands now: at the chapter's start during its first step, later where
## they would wake. Canonical. NONE in free roam.
static func here(index: int) -> Vector3:
	if not Story.is_active():
		return NONE
	return start_point(_chapter(), Story.state, index)


## Where that player comes back to life as the story stands now; as here().
static func wake(index: int) -> Vector3:
	if not Story.is_active():
		return NONE
	return wake_point(_chapter(), Story.state, index)


## Turns this peer's own player, standing at `at` (canonical), the way the
## story would have them look, level. Leaves them as they are where it has no
## say in it.
static func face(player: Player, at: Vector3) -> void:
	var facing: float = facing_at(_chapter(), Story.state, at) if Story.is_active() else NAN
	if is_finite(facing):
		turn(player, facing)


## Has `player`, this peer's own, look level along yaw `facing`, radians.
static func turn(player: Player, facing: float) -> void:
	player.apply_look(Vector2(-angle_difference(player.get_yaw(), facing), player.get_pitch()))


## Yaw, radians, for somebody put down at `at`: the chapter's own way at its
## start, later towards what the crew is to do. NAN if that is nowhere the
## chapter has a place for.
static func facing_at(chapter: ChapterData, state: StoryState, at: Vector3) -> float:
	if chapter == null or chapter.places == null:
		return NAN
	var step: StoryStep = chapter.get_step(state.flag(StoryState.STEP))
	if step == null or step == chapter.first_step():
		return chapter.places.start_facing
	var there: Vector3 = chapter.places.at.get(step.objective_target(state), NONE)
	return atan2(at.x - there.x, at.z - there.z) if there.is_finite() else NAN


static func start_point(chapter: ChapterData, state: StoryState, index: int) -> Vector3:
	if chapter == null or chapter.places == null:
		return NONE
	var first: StoryStep = chapter.first_step()
	if first != null and state.flag(StoryState.STEP) == first.id:
		return _spot(chapter.places.start, index)
	return wake_point(chapter, state, index)


static func wake_point(chapter: ChapterData, state: StoryState, index: int) -> Vector3:
	if chapter == null or chapter.places == null:
		return NONE
	var reached: StoryWakePlace = last_reached(chapter.places, state)
	return _spot(reached.spots if reached != null else chapter.places.start, index)


## The last of the places to wake at that counts now, or null.
static func last_reached(places: ChapterPlaces, state: StoryState) -> StoryWakePlace:
	var found: StoryWakePlace = null
	for place: StoryWakePlace in places.wakes:
		if place.key == &"" or state.flag(place.key) == place.value:
			found = place
	return found


static func _chapter() -> ChapterData:
	return ChapterData.named(Story.state.flag(StoryState.CHAPTER))


static func _spot(spots: PackedVector3Array, index: int) -> Vector3:
	return spots[posmod(index, spots.size())] if not spots.is_empty() else NONE
