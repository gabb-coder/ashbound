class_name StoryCue
extends Resource
## Something that happens once its condition is met, in whatever step that
## is: the clang of a lid, a pack that hears it, a stone that falls. Firing
## is kept in the state as `cue.<id>` = `fired`, with its moment beside it.
##
## Everything else that must happen then listens for that flag, but the flag
## can be told late: a guest who joins, or who missed a message, hears of
## every old cue at once. So what happens a single time (a sound, a shake)
## asks is_new() first, and what lasts (a look, a lid) is taken from the
## state, whenever it is told.

const FIRED: StringName = &"fired"
## A cue that may fire again (`once` off), waiting for its condition.
const READY: StringName = &"ready"
const FLAG_PREFIX: String = "cue."
const MOMENT_SUFFIX: String = ".at"

@export var id: StringName = &""
@export var condition: StoryCondition
## The lines it calls for.
@export var lines: Array[StoryCuedLine] = []
## What else it changes in the state: key to value.
@export var changes: Dictionary = {}
## Fires a single time. Off: it is ready again as soon as its condition is
## no longer met, as when a lid has to be set a second time.
@export var once: bool = true


## The state's key for whether the cue has fired.
static func flag_key(cue_id: StringName) -> StringName:
	return StringName(FLAG_PREFIX + cue_id)


## The state's key for when it fired, s on the session clock.
static func moment_key(cue_id: StringName) -> StringName:
	return StringName(FLAG_PREFIX + cue_id + MOMENT_SUFFIX)


## Whether the cue has fired, and not more than `within_seconds` from `now`
## (session clock, s). For a guest only once its clock is synced: until then
## it cannot tell. A moment slightly ahead counts, as a guest's clock is a
## guess; one that was forgotten does not.
static func is_new(
	state: StoryState, cue_id: StringName, now: float, within_seconds: float,
) -> bool:
	var fired_at: float = state.get_value(moment_key(cue_id), INF)
	return state.flag(flag_key(cue_id)) == FIRED and absf(now - fired_at) <= within_seconds
