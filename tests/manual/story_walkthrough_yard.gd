extends RefCounted
## For story_walkthrough.gd: how a player goes about what Chapter 1 asks, one
## tick at a time. It walks in; drops Corrie before touching a lid, which
## should bring nobody; takes a lid to each vent and packs it; and watches Peg.

## Raised once Corrie is down.
signal practised

## Where it shoots Corrie from, with nothing in the way, and at what of him.
const PRACTICE_FROM: Vector3 = Vector3(3.0, 0.0, 3.0)
const CORRIE: Vector3 = Vector3(0.0, 1.0, -10.0)
const CORRIE_PATH: NodePath = ^"Main/Sandbox/DummyNear/Damageable"
## How long it waits for what the shot may bring, s.
const PRACTICE_WAIT: float = 8.0
## How near it walks to where it shoots from, m.
const AT_HAND: float = 1.2
const NEAR_SLEDGE: float = 4.0

## The step at which it lets the animals have it, once.
var falls_at: StringName = &""
var has_fallen: bool = false

var _walker: RefCounted
var _work: RefCounted
## Main is this one's child.
var _stage: Node
var _practised_at: float = INF


func _init(walker: RefCounted, work: RefCounted, stage: Node) -> void:
	_walker = walker
	_work = work
	_stage = stage


func play(step: StringName) -> void:
	_walker.finds_ways = true
	match step:
		&"walk_in":
			_walker.go_to(_place(&"sledge"), NEAR_SLEDGE)
		&"lid_two", &"lid_five", &"lid_six":
			if step != &"lid_two" or _has_practised():
				_work_on(_work.VENTS[step])
		&"peg":
			_walker.let_go()
			_walker.look_at_point(_place(&"peg") + Vector3.UP)


func waits_to_fall() -> bool:
	return not has_fallen and falls_at != &"" and falls_at == Story.state.flag(StoryState.STEP)


## Shoots whatever is awake. False for nothing to shoot.
func fight() -> bool:
	return not waits_to_fall() and _work.fight()


## Drops Corrie before the first lid, and waits. True once that is over.
func _has_practised() -> bool:
	var corrie: Damageable = _stage.get_node(CORRIE_PATH)
	if _practised_at == INF:
		if not _walker.go_to(PRACTICE_FROM, AT_HAND):
			return false
		if corrie.is_alive():
			_walker.shoot(CORRIE)
			return false
		_practised_at = NetManager.local_time()
		practised.emit()
	return NetManager.local_time() >= _practised_at + PRACTICE_WAIT


## One tick of getting a lid to `vent` and sealing it.
func _work_on(vent: StringName) -> void:
	match Story.state.flag(vent):
		StoryState.LID_OPEN:
			_work.set_lid(vent)
		StoryState.LID_SET:
			if not waits_to_fall():
				_work.hold("pack." + vent)
		_:
			_walker.let_go()


func _place(id: StringName) -> Vector3:
	return WorldOrigin.to_world(_work.level.get_place(id).global_position)
