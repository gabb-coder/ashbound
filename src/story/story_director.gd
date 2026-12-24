class_name StoryDirector
extends Node
## Plays the story out in the yard, on the host: each physics tick it looks
## at the crew and the animals (StoryFacts), has StepRunner move the chapter
## on, calls the animals of each cue that fires, once, and has Pask's lines
## printed in turn. Everyone, this peer too, then hears of it from Story.
## Child "Director" of the story level. The animals, wherever in it they
## live, are its StoryDirectorAnimals.
##
## Which animals a cue calls is in the chapter's StoryDirectorSettings. What
## else it sets off (sounds, looks, Peg's falls) is not told anyone here: the
## props follow the state.
##
## In a fresh scene, whether a story starts or goes on after its host has
## left, it takes over on its first tick: lines that were still waiting are
## said, and a lid that was not sealed is off its vent, so that setting it
## once more brings its animals once more.
##
## When the host goes on to the next chapter (StoryChapters.go_on), in the
## scene they are all in, it does so again, first of all it does that tick:
## the lines and settings of the last chapter are gone, and everybody is
## brought to where the new one starts.
##
## With nobody left on their feet the animals go home, unsealed lids come off
## with their packing kept, and no quiet is counted until someone is up. Those
## that live where the chapter is played are back at their spots as the first
## gets up.
##
## With the chapter's last step everything is over: nobody can fight or read
## behind the end card, so the animals go home and no line is still to come.
##
## A guest's does nothing. One goes on alone in a scene of its own.

const DIRECTION_PATH: String = "res://src/story/content/%s/direction.tres"
const VENT_PREFIX: String = "vent."
const LID_SUFFIX: String = ".lid"
const KNOCKED_PREFIX: String = "knocked."
const FALLEN: StringName = &"crew.fallen"
## Ticks to stand by as a session ends. A guest's scene is on its way out
## then (Story._on_session_ended), and must not play on what the next has.
const REST_TICKS: int = 2

## Found under this one's parent, the story level, the first time it is needed.
var _animals: StoryDirectorAnimals
## What the chapter is played by; null until taken over.
var _settings: StoryDirectorSettings
var _watch: StoryDirectorWatch
var _lines: LineQueue
## The chapter this found no settings for, so that it says so once.
var _unknown: StringName = &""
var _have_all_fallen: bool = false
## When someone was last back on their feet after everyone had fallen.
var _up_since: float = -INF
var _rest: int = 0


func _ready() -> void:
	EventBus.session_ended.connect(_on_session_ended)
	EventBus.player_died.connect(_on_player_died)
	EventBus.enemy_killed.connect(_on_enemy_killed)


func _physics_process(_delta: float) -> void:
	if _rest > 0:
		_rest -= 1
	elif is_in_charge():
		advance(NetManager.session_time())


## Whether this peer is the one that moves the story on.
func is_in_charge() -> bool:
	return Story.is_active() and NetRole.is_host(self)


## Host only: moves the story on as of `now`, session s. Called every physics
## tick; tests call it with times of their own.
func advance(now: float) -> void:
	if not _has_chapter() and not _take_over(now):
		return
	_see_to_falls(now)
	var facts: StoryFacts = _facts(now)
	var changes: Dictionary = StepRunner.advance(_settings.chapter, Story.state, facts)
	Story.change(changes)
	_take_up_lines(changes, now)
	_say_no_more(_lines.drop_outside(Story.state.flag(StoryState.STEP)))
	for cue: StoryCue in _settings.chapter.cues:
		if changes.get(StoryCue.flag_key(cue.id), &"") == StoryCue.FIRED:
			_call_packs(cue.id)
	if changes.get(StoryState.STEP, &"") == _settings.chapter.steps.back().id:
		_bring_to_an_end()
	var line: StringName = _lines.next(now, _is_quiet())
	if line != &"":
		Story.play_line(line, now)
		Story.change(StoryLine.said(line))


func _bring_to_an_end() -> void:
	_animals.end()
	_say_no_more(_lines.drop_all())


## `lines` were never printed, and never will be, by whoever plays on either.
func _say_no_more(lines: Array[StringName]) -> void:
	for line: StringName in lines:
		Story.change(StoryLine.said(line))


## Whether what it plays by is still the chapter the story is in.
func _has_chapter() -> bool:
	return _settings != null and _settings.chapter.id == Story.state.flag(StoryState.CHAPTER)


## Returns false, and does nothing, for a chapter it has no settings for.
func _take_over(now: float) -> bool:
	var goes_on: bool = _settings != null
	_settings = null
	var chapter: StringName = Story.state.flag(StoryState.CHAPTER)
	var path: String = DIRECTION_PATH % chapter
	if not ResourceLoader.exists(path):
		if _unknown != chapter:
			_unknown = chapter
			push_warning("Nothing says how to play chapter %s" % chapter)
		return false
	_settings = load(path)
	_watch = StoryDirectorWatch.new(self, _settings)
	_lines = LineQueue.new(_settings.chapter)
	if goes_on:
		PlayerCare.bring_everyone()
		_have_all_fallen = false
		_up_since = now
	if _animals == null:
		_animals = StoryDirectorAnimals.new(
			get_parent(), _on_animal_reported, _on_animal_gave_up
		)
	var is_at_start: bool = Story.state.flag(StoryState.STEP) == _settings.chapter.first_step().id
	_animals.take_up(_settings, not is_at_start)
	Story.change(_unsealed_lids_off())
	_take_up_lines(Story.state.values, now)
	if Story.state.flag(StoryState.STEP) == _settings.chapter.steps.back().id:
		_bring_to_an_end()
	return true


func _facts(now: float) -> StoryFacts:
	var facts: StoryFacts = StoryFacts.new()
	facts.now = now
	facts.step_seconds = StepRunner.step_seconds(Story.state, now)
	facts.lines_idle = _lines.is_idle(now)
	facts.packs_waiting = _animals.waiting_count()
	if not _have_all_fallen:
		facts.quiet_for = minf(now - _up_since, _animals.quiet_for())
	_watch.fill(facts)
	return facts


## Whether an ordinary line may be printed: nobody is busy with more.
func _is_quiet() -> bool:
	return not _have_all_fallen and _animals.is_quiet()


func _take_up_lines(values: Dictionary, now: float) -> void:
	for cued: StoryCuedLine in StepRunner.lines_for(_settings.chapter, values):
		_lines.add(cued.line, now + StepRunner.wait_of(_settings.chapter, values, cued), cued.only_in)


func _call_packs(cue_id: StringName) -> void:
	for pack: StoryDirectorPack in _settings.packs:
		if pack.cue != cue_id:
			continue
		var place: Node3D = _watch.place(pack.place)
		if place == null or not _animals.call_in(pack, WorldOrigin.to_world(place.global_position)):
			push_warning("Nobody can be called to %s" % pack.place)


func _see_to_falls(now: float) -> void:
	var have_all_fallen: bool = _watch.have_all_fallen()
	if have_all_fallen == _have_all_fallen:
		return
	_have_all_fallen = have_all_fallen
	if not have_all_fallen:
		_up_since = now
		_animals.start_over()
		return
	_animals.send_home_all()
	var changes: Dictionary = _unsealed_lids_off()
	for number: int in range(1, StoryDirectorAnimals.ROSTER.count() + 1):
		var key: StringName = StringName(StoryPacks.STATE_KEY % number)
		if Story.state.flag(key) == StoryPacks.HOME:
			changes[key] = StoryPacks.MET
	Story.change(changes)


## The changes that take every lid still being packed off its vent. How far
## it was packed stays. The lid lies where its carry says.
static func _unsealed_lids_off() -> Dictionary:
	var changes: Dictionary = {}
	for key: StringName in Story.state.values:
		if (
			String(key).begins_with(VENT_PREFIX)
			and Story.state.flag(key) == StoryState.LID_SET
		):
			changes[key] = StoryState.LID_OPEN
			changes[StringName(key + LID_SUFFIX)] = &""
	return changes


## An animal is home from the moment it is beaten (_on_animal_gave_up). One
## taken away was that already, or was sent home because everyone fell, which
## is no beating.
func _on_animal_reported(number: int, status: StringName) -> void:
	if status != StoryPacks.HOME:
		Story.change({StringName(StoryPacks.STATE_KEY % number): status})


func _on_animal_gave_up(number: int) -> void:
	Story.change({StringName(StoryPacks.STATE_KEY % number): StoryPacks.HOME})


func _on_session_ended(_reason: StringName) -> void:
	_rest = REST_TICKS


## One picked up in time has not fallen, as the crew counts it.
func _on_player_died(_peer_id: int) -> void:
	if is_in_charge():
		Story.change({FALLEN: Story.state.count(FALLEN) + 1})


## Counts how often a player shot each Standing Man down. One who falls by
## himself has nobody for a killer.
func _on_enemy_killed(enemy_id: int, killer_peer_id: int, world_position: Vector3) -> void:
	if _settings == null or not is_in_charge() or killer_peer_id == 0:
		return
	if Combat.enemies.get_monster(enemy_id) != null:
		return
	for man: StringName in _settings.men:
		if world_position.distance_to(_settings.men[man]) <= _settings.man_radius:
			var key: StringName = StringName(KNOCKED_PREFIX + man)
			Story.change({key: Story.state.count(key) + 1})
