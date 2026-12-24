class_name StoryCondition
extends Resource
## One question about the story, answered on the host from the stored state
## and the facts of the moment. Pure: it holds no scene references.

## Append new kinds at the end: chapters store the number.
enum Kind {
	## The state's `key` is `value`.
	FLAG_IS,
	## The state's count `key` has reached `amount`.
	COUNT_AT_LEAST,
	## A living player is within `amount` metres of the place `key`.
	NEAR,
	## A living player is looking at the place `key`.
	IN_VIEW,
	## There has been no fighting for `amount` seconds.
	QUIET_FOR,
	## The current step has lasted `amount` seconds.
	STEP_SECONDS,
	## Every printed line called for so far is over.
	LINES_DONE,
	## Every pack that was called has arrived.
	NO_PACK_WAITING,
	## Every one of `parts` is met. Never met when there are none.
	ALL_OF,
	## One of `parts` is met. Never met when there are none.
	ANY_OF,
	## The cue `key` fired at least `amount` seconds ago.
	CUE_SECONDS,
	## Every living player is more than `amount` metres from the place `key`.
	## Not met while nobody lives, nor while nothing is known of the place.
	ALL_FAR,
	## A living player is looking at the place `key` from within `amount`
	## metres: one and the same, unlike NEAR and IN_VIEW together.
	SEEN_FROM,
	## The state's `key` is anything but `value`, or was never set.
	FLAG_IS_NOT,
}

@export var kind: Kind = Kind.FLAG_IS
## The flag, count, place or cue asked about, by kind.
@export var key: StringName = &""
## What a flag must be (FLAG_IS), or must not (FLAG_IS_NOT).
@export var value: StringName = &""
## The least count, the greatest distance in metres, or the least time in
## seconds, by kind.
@export var amount: float = 0.0
## The StoryConditions joined by ALL_OF and ANY_OF. Not typed as such: a script
## with an array of its own type keeps itself alive, which Godot reports as a
## leak at every exit.
@export var parts: Array[Resource] = []


func is_met(state: StoryState, facts: StoryFacts) -> bool:
	match kind:
		Kind.FLAG_IS:
			return state.flag(key) == value
		Kind.COUNT_AT_LEAST:
			return state.count(key) >= amount
		Kind.NEAR:
			return facts.near.get(key, INF) <= amount
		Kind.IN_VIEW:
			return facts.in_view.get(key, false)
		Kind.QUIET_FOR:
			return facts.quiet_for >= amount
		Kind.STEP_SECONDS:
			return facts.step_seconds >= amount
		Kind.LINES_DONE:
			return facts.lines_idle
		Kind.NO_PACK_WAITING:
			return facts.packs_waiting <= 0
		Kind.ALL_OF:
			return _all_met(state, facts)
		Kind.ANY_OF:
			return _any_met(state, facts)
		Kind.CUE_SECONDS:
			return _cue_fired_for(state, facts)
		Kind.ALL_FAR:
			return facts.near.has(key) and facts.near[key] > amount
		Kind.SEEN_FROM:
			return facts.seen_from.get(key, INF) <= amount
		Kind.FLAG_IS_NOT:
			return state.flag(key) != value
	return false


func _all_met(state: StoryState, facts: StoryFacts) -> bool:
	for part: StoryCondition in parts:
		if not part.is_met(state, facts):
			return false
	return not parts.is_empty()


func _any_met(state: StoryState, facts: StoryFacts) -> bool:
	for part: StoryCondition in parts:
		if part.is_met(state, facts):
			return true
	return false


## A cue whose moment was forgotten (the clock changed with the host) is not
## old enough yet; StepRunner gives it a new moment on its next turn.
func _cue_fired_for(state: StoryState, facts: StoryFacts) -> bool:
	if state.flag(StoryCue.flag_key(key)) != StoryCue.FIRED:
		return false
	var fired_at: float = state.get_value(StoryCue.moment_key(key), INF)
	return facts.now - fired_at >= amount
