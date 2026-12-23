class_name StoryDirectorCase
extends GutTest
## Shared by the tests of StoryDirector: the real one, on the real Story and
## players, in a level of stand-ins that answer it as the yard will. Time is
## the test's own and passes at once, a tick at a time.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const TICK: float = 0.1
const HOST: int = 1
const FRIEND: int = 5
const LATE: int = 6
## Canonical, as in the yard.
const PLACES: Dictionary[StringName, Vector3] = {
	&"sledge": Vector3(-1.0, 0.0, 14.0), &"peg": Vector3(-4.0, 0.0, -28.0),
	&"vent.two": Vector3(-7.0, 0.0, -20.0), &"vent.five": Vector3(1.0, 0.0, 11.0),
	&"vent.six": Vector3(-20.0, 0.0, -38.0),
}
const VENT_OF: Dictionary[StringName, StringName] = {
	&"lid_two": &"vent.two", &"lid_five": &"vent.five", &"lid_six": &"vent.six",
}
const STEP_ORDER: Array[StringName] = [
	&"walk_in", &"lid_two", &"lid_five", &"lid_six", &"peg", &"end_card",
]
const WALK_SPEED: float = 4.5
const SET_SECONDS: float = 10.0
const PACK_SECONDS: float = 12.0
## Where a player neither nears a place nor sees Peg.
const FAR_OFF: Vector3 = Vector3(-10.0, 0.0, 200.0)

var director: StoryDirector
var packs: StubStoryPacks
var peg: StubStandingMan
var now: float = 100.0
## Who walks to the sledge from where they stand, if anyone.
var walker: Player
## Whether the crew works on the vent of the step.
var is_working: bool = true
var chapter: ChapterData = load("res://src/story/content/ch1/chapter.tres")
## Every line said, step begun and cue fired, in order, over every host.
var said: Array[StringName] = []
var steps: Array[StringName] = []
var fired: Array[StringName] = []

var _level: Node3D
var _worked_for: float = 0.0


func before_each() -> void:
	WorldOrigin.reset()
	Combat.player_health.reset()
	now = 100.0
	walker = null
	is_working = true
	said = []
	steps = []
	fired = []
	EventBus.story_line_started.connect(_note_line)
	EventBus.story_step_changed.connect(_note_step)
	EventBus.story_changed.connect(_note_change)
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	_put_level()


func after_each() -> void:
	EventBus.story_line_started.disconnect(_note_line)
	EventBus.story_step_changed.disconnect(_note_step)
	EventBus.story_changed.disconnect(_note_change)
	GameState.world_kind = GameState.WorldKind.FREE
	Story.state = StoryState.new()
	Story._messages.live.forget()
	Story._messages.lines.forget()
	Combat.player_health.reset()
	WorldOrigin.reset()


## A fresh level in place of the one before, as a reload puts there.
func _put_level() -> void:
	if is_instance_valid(_level):
		remove_child(_level)
		_level.free()
	_level = Node3D.new()
	add_child_autofree(_level)
	for id: StringName in PLACES:
		var place: Node3D = StubStandingMan.new() if id == &"peg" else Marker3D.new()
		place.add_to_group(&"story_place")
		place.set_meta(&"place_id", id)
		place.position = PLACES[id]
		_level.add_child(place)
		if id == &"peg":
			peg = place
			peg.now = now
	packs = StubStoryPacks.new()
	packs.name = "Packs"
	packs.now = now
	packs._busy_at = now
	_level.add_child(packs)
	director = StoryDirector.new()
	director.name = "Director"
	_level.add_child(director)
	director.set_physics_process(false)
	_worked_for = 0.0


## Peer `peer`'s player standing at `at` (canonical), held still.
func _player(peer: int, at: Vector3) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(peer)
	add_child_autofree(player)
	player.set_process(false)
	player.set_physics_process(false)
	player.global_position = WorldOrigin.to_local(at)
	return player


## Turns `player` to look level towards `at` (canonical).
func _face(player: Player, at: Vector3) -> void:
	var way: Vector3 = WorldOrigin.to_local(at) - player.global_position
	player.rotation.y = atan2(-way.x, -way.z)


func _set_condition(peer: int, condition: PlayerCondition.Kind) -> void:
	var is_up: bool = condition == PlayerCondition.Kind.ALIVE
	Combat.player_health._roster.take_condition(
		peer, condition, 100.0 if is_up else 0.0, NetManager.session_time() + 1000.0, true
	)


func _tick() -> void:
	now += TICK
	packs.pass_time(now)
	peg.pass_time(now)
	if walker != null:
		walker.global_position = walker.global_position.move_toward(
			WorldOrigin.to_local(PLACES[&"sledge"]), WALK_SPEED * TICK
		)
	var vent: StringName = VENT_OF.get(Story.state.flag(&"step"), &"")
	if is_working and vent != &"":
		_work_on(vent)
	director.advance(now)


func _play_for(seconds: float) -> void:
	for tick: int in roundi(seconds / TICK):
		_tick()


## Plays until the step is `step`; false when it has not come in `seconds`.
func _play_to(step: StringName, seconds: float = 400.0) -> bool:
	for tick: int in roundi(seconds / TICK):
		if Story.state.flag(&"step") == step and Story.state.flag(&"step.entered") == step:
			return true
		_tick()
	return false


## Plays until `key` stands at `value`.
func _play_until(key: StringName, value: StringName, seconds: float = 400.0) -> bool:
	for tick: int in roundi(seconds / TICK):
		if Story.state.flag(key) == value:
			return true
		_tick()
	return false


## What Story.continue_from() does, but for making Main afresh: the copy, on
## another clock, in a scene where nothing has happened yet.
func _change_host(new_clock: float) -> void:
	var own: StoryState = Story.state.copy()
	own.forget_moments()
	now = new_clock
	Story._messages.live.forget()
	Story._messages.lines.forget()
	Story.state = own
	_put_level()


## The crew's work, as the vent's holds will write it into the story.
func _work_on(vent: StringName) -> void:
	_worked_for += TICK
	var key: String = String(vent)
	if Story.state.flag(vent) == &"open" and _worked_for >= SET_SECONDS:
		_worked_for = 0.0
		Story.change({vent: &"set", StringName(key + ".lid"): &"lid.a"})
	elif Story.state.flag(vent) == &"set" and _worked_for >= PACK_SECONDS:
		_worked_for = 0.0
		Story.change({vent: &"lidded", StringName(key + ".packed"): 1.0})


func _note_line(line_id: StringName, _starts_at: float) -> void:
	said.append(line_id)


func _note_step(_chapter: StringName, step: StringName) -> void:
	steps.append(step)


func _note_change(key: StringName, value: Variant) -> void:
	if value is StringName and value == StoryCue.FIRED:
		fired.append(StringName(String(key).trim_prefix("cue.")))
