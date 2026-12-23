class_name StoryMessages
extends Node
## Tells every peer what the host decides about the story, and keeps what
## this peer knows of it. Child "Messages" of /root/Story, at the same path
## on every peer; Story is what everything else talks to.
##
## A guest is sent everything as it joins, and takes nothing from the host
## before that. Each change carries a revision: a guest that has missed one
## asks for everything again until it comes, rather than waiting.

## Host only: player `peer_id` starts or stops holding E on `id`, they say.
signal hold_asked(peer_id: int, id: StringName, holding: bool)

## The least time between two times a guest asks for everything, and between
## two times it is sent it, s.
@export var catch_up_interval: float = 1.0
## How long a guest that has joined waits to be sent everything before it
## asks, s: longer than that takes on any link worth playing on.
@export var first_wait: float = 4.0
## How many hold requests a second each guest is listened to, after a few
## at once.
@export var hold_requests_per_second: float = 10.0

var state: StoryState = StoryState.new()
var live: StoryLive = StoryLive.new()
var lines: StoryLinesSaid = StoryLinesSaid.new()
## Guest: whether this session's host has told it its story.
var is_caught_up: bool = false

var _wants_catch_up: bool = false
var _ask_in: float = 0.0
## Host: when each guest was last sent everything, s on this peer's clock.
var _sent_at: Dictionary[int, float] = {}
var _hold_limiter: ClaimRateLimiter = ClaimRateLimiter.new()


func _process(delta: float) -> void:
	_ask_in = maxf(_ask_in - delta, 0.0)
	if _wants_catch_up and _ask_in == 0.0 and _is_story() and _has_host():
		_ask_in = catch_up_interval
		_request_catch_up.rpc_id(NetManager.HOST_PEER_ID)
	_start_lines()


## Guest, as its session starts: the host tells it its story by itself, and
## is asked for it if that takes long.
func expect_host() -> void:
	is_caught_up = false
	_wants_catch_up = true
	_ask_in = first_wait


## As a session ends: nothing more comes from its host or its guests.
func forget_session() -> void:
	is_caught_up = false
	_wants_catch_up = false
	_sent_at.clear()
	lines.forget_waiting()


func forget_peer(peer_id: int) -> void:
	_sent_at.erase(peer_id)
	_hold_limiter.forget(peer_id)


## Host: sends `peer_id` the whole story as it is now.
func send_everything(peer_id: int) -> void:
	_sent_at[peer_id] = NetManager.local_time()
	var snapshot: Dictionary = state.to_dictionary()
	snapshot["lines"] = PackedStringArray(lines.played)
	_catch_up.rpc_id(peer_id, snapshot, state.content_version)
	for lid_id: StringName in live.carry_ids():
		var carry: StoryCarry = live.get_carry(lid_id)
		_set_carry.rpc_id(peer_id, lid_id, carry.peer_id, carry.world_position, carry.yaw)
	for id: StringName in live.hold_ids():
		var hold: StoryHold = live.get_hold(id)
		_set_hold.rpc_id(peer_id, id, hold.peer_ids, hold.started_at, hold.ends_at, false)
	if lines.last_id != &"":
		_play_line.rpc_id(peer_id, lines.last_id, lines.last_starts_at)


func ask_hold(id: StringName, holding: bool) -> void:
	if _is_story() and _has_host():
		_request_hold.rpc_id(NetManager.HOST_PEER_ID, id, holding)


@rpc("authority", "call_local", "reliable")
func _apply_changes(revision: int, changes: Dictionary) -> void:
	_deliver(_take_changes.bind(revision, changes))


@rpc("authority", "call_local", "reliable")
func _play_line(line_id: StringName, starts_at: float) -> void:
	_deliver(_take_line.bind(line_id, starts_at))


## Sent again, with new times, whenever someone joins or leaves the hold.
@rpc("authority", "call_local", "reliable")
func _set_hold(
	id: StringName, peer_ids: PackedInt32Array, started_at: float, ends_at: float, completed: bool
) -> void:
	_deliver(_take_hold.bind(id, peer_ids, started_at, ends_at, completed))


## `world_position` is canonical.
@rpc("authority", "call_local", "reliable")
func _set_carry(lid_id: StringName, peer_id: int, world_position: Vector3, yaw: float) -> void:
	_deliver(_take_carry.bind(lid_id, peer_id, world_position, yaw))


## `snapshot` is the host's StoryState, and in "lines" what has been said.
@rpc("authority", "call_remote", "reliable")
func _catch_up(snapshot: Dictionary, content_version: int) -> void:
	_deliver(_take_catch_up.bind(snapshot, content_version))


@rpc("any_peer", "call_remote", "reliable")
func _request_hold(id: StringName, holding: bool) -> void:
	_deliver(_take_hold_request.bind(multiplayer.get_remote_sender_id(), id, holding))


@rpc("any_peer", "call_remote", "reliable")
func _request_catch_up() -> void:
	_deliver(_take_catch_up_request.bind(multiplayer.get_remote_sender_id()))


## Runs `change`, made by the RPC being received, as its sender's link
## (NetManager.links) delivers what that sender sends reliably.
func _deliver(change: Callable) -> void:
	NetManager.links.deliver(multiplayer.get_remote_sender_id(), change, true)


func _take_changes(revision: int, changes: Dictionary) -> void:
	if not _listens() or revision <= state.revision:
		return
	if revision != state.revision + 1 or not StoryState.is_sound(changes):
		_wants_catch_up = true
		return
	var differ: Dictionary[StringName, Variant] = state.differing(changes)
	state.revision = revision
	state.apply(differ)
	_announce(differ)


func _take_line(line_id: StringName, starts_at: float) -> void:
	if _listens() and is_finite(starts_at):
		lines.take(line_id, starts_at)
		_start_lines()


func _take_hold(
	id: StringName, peer_ids: PackedInt32Array, started_at: float, ends_at: float, completed: bool
) -> void:
	if _listens() and is_finite(started_at) and is_finite(ends_at):
		live.take_hold(id, peer_ids, started_at, ends_at, completed)


func _take_carry(lid_id: StringName, peer_id: int, world_position: Vector3, yaw: float) -> void:
	if _listens() and world_position.is_finite() and is_finite(yaw):
		live.take_carry(lid_id, peer_id, world_position, yaw)


## Takes the host's story whole. What this peer had is gone: a story of its
## own, or the same one with something missing.
func _take_catch_up(snapshot: Dictionary, content_version: int) -> void:
	if _is_host():
		return
	var told: StoryState = StoryState.from_dictionary(snapshot)
	if content_version != StoryState.CONTENT_VERSION or told == null:
		push_warning("The host's story is another version: %d" % content_version)
		# Later: what received this is still at work on the connection.
		NetManager.end_session.call_deferred(NetManager.END_OTHER_VERSION)
		return
	var differ: Dictionary[StringName, Variant] = state.differing(told.values)
	for key: StringName in state.values:
		if not told.values.has(key):
			differ[key] = null
	state = told
	if not is_caught_up:
		lines.forget()
	is_caught_up = true
	_wants_catch_up = false
	live.end_holds()
	if snapshot.get("lines") is PackedStringArray:
		lines.catch_up(snapshot["lines"])
	_announce(differ)


## Letting go is always heard, or a hold could go on by itself.
func _take_hold_request(sender: int, id: StringName, holding: bool) -> void:
	if not _is_host() or not _is_story() or not GameState.has_player(sender):
		return
	if id == &"" or id.length() > StoryState.MAX_NAME_LENGTH:
		return
	var lets_go: bool = not holding and live.is_holding(sender, id)
	var now: float = NetManager.local_time()
	if lets_go or _hold_limiter.allow(sender, 1.0 / hold_requests_per_second, now):
		hold_asked.emit(sender, id, holding)


func _take_catch_up_request(sender: int) -> void:
	if not _is_host() or not _is_story() or not multiplayer.get_peers().has(sender):
		return
	if NetManager.local_time() - _sent_at.get(sender, -INF) >= catch_up_interval:
		send_everything(sender)


## Tells this peer of `differ`. What a listener changes on hearing of one is
## told at once, so it is not told again here as it was before.
func _announce(differ: Dictionary[StringName, Variant]) -> void:
	for key: StringName in differ:
		if is_same(state.get_value(key), differ[key]):
			EventBus.story_changed.emit(key, differ[key])
	if differ.has(StoryState.STEP) or differ.has(StoryState.CHAPTER):
		EventBus.story_step_changed.emit(
			state.flag(StoryState.CHAPTER), state.flag(StoryState.STEP)
		)


func _start_lines() -> void:
	if _is_host() or (is_caught_up and NetManager.clock.is_synced()):
		lines.start_waiting()


## Whether what the host says can be taken in: on a guest, only on top of
## all that went before.
func _listens() -> bool:
	return _is_host() or is_caught_up


func _has_host() -> bool:
	return not _is_host() and multiplayer.get_peers().has(NetManager.HOST_PEER_ID)


func _is_story() -> bool:
	return GameState.world_kind == GameState.WorldKind.STORY


func _is_host() -> bool:
	return NetRole.is_host(self)
