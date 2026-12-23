class_name MovementWatch
extends Node
## Host only: believes or refuses what the other players' peers report of
## their movement (WatchedPlayer), and says when one has to be sent back. A
## child of PlayerStateSync, which asks it about every report and does the
## sending.
##
## The last believed place is the one everything on the host goes by
## (GameState): where shots start, who can be revived, which ground is kept.
## Nobody is thrown out of a session for what this finds.

## Player `peer_id` has to go back to `world_position` (canonical).
signal sent_back(peer_id: int, world_position: Vector3)

var limits: MovementLimits = preload("res://src/net/default_movement_limits.tres")
## The same as the players' own (player.tscn).
var movement: PlayerMovementSettings = preload("res://src/player/default_movement_settings.tres")

var _watched: Dictionary[int, WatchedPlayer] = {}
var _surroundings: MovementSurroundings


func _ready() -> void:
	_surroundings = WorldSurroundings.new(get_viewport().find_world_3d(), limits, movement)
	EventBus.player_left.connect(_forget)
	EventBus.session_started.connect(_forget_everyone)
	EventBus.session_ended.connect(_forget_everyone.unbind(1))
	EventBus.player_respawned.connect(_on_player_respawned)
	EventBus.player_condition_changed.connect(_on_player_condition_changed)
	EventBus.story_carry_changed.connect(_on_story_carry_changed.unbind(4))


## Whether to use the report that `peer_id`'s player was at `world_position`
## (canonical) with `flags` (PlayerStateFlags) at `sent_at` by its clock.
func admit(peer_id: int, sent_at: float, world_position: Vector3, flags: int) -> bool:
	var watched: WatchedPlayer = _watch(peer_id)
	var is_good: bool = watched.take(
		sent_at, world_position, PlayerStateFlags.stance_of(flags), NetManager.session_time(),
		_surroundings,
	)
	if watched.starts_refusals:
		EventBus.movement_refused.emit(peer_id, watched.verdict)
	if watched.must_go_back:
		_send_back(peer_id, watched)
	return is_good


## The host has just told `peer_id` that its player is at `world_position`
## (canonical). Everything on the host takes it to be there from now on.
## `gets_up` is for one that lies dead until it hears of it.
func expect(peer_id: int, world_position: Vector3, gets_up: bool = false) -> void:
	_watch(peer_id).judge.expect(world_position, NetManager.session_time(), gets_up)
	GameState.set_player_position(peer_id, world_position)


func _send_back(peer_id: int, watched: WatchedPlayer) -> void:
	var back_to: Vector3 = watched.judge.footing.place
	var reason: String = MovementJudge.Verdict.find_key(watched.verdict)
	push_warning("Player %d is sent back to %s: %s" % [peer_id, back_to, reason])
	watched.judge.send_back(NetManager.session_time())
	GameState.set_player_position(peer_id, back_to)
	sent_back.emit(peer_id, back_to)


func _watch(peer_id: int) -> WatchedPlayer:
	if not _watched.has(peer_id):
		_watched[peer_id] = WatchedPlayer.new(limits, movement)
	return _watched[peer_id]


func _forget(peer_id: int) -> void:
	_watched.erase(peer_id)


func _forget_everyone() -> void:
	_watched.clear()


## Whether this peer judges player `peer_id`: the host, everyone but itself.
func _judges(peer_id: int) -> bool:
	return NetManager.is_host() and peer_id != NetManager.local_peer_id()


func _on_player_respawned(peer_id: int, world_position: Vector3) -> void:
	if _judges(peer_id):
		expect(peer_id, world_position, true)


func _on_player_condition_changed(peer_id: int, condition: int, _timer_ends_at: float) -> void:
	if _judges(peer_id):
		var is_down: bool = condition != PlayerCondition.Kind.ALIVE
		_watch(peer_id).judge.set_down(is_down, NetManager.session_time())


## Whoever had the lid before is not named, so everyone is looked at.
func _on_story_carry_changed() -> void:
	for peer_id: int in _watched:
		var carries: bool = Story.carried_by(peer_id) != &""
		_watched[peer_id].judge.set_carrying(carries, NetManager.session_time())
