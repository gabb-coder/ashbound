class_name PlayerStateSync
extends Node
## Carries each player's movement and shots between peers. A peer sends only
## its own player's state; what it receives is applied to its copies of the
## other peers' players. Lives below the PlayerSpawner under the same name
## on every peer, since state is sent to this node.

const MILLISECONDS_PER_SECOND: float = 1000.0

## The spawner whose players this node keeps in step. Set by the spawner.
var players: PlayerSpawner
## How often this peer sends its own player's state.
var send_rate_hz: float = 20.0
## Slack in metres on a weapon's range when judging whether a reported shot
## could have come from where its player is.
var shot_range_tolerance: float = 4.0
## Makes what this peer receives late, uneven or lossy. Only for checks; null
## in a real session.
var link: LinkConditioner

var _send_wait: float = 0.0
var _shot_limiter: ClaimRateLimiter = ClaimRateLimiter.new()


func _ready() -> void:
	EventBus.player_left.connect(_shot_limiter.forget)
	EventBus.local_shot_fired.connect(_on_local_shot_fired)


func _process(_delta: float) -> void:
	if link != null:
		link.release_due(_now())


func _physics_process(delta: float) -> void:
	var local_player: Player = players.get_local_player()
	if local_player == null or not players.session_is_live():
		return
	_send_wait -= delta
	if _send_wait > 0.0:
		return
	_send_wait = 1.0 / send_rate_hz
	_receive_player_state.rpc(
		_now(),
		local_player.get_world_position(),
		local_player.get_yaw(),
		local_player.get_pitch(),
		local_player.get_state_flags(),
	)


## Applies movement reported by `peer_id` for its own player. `sent_at` is
## that peer's clock in seconds, `world_position` is canonical and `flags`
## are PlayerStateFlags. Reports for players this peer does not know, or for
## its own player, are ignored.
func apply_player_state(
	peer_id: int, sent_at: float, world_position: Vector3, yaw: float, pitch: float, flags: int
) -> void:
	var player: Player = players.get_player(peer_id)
	if player == null or player.is_local():
		return
	if not world_position.is_finite() or not is_finite(yaw) or not is_finite(pitch):
		return
	if not is_finite(sent_at):
		return
	player.push_remote_state(sent_at, _now(), world_position, yaw, pitch, flags)


## Draws a shot `peer_id` reported for its own player. Shots shown this way
## are cosmetic, so a report that is implausible, or that comes faster than
## the weapon fires, is simply dropped.
func apply_remote_shot(peer_id: int, end_world_position: Vector3, did_hit: bool) -> void:
	var player: Player = players.get_player(peer_id)
	if player == null or player.is_local() or not end_world_position.is_finite():
		return
	var weapon: WeaponData = player.get_weapon_data()
	var reach: float = weapon.max_range + shot_range_tolerance
	if player.get_world_position().distance_to(end_world_position) > reach:
		return
	if _shot_limiter.allow(peer_id, weapon.seconds_per_shot(), _now()):
		player.show_remote_shot(end_world_position, did_hit)


## `sent_at` is the sender's clock in seconds; `world_position` is canonical.
## The sender can only ever move its own player.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _receive_player_state(
	sent_at: float, world_position: Vector3, yaw: float, pitch: float, flags: int
) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	_deliver(apply_player_state.bind(sender, sent_at, world_position, yaw, pitch, flags))


## `end_world_position` is canonical. The sender can only ever show shots
## from its own player.
@rpc("any_peer", "call_remote", "unreliable")
func _receive_shot(end_world_position: Vector3, did_hit: bool) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	_deliver(apply_remote_shot.bind(sender, end_world_position, did_hit))


## Applies something received now, or hands it to the link conditioner to
## apply late or never.
func _deliver(action: Callable) -> void:
	if link == null:
		action.call()
	else:
		link.submit(_now(), action)


func _on_local_shot_fired(end_world_position: Vector3, did_hit: bool) -> void:
	if players.session_is_live():
		_receive_shot.rpc(end_world_position, did_hit)


func _now() -> float:
	return Time.get_ticks_msec() / MILLISECONDS_PER_SECOND
