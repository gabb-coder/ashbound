class_name RoundSimulator
extends Node
## Flies every round in the scene: this peer's own and the ones other peers
## report. Each physics step a round moves along its Ballistics path and is
## cast against the world one straight piece at a time, so nothing lands
## sooner than the round could get there.
##
## Every peer flies every round the same way. What a round does to health is
## the host's decision; here a landing is only announced.

## A round left a barrel on this peer's copy of the scene. `owned` is true
## when this peer fired it.
signal round_launched(shot: Shot, owned: bool)
## A round struck something. `velocity` is the round's at that moment and
## `owned` is true when this peer fired it.
signal round_landed(shot: Shot, hit: HitscanResult, velocity: Vector3, owned: bool)
## A round flew the straight piece from `from` to `to` (local scene space).
## For what it passes on the way.
signal round_flew(shot: Shot, from: Vector3, to: Vector3, owned: bool)

## Distance over which a tracer that starts at the muzzle joins the round's
## true path from the eye, m.
@export var tracer_join_distance: float = 12.0

var _rounds: Array[LiveRound] = []


func _physics_process(delta: float) -> void:
	for index: int in range(_rounds.size() - 1, -1, -1):
		if not _advance(_rounds[index], delta):
			_rounds.remove_at(index)


## Starts flying `shot`. It covers its first step's travel at once, so a
## close hit shows on the frame of the shot. `exclude` are bodies it passes
## through, `tracer` an optional streak to draw along it (already in the
## tree) and `muzzle_offset` where that streak starts relative to the shot's
## origin.
func launch(
	shot: Shot,
	exclude: Array[RID] = [],
	owned: bool = false,
	tracer: Tracer = null,
	muzzle_offset: Vector3 = Vector3.ZERO,
) -> void:
	var live: LiveRound = LiveRound.new()
	live.shot = shot
	live.flight = Ballistics.new(shot.direction, shot.weapon)
	live.exclude = exclude
	live.owned = owned
	live.tracer = tracer
	live.muzzle_offset = muzzle_offset
	round_launched.emit(shot, owned)
	if _advance(live, 1.0 / Engine.physics_ticks_per_second):
		_rounds.append(live)


func get_round_count() -> int:
	return _rounds.size()


## Drops every round in flight, with its tracer.
func clear() -> void:
	for live: LiveRound in _rounds:
		if is_instance_valid(live.tracer):
			live.tracer.queue_free()
	_rounds.clear()


## Moves a round on by `delta` seconds. Returns false once it has landed or
## is spent.
func _advance(live: LiveRound, delta: float) -> bool:
	var from_time: float = live.age
	live.age += delta
	var origin: Vector3 = WorldOrigin.to_local(live.shot.origin)
	var space: PhysicsDirectSpaceState3D = get_viewport().find_world_3d().direct_space_state
	var points: PackedVector3Array = live.flight.path_between(from_time, live.age)
	var flown: float = 0.0
	var total: float = _length_of(points)
	for index: int in range(1, points.size()):
		var from: Vector3 = origin + points[index - 1]
		var to: Vector3 = origin + points[index]
		var hit: HitscanResult = Hitscan.cast_between(space, from, to, live.exclude)
		if hit.did_hit:
			flown += from.distance_to(hit.end_position)
			var share: float = flown / total if total > 0.0 else 0.0
			var hit_time: float = lerpf(from_time, live.age, share)
			_draw(live, hit.end_position, origin, true)
			round_flew.emit(live.shot, from, hit.end_position, live.owned)
			round_landed.emit(live.shot, hit, live.flight.velocity_at(hit_time), live.owned)
			return false
		round_flew.emit(live.shot, from, to, live.owned)
		flown += from.distance_to(to)
	var head: Vector3 = origin + points[points.size() - 1]
	var spent: bool = live.flight.is_spent(live.age)
	_draw(live, head, origin, spent)
	return not spent


## Moves the round's tracer to where the round now is.
func _draw(live: LiveRound, head: Vector3, origin: Vector3, ended: bool) -> void:
	if not is_instance_valid(live.tracer):
		return
	var joined: float = smoothstep(0.0, tracer_join_distance, head.distance_to(origin))
	var drawn: Vector3 = head + live.muzzle_offset * (1.0 - joined)
	var speed: float = live.flight.velocity_at(live.age).length()
	if ended:
		live.tracer.finish(drawn, speed)
	else:
		live.tracer.fly_to(drawn, speed)


func _length_of(points: PackedVector3Array) -> float:
	var length: float = 0.0
	for index: int in range(1, points.size()):
		length += points[index - 1].distance_to(points[index])
	return length


## One round in flight.
class LiveRound:
	extends RefCounted
	var shot: Shot
	var flight: Ballistics
	## Seconds flown.
	var age: float = 0.0
	var exclude: Array[RID] = []
	var owned: bool = false
	var tracer: Tracer
	var muzzle_offset: Vector3 = Vector3.ZERO
