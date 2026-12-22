class_name PlayerStateSync
extends Node
## Carries each player's movement and shots between peers. A peer sends only
## its own player's state; what it receives is applied to its copies of the
## other peers' players. The host uses only movement a body could have made
## (MovementWatch), and sends a player whose peer goes on reporting anything
## else back to where it was. Lives below the PlayerSpawner under the same
## name on every peer, since state is sent to this node.

## The spawner whose players this node keeps in step. Set by the spawner.
var players: PlayerSpawner
## How often this peer sends its own player's state.
var send_rate_hz: float = 20.0
## How far a reported shot may start from where its player was last heard to
## be, in metres. Covers eye height plus movement since that update.
var shot_origin_tolerance: float = 4.0

var _send_wait: float = 0.0
var _shot_limiter: ClaimRateLimiter = ClaimRateLimiter.new()
var _watch: MovementWatch


func _ready() -> void:
	_watch = MovementWatch.new()
	add_child(_watch)
	_watch.sent_back.connect(_on_sent_back)
	EventBus.player_left.connect(_shot_limiter.forget)
	EventBus.local_shot_fired.connect(_on_local_shot_fired)


func _physics_process(delta: float) -> void:
	var local_player: Player = players.get_local_player()
	if local_player == null or not players.session_is_live() or not players.is_placed():
		return
	_send_wait -= delta
	if _send_wait > 0.0:
		return
	_send_wait = 1.0 / send_rate_hz
	_receive_player_state.rpc(
		NetManager.session_time(),
		local_player.get_world_position(),
		local_player.get_yaw(),
		local_player.get_pitch(),
		local_player.get_state_flags(),
	)


## Applies movement reported by `peer_id` for its own player. `sent_at` is
## that peer's reading of the session clock in seconds, `world_position` is canonical and `flags`
## are PlayerStateFlags. Reports for players this peer does not know, or for
## its own player, are ignored. So are, on the host, those that a body could
## not have made; the others it also keeps as that player's trail, for judging
## where they fired from.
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
	if NetManager.is_host() and not _watch.admit(peer_id, sent_at, world_position, flags):
		return
	player.push_remote_state(sent_at, _now(), world_position, yaw, pitch, flags)
	if NetManager.is_host():
		var stance: PlayerStance.Kind = PlayerStateFlags.stance_of(flags)
		var height: float = PlayerStance.height_for(stance, player.movement_settings)
		Combat.lag_compensation.record_player(peer_id, sent_at, world_position, height)


## Host: `peer_id`'s player is at `world_position` (canonical) from now on,
## because the host has just told that peer so. What it reports is judged
## from there.
func expect(peer_id: int, world_position: Vector3) -> void:
	_watch.expect(peer_id, world_position)


## Flies a round `peer_id` reported for its own player: from `origin`
## (canonical) along `direction`, fired at `fire_time` on the session clock.
## Rounds shown this way are cosmetic, so a report that is implausible, or
## that comes faster than the weapon fires, is simply dropped.
func apply_remote_shot(
	peer_id: int, origin: Vector3, direction: Vector3, fire_time: float
) -> void:
	var player: Player = players.get_player(peer_id)
	if player == null or player.is_local():
		return
	if not Shot.is_plausible(origin, direction, fire_time):
		return
	if not HitValidator.is_fire_time_plausible(NetManager.session_time() - fire_time):
		return
	if not GameState.has_player_position(peer_id):
		return
	if GameState.get_player_position(peer_id).distance_to(origin) > shot_origin_tolerance:
		return
	var weapon: WeaponData = player.get_weapon_data()
	if _shot_limiter.allow(peer_id, weapon.seconds_per_shot(), fire_time):
		player.show_remote_shot(Shot.create(origin, direction, fire_time, weapon, peer_id), _now())


## `sent_at` is the sender's reading of the session clock in seconds;
## `world_position` is canonical.
## The sender can only ever move its own player.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _receive_player_state(
	sent_at: float, world_position: Vector3, yaw: float, pitch: float, flags: int
) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	var state: Callable = apply_player_state.bind(sender, sent_at, world_position, yaw, pitch, flags)
	NetManager.links.deliver(sender, state, false)


## `origin` is canonical and `fire_time` is on the session clock. The sender
## can only ever show shots from its own player.
@rpc("any_peer", "call_remote", "unreliable")
func _receive_shot(origin: Vector3, direction: Vector3, fire_time: float) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	var shot: Callable = apply_remote_shot.bind(sender, origin, direction, fire_time)
	NetManager.links.deliver(sender, shot, false)


## The host does not believe where this peer's own player went, and puts it
## back at `world_position` (canonical).
@rpc("authority", "call_remote", "reliable")
func _receive_placement(world_position: Vector3) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	NetManager.links.deliver(sender, _take_placement.bind(world_position), true)


func _take_placement(world_position: Vector3) -> void:
	var local_player: Player = players.get_local_player()
	if world_position.is_finite() and local_player != null and players.session_is_live():
		local_player.place(world_position)


func _on_sent_back(peer_id: int, world_position: Vector3) -> void:
	if multiplayer.get_peers().has(peer_id):
		_receive_placement.rpc_id(peer_id, world_position)


func _on_local_shot_fired(origin: Vector3, direction: Vector3, fire_time: float) -> void:
	if players.session_is_live():
		_receive_shot.rpc(origin, direction, fire_time)


## Seconds on this peer's own clock: when things arrive here.
func _now() -> float:
	return NetManager.local_time()
