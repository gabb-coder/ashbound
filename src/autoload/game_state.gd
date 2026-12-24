extends Node
## Session state shared by every peer: the world seed and the player roster.
##
## The host chooses the world seed. NetManager keeps the roster in step with
## the network; other systems read it here and react through EventBus.
##
## Also records whether this peer has a menu open, which is local to it.

## What is played in the world: free roam, or the story (/root/Story).
enum WorldKind { FREE = 0, STORY = 1 }

const MAX_PLAYERS: int = 4
const MAX_WORLD_SEED: int = 0x7FFFFFFF

## Seed of the session's world, the host's choice. Zero means no session.
var world_seed: int = 0

## Seed of the ground under this peer, never zero: there is ground to stand
## on without a session too. Hosting shares this peer's own, joining takes
## the host's, and leaving keeps it, so that the ground a player stands on
## changes only when they join another world. reset() leaves it alone.
var ground_seed: int = randi_range(1, MAX_WORLD_SEED):
	set(value):
		if ground_seed == value:
			return
		ground_seed = value
		if not _is_entering:
			EventBus.ground_seed_changed.emit(value)

## What is played here, a WorldKind. Kept like ground_seed: hosting shares
## this peer's own, joining takes the host's, leaving keeps it, and reset()
## leaves it alone.
var world_kind: WorldKind = WorldKind.FREE:
	set(value):
		if world_kind == value:
			return
		world_kind = value
		if not _is_entering:
			EventBus.world_kind_changed.emit(value)

## Whether a menu is covering the game on this peer. Gameplay input is
## ignored while it is. Not part of the session: reset() leaves it alone.
var menu_open: bool = false:
	set(value):
		if menu_open == value:
			return
		menu_open = value
		EventBus.menu_visibility_changed.emit(value)

## Whether this peer shows arcade hit feedback: damage numbers, the health
## number over targets and the kill banner. Off by default, so that the
## world tells the player what a hit did. A player's own choice: not part of
## the session, and reset() leaves it alone.
var arcade_feedback: bool = false:
	set(value):
		if arcade_feedback == value:
			return
		arcade_feedback = value
		EventBus.arcade_feedback_changed.emit(value)

## While enter_world() is at it, which tells of both changes itself.
var _is_entering: bool = false
var _player_ids: Array[int] = []
## Last known canonical position of each player, by peer id. Kept apart from
## the roster because the solo player has a position without a session.
var _player_positions: Dictionary[int, Vector3] = {}


## Returns false when the peer is already listed or the session is full.
func add_player(peer_id: int) -> bool:
	if has_player(peer_id) or is_full():
		return false
	_player_ids.append(peer_id)
	EventBus.player_joined.emit(peer_id)
	return true


## Returns false when the peer was not listed.
func remove_player(peer_id: int) -> bool:
	if not has_player(peer_id):
		return false
	_player_ids.erase(peer_id)
	EventBus.player_left.emit(peer_id)
	return true


func has_player(peer_id: int) -> bool:
	return _player_ids.has(peer_id)


## Peer ids in ascending order, so every peer iterates players the same way.
func get_player_ids() -> Array[int]:
	var ids: Array[int] = _player_ids.duplicate()
	ids.sort()
	return ids


func player_count() -> int:
	return _player_ids.size()


func is_full() -> bool:
	return _player_ids.size() >= MAX_PLAYERS


## `kind` of world on the ground of `seed_of_ground`, both at once: whoever
## hears of either finds the other one there already, and so may ask how high
## the ground is. The kind is told of first, and each only if it is new.
func enter_world(kind: WorldKind, seed_of_ground: int) -> void:
	var is_other_kind: bool = kind != world_kind
	var is_other_ground: bool = seed_of_ground != ground_seed
	_is_entering = true
	world_kind = kind
	ground_seed = seed_of_ground
	_is_entering = false
	if is_other_kind:
		EventBus.world_kind_changed.emit(world_kind)
	if is_other_ground:
		EventBus.ground_seed_changed.emit(ground_seed)


func set_player_position(peer_id: int, world_position: Vector3) -> void:
	_player_positions[peer_id] = world_position


func has_player_position(peer_id: int) -> bool:
	return _player_positions.has(peer_id)


func get_player_position(peer_id: int) -> Vector3:
	return _player_positions.get(peer_id, Vector3.ZERO)


func clear_player_position(peer_id: int) -> void:
	_player_positions.erase(peer_id)


## Forgets where everyone was: the world they stood in is being replaced.
func clear_player_positions() -> void:
	_player_positions.clear()


## Removes every player, announcing each one, and clears the world seed.
func reset() -> void:
	for peer_id: int in get_player_ids():
		remove_player(peer_id)
	world_seed = 0
