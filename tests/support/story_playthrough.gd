class_name StoryPlaythrough
extends RefCounted
## Plays a chapter without the game: the real runner, lines and state, and a
## crew, vents, packs and Peg that do what the level will do, in seconds
## that pass at once. Only ever answers cues and steps, as the level does.

const TICK: float = 0.1
const WALK_SPEED: float = 4.5
## Carrying a lid to its vent and setting it.
const SET_SECONDS: float = 11.5
const PACK_SECONDS: float = 12.0
const FIGHT_SECONDS: float = 30.0
const SECOND_PACK_DELAY: float = 25.0
## Peg's three falls until she is down for good.
const PEG_SECONDS: float = 7.0
const VENTS: Dictionary[StringName, StringName] = {
	&"lid_two": &"vent.two", &"lid_five": &"vent.five", &"lid_six": &"vent.six",
}

var chapter: ChapterData
var state: StoryState
var now: float = 0.0
## Whether animals go home beaten (or are all killed).
var animals_turn: bool = true
## Whether somebody looks at Peg.
var is_peg_watched: bool = true
## Whether something always fights somewhere: it is never quiet.
var is_restless: bool = false
## Whether Peg does as she is told (off: the level fails to answer).
var peg_works: bool = true
var steps_seen: Array[StringName] = []
var lines_said: Array[StringName] = []
## Those whose step was over before they could be printed.
var lines_dropped: Array[StringName] = []
## When each step began, and when each line was printed, s.
var step_times: Dictionary[StringName, float] = {}
var line_times: Dictionary[StringName, float] = {}
var times_called: Dictionary[StringName, int] = {}

var _queue: LineQueue
var _sledge_distance: float = 90.0
## How long the crew has worked on the vent of this step, s.
var _worked_for: float = 0.0
var _fight_ends: float = -INF
var _quiet_since: float = 0.0
var _second_pack_at: float = -INF
var _peg_down_at: float = INF


func _init(played: ChapterData, start: StoryState) -> void:
	chapter = played
	state = start
	_queue = LineQueue.new(chapter)


## Plays until the step is `step_id`, for at most `seconds`. False when it
## did not come.
func play_to(step_id: StringName, seconds: float = 600.0) -> bool:
	var stop_at: float = now + seconds
	while now < stop_at:
		if state.flag(StepRunner.STEP) == step_id and step_id in steps_seen:
			return true
		tick()
	return false


func play_for(seconds: float) -> void:
	var stop_at: float = now + seconds
	while now < stop_at:
		tick()


func tick() -> void:
	now += TICK
	_act()
	var changes: Dictionary = StepRunner.advance(chapter, state, _facts())
	state.apply(changes)
	_take_up_lines(changes)
	for dropped: StringName in _queue.drop_outside(state.flag(StepRunner.STEP)):
		lines_dropped.append(dropped)
		state.apply(StoryLine.said(dropped))
	if changes.has(StepRunner.STEP):
		_worked_for = 0.0
		steps_seen.append(changes[StepRunner.STEP])
		step_times[changes[StepRunner.STEP]] = now
	for key: StringName in changes:
		if changes[key] is StringName and changes[key] == StoryCue.FIRED:
			_answer(key)
	var said: StringName = _queue.next(now, _is_quiet())
	if said != &"":
		lines_said.append(said)
		line_times[said] = now
		state.apply(StoryLine.said(said))


## What a guest does when the host leaves: another clock, no animals, a new
## queue with the lines not yet said, and lids that were set but not sealed
## off again.
func change_host(new_clock: float) -> void:
	now = new_clock
	state.forget_moments()
	for vent: StringName in VENTS.values():
		if state.flag(vent) == &"set":
			state.apply({vent: &"open"})
	_queue = LineQueue.new(chapter)
	_take_up_lines(state.values)
	_worked_for = 0.0
	_fight_ends = -INF
	_second_pack_at = -INF
	_quiet_since = now
	_peg_down_at = INF
	if state.flag(&"cue.peg_falls") == StoryCue.FIRED:
		_peg_down_at = now + PEG_SECONDS


func _take_up_lines(values: Dictionary) -> void:
	for cued: StoryCuedLine in StepRunner.lines_for(chapter, values):
		_queue.add(cued.line, now + StepRunner.wait_of(chapter, values, cued), cued.only_in)


func _act() -> void:
	_sledge_distance = maxf(_sledge_distance - WALK_SPEED * TICK, 2.0)
	var vent: StringName = VENTS.get(state.flag(StepRunner.STEP), &"")
	if vent != &"":
		_work_on(vent)
	if _second_pack_at > -INF and now >= _second_pack_at:
		_second_pack_at = -INF
		_fight_ends = now + FIGHT_SECONDS
	if not _is_quiet():
		_quiet_since = now
		if animals_turn and now >= _fight_ends - FIGHT_SECONDS * 0.5:
			state.apply({&"fetcher.2": &"home"})
	if peg_works and now >= _peg_down_at:
		state.apply({&"peg": &"down"})


func _work_on(vent: StringName) -> void:
	_worked_for += TICK
	if state.flag(vent) == &"open" and _worked_for >= SET_SECONDS:
		state.apply({vent: &"set"})
		_worked_for = 0.0
	elif state.flag(vent) == &"set" and _worked_for >= PACK_SECONDS:
		state.apply({vent: &"lidded"})
		_worked_for = 0.0


func _answer(key: StringName) -> void:
	times_called[key] = times_called.get(key, 0) + 1
	match key:
		&"cue.pack_two":
			_fight_ends = now + FIGHT_SECONDS
		&"cue.pack_six":
			_fight_ends = now + PACK_SECONDS * 0.5
			_second_pack_at = now + SECOND_PACK_DELAY
		&"cue.peg_falls":
			_peg_down_at = now + PEG_SECONDS


func _is_quiet() -> bool:
	return now >= _fight_ends and not is_restless


func _facts() -> StoryFacts:
	var facts: StoryFacts = StoryFacts.new()
	facts.now = now
	facts.quiet_for = now - _quiet_since if _is_quiet() else 0.0
	facts.near = {&"sledge": _sledge_distance}
	facts.in_view = {&"peg": is_peg_watched}
	facts.lines_idle = _queue.is_idle(now)
	facts.step_seconds = StepRunner.step_seconds(state, now)
	facts.packs_waiting = 1 if _second_pack_at > -INF else 0
	return facts
