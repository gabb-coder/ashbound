class_name StepRunner
extends RefCounted
## Moves a chapter on. Pure: the state and the facts go in, what must change
## comes out, and the caller applies and sends it. Each host physics tick:
##
##     facts.step_seconds = StepRunner.step_seconds(state, now)
##     var changes: Dictionary = StepRunner.advance(chapter, state, facts)
##     Story.change(changes)
##     for cued: StoryCuedLine in StepRunner.lines_for(chapter, changes):
##         line_queue.add(cued.line, now + cued.delay)

const STEP: StringName = &"step"
## The step whose beginning has been carried out: what it changes and its
## lines. Differs from STEP only in a story that has just been made.
const STEP_ENTERED: StringName = &"step.entered"
## When it began, s on the session clock.
const STEP_MOMENT: StringName = &"step.at"


## What must change now. Empty when nothing must. A state with no step, or
## one this chapter does not have, starts at the chapter's first.
static func advance(
	chapter: ChapterData, state: StoryState, facts: StoryFacts,
) -> Dictionary:
	var step: StoryStep = chapter.get_step(state.flag(STEP))
	if step == null:
		step = chapter.first_step()
	if step == null:
		return {}
	if state.flag(STEP_ENTERED) != step.id:
		return _enter(step, facts.now)
	var changes: Dictionary = _restored_moments(chapter, state, facts.now)
	for cue: StoryCue in chapter.cues:
		changes.merge(_cue_changes(cue, state, facts), true)
	var next: StoryStep = chapter.get_step(step.next)
	if next != null and step.done != null and step.done.is_met(state, facts):
		changes.merge(_enter(next, facts.now), true)
	return changes


## The lines called for by a set of changes from advance(), in the order
## they were written.
static func lines_for(
	chapter: ChapterData, changes: Dictionary,
) -> Array[StoryCuedLine]:
	var found: Array[StoryCuedLine] = []
	for cue: StoryCue in chapter.cues:
		if changes.get(StoryCue.flag_key(cue.id), &"") == StoryCue.FIRED:
			found.append_array(cue.lines)
	var entered: StoryStep = chapter.get_step(changes.get(STEP_ENTERED, &""))
	if entered != null:
		found.append_array(entered.enter_lines)
	return found


## How long the current step has lasted, s, for StoryFacts.step_seconds.
static func step_seconds(state: StoryState, now: float) -> float:
	return maxf(now - float(state.get_value(STEP_MOMENT, now)), 0.0)


static func _enter(step: StoryStep, now: float) -> Dictionary:
	var changes: Dictionary = step.enter_changes.duplicate()
	changes[STEP] = step.id
	changes[STEP_ENTERED] = step.id
	changes[STEP_MOMENT] = now
	return changes


static func _cue_changes(
	cue: StoryCue, state: StoryState, facts: StoryFacts,
) -> Dictionary:
	var flag: StringName = StoryCue.flag_key(cue.id)
	var has_fired: bool = state.flag(flag) == StoryCue.FIRED
	if has_fired and cue.once:
		return {}
	var is_met: bool = cue.condition.is_met(state, facts)
	if is_met == has_fired:
		return {}
	if has_fired:
		return {flag: StoryCue.READY}
	var changes: Dictionary = cue.changes.duplicate()
	changes[flag] = StoryCue.FIRED
	changes[StoryCue.moment_key(cue.id)] = facts.now
	return changes


## A story carried on after its host has left runs on another clock, where
## the old moments are gone or mean nothing. They start again from now, so
## that whatever waits on one waits a little longer and never for good.
static func _restored_moments(
	chapter: ChapterData, state: StoryState, now: float,
) -> Dictionary:
	var changes: Dictionary = {}
	if _is_lost(state, STEP_MOMENT, now):
		changes[STEP_MOMENT] = now
	for cue: StoryCue in chapter.cues:
		var moment: StringName = StoryCue.moment_key(cue.id)
		if (
			state.flag(StoryCue.flag_key(cue.id)) == StoryCue.FIRED
			and _is_lost(state, moment, now)
		):
			changes[moment] = now
	return changes


static func _is_lost(state: StoryState, moment: StringName, now: float) -> bool:
	return float(state.get_value(moment, INF)) > now
