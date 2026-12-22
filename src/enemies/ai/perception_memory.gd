class_name PerceptionMemory
extends RefCounted
## Everything one monster has sensed and still remembers: a PlayerMemory for
## each player it has seen, the sounds and hits that have come in since its
## brain last took them, and the latest of each kind, which it remembers for
## memory_seconds. Pure: Perception feeds it what the scene shows.
##
## What it attends to first (focus) is a spotted player, then a threatening
## noise, then the bearing of a hit, then a packmate's call, then a sound of
## someone about. Among spotted players, one in sight comes before one out of
## it, and then the nearest.

var settings: PerceptionSettings

var _players: Dictionary[int, PlayerMemory] = {}
## The latest percept of each kind, by Percept.Kind.
var _latest: Dictionary[int, Percept] = {}
## Percepts that came in since the last take_new().
var _new: Array[Percept] = []


func _init(perception_settings: PerceptionSettings) -> void:
	settings = perception_settings


## It sees player `peer` at `at` (feet, canonical), moving at `velocity`,
## facing `yaw`, in `condition`, protected or not (`shielded`), at `now`,
## gaining `gain` awareness.
func saw(
	peer: int, at: Vector3, velocity: Vector3, yaw: float, condition: PlayerCondition.Kind,
	gain: float, now: float, shielded: bool = false,
) -> void:
	var memory: PlayerMemory = _players.get(peer)
	if memory == null:
		memory = PlayerMemory.new(peer, settings)
		_players[peer] = memory
	memory.see(at, velocity, yaw, condition, gain, now, shielded)


## A look `elapsed` s after the last one is over: every player it remembers
## that is not in `seen` went unseen.
func missed_all_but(seen: Array[int], elapsed: float, now: float) -> void:
	for peer: int in _players:
		if not seen.has(peer):
			_players[peer].miss(elapsed, now)


## A sound or hit came in: new for the brain, and the latest of its kind.
func add(percept: Percept) -> void:
	_new.append(percept)
	var latest: Percept = _latest.get(percept.kind)
	if latest == null or percept.time >= latest.time:
		_latest[percept.kind] = percept


## Every percept that came in since the last call, the one that matters
## most first (Percept.outranks).
func take_new() -> Array[Percept]:
	if _new.is_empty():
		return _new
	var taken: Array[Percept] = _new
	_new = []
	taken.sort_custom(Percept.outranks)
	return taken


## Forgets the players unseen for memory_seconds and the percepts older
## than that.
func expire(now: float) -> void:
	for peer: int in _players.keys():
		if _players[peer].is_expired(now):
			_players.erase(peer)
	for kind: int in _latest.keys():
		if now - _latest[kind].time > settings.memory_seconds:
			_latest.erase(kind)


## Forgets player `peer` entirely.
func forget(peer: int) -> void:
	_players.erase(peer)


## Forgets every remembered sound and hit (the brain has looked into them),
## not the players.
func clear_percepts() -> void:
	_latest.clear()
	_new.clear()


## What it knows of player `peer`, or null.
func get_player(peer: int) -> PlayerMemory:
	return _players.get(peer)


## What it knows of every player it remembers, in no set order.
func players() -> Array[PlayerMemory]:
	var all: Array[PlayerMemory] = []
	all.assign(_players.values())
	return all


## The players it has spotted, in peer order.
func spotted() -> Array[int]:
	var peers: Array[int] = []
	for peer: int in _players:
		if _players[peer].spotted:
			peers.append(peer)
	peers.sort()
	return peers


## The latest remembered percept of `kind`, or null.
func latest(kind: Percept.Kind) -> Percept:
	return _latest.get(kind)


## What it attends to first, seen from `from` (canonical) at `now`: a
## spotted player (kind SIGHT, with its peer and where it was last seen),
## else the latest remembered percept of the most pressing kind; null when
## it knows of nothing.
func focus(from: Vector3, now: float) -> Percept:
	var target: PlayerMemory = _nearest_spotted(from)
	if target != null:
		var sighting: Percept = Percept.new(
			Percept.Kind.SIGHT, target.position_at(now), target.seen_at, Percept.SEEN_CERTAINTY
		)
		sighting.peer_id = target.peer_id
		return sighting
	var best: Percept = null
	for kind: int in _latest:
		if best == null or Percept.outranks(_latest[kind], best):
			best = _latest[kind]
	return best


func _nearest_spotted(from: Vector3) -> PlayerMemory:
	var best: PlayerMemory = null
	var best_distance: float = INF
	for memory: PlayerMemory in _players.values():
		if not memory.spotted:
			continue
		var distance: float = memory.seen_position.distance_to(from)
		var better: bool = best == null or (memory.visible and not best.visible)
		if not better and memory.visible == best.visible:
			better = distance < best_distance
		if better:
			best = memory
			best_distance = distance
	return best
