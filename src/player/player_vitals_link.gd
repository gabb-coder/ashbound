class_name PlayerVitalsLink
extends Node
## Ties one Player to its health as the host reports it (PlayerHealth). On
## every peer it carries the player's ReviveTrigger: an Area3D, a child of
## the Player, on the Interactable layer only while the player is DOWNED and
## on no layer otherwise, so rounds and hitscan never meet it. For another
## peer's player it hands PlayerRemote the condition and whether it is
## reviving someone, which that peer's owner shows too.
##
## On the player's own peer it also:
## - gates input (PlayerInput.condition) and puts the body down or lets it
##   up (DEAD stays down, as other peers draw it);
## - lowers the weapon while not ALIVE or while reviving someone;
## - when hurt, kicks the camera (CameraRig.add_hurt, cosmetic) and slows
##   the motor a moment (PlayerLocomotion.speed_scale), never a push;
## - moves the body where the host respawns it: a teleport, one of the few
##   direct position writes;
## - each physics tick looks for a downed teammate's trigger in reach, for
##   the HUD's prompt (local_revive_target_changed), and while interact is
##   held asks the host to let it revive them.
##
## Created by Player._ready. It reads the condition, and any revive this
## player is doing, to start from in its own _ready, so the host's word may
## arrive before or after the player spawns (a joiner's catch-up).

const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
const DOWNED: PlayerCondition.Kind = PlayerCondition.Kind.DOWNED

var _player: Player
var _input: PlayerInput
var _head: CameraRig
## Runs this peer's own player; null on other peers' players.
var _locomotion: PlayerLocomotion
## Runs another peer's player; null on this peer's own.
var _remote: PlayerRemote
var _peer_id: int = 0
var _condition: PlayerCondition.Kind = ALIVE
var _trigger: Area3D
## Finds the downed teammate in reach; null on other peers' players.
var _search: ReviveSearch
## The downed player the host says this one is reviving, 0 for none.
var _reviving_target: int = 0
## The downed teammate in reach, as last announced; 0 for none.
var _reach_target: int = 0
## The teammate the host was last asked to let this player revive, 0 for none.
var _asked_target: int = 0
## Seconds left of the current flinch.
var _flinch_left: float = 0.0


## `locomotion` is set on this peer's own player and `remote` on another
## peer's; the other is null.
func _init(
	player: Player, input: PlayerInput, head: CameraRig, locomotion: PlayerLocomotion,
	remote: PlayerRemote,
) -> void:
	name = &"VitalsLink"
	_player = player
	_input = input
	_head = head
	_locomotion = locomotion
	_remote = remote
	if locomotion != null:
		_search = ReviveSearch.new(player)


func _ready() -> void:
	_peer_id = _player.get_multiplayer_authority()
	_trigger = ReviveSearch.make_trigger(Combat.player_health.settings.revive_range)
	_player.add_child(_trigger)
	EventBus.player_condition_changed.connect(_on_player_condition_changed)
	EventBus.revive_progress_changed.connect(_on_revive_progress_changed)
	set_physics_process(_locomotion != null)
	if _locomotion != null:
		EventBus.player_hurt.connect(_on_player_hurt)
		EventBus.player_respawned.connect(_on_player_respawned)
	_set_reviving(Combat.player_health.revive_target_of(_peer_id))
	_apply_condition(Combat.player_health.get_condition(_peer_id))


func _exit_tree() -> void:
	if _asked_target != 0:
		Combat.player_health.request_revive(_asked_target, false)
		_asked_target = 0
	if _reach_target != 0:
		_reach_target = 0
		EventBus.local_revive_target_changed.emit(0)


func _physics_process(delta: float) -> void:
	_step_flinch(delta)
	_step_revive_search()


## The player's condition as the host last reported it.
func get_condition() -> PlayerCondition.Kind:
	return _condition


## False while the weapon has to stay lowered: the player is not ALIVE, or
## is reviving someone.
func allows_weapon() -> bool:
	return _condition == ALIVE and _reviving_target == 0


## The area other players' revive searches find while this one is DOWNED.
func get_trigger() -> Area3D:
	return _trigger


## The downed teammate this peer's own player could revive from where it
## stands, 0 for none.
func get_reach_target() -> int:
	return _reach_target


func _apply_condition(condition: PlayerCondition.Kind) -> void:
	_condition = condition
	_trigger.collision_layer = PhysicsLayers.INTERACTABLE if condition == DOWNED else 0
	if condition != ALIVE:
		_set_reviving(0)
	if _remote != null:
		_remote.set_condition(condition)
	if _locomotion != null:
		_input.condition = condition
		_locomotion.set_downed(condition != ALIVE)


func _step_flinch(delta: float) -> void:
	if _flinch_left <= 0.0:
		return
	_flinch_left -= delta
	if _flinch_left <= 0.0:
		_end_flinch()


func _end_flinch() -> void:
	_flinch_left = 0.0
	_locomotion.speed_scale = 1.0


## Announces the downed teammate in reach (see ReviveSearch) when it
## changes, and asks the host once when interact is held on one, and again
## to let go when it is released, out of reach or someone else.
func _step_revive_search() -> void:
	var target: int = _search.find() if _condition == ALIVE else 0
	if target != _reach_target:
		_reach_target = target
		EventBus.local_revive_target_changed.emit(target)
	var wanted: int = target if _input.interact_held() else 0
	if wanted == _asked_target:
		return
	if _asked_target != 0:
		Combat.player_health.request_revive(_asked_target, false)
	_asked_target = wanted
	if wanted != 0:
		Combat.player_health.request_revive(wanted, true)


func _on_player_condition_changed(peer_id: int, condition: int, _timer_ends_at: float) -> void:
	if peer_id == _peer_id and condition >= 0 and condition < PlayerCondition.Kind.size():
		_apply_condition(condition as PlayerCondition.Kind)


func _on_revive_progress_changed(
	target_peer_id: int, reviver_peer_id: int, _started_at: float, _ends_at: float
) -> void:
	if reviver_peer_id != 0 and reviver_peer_id == _peer_id:
		_set_reviving(target_peer_id)
	elif target_peer_id == _reviving_target:
		_set_reviving(0)


func _set_reviving(target_peer_id: int) -> void:
	_reviving_target = target_peer_id
	if _remote != null:
		_remote.reviving = target_peer_id != 0


## The camera is knocked away from the blow, and the body slows for a moment,
## harder the bigger the hit up to `hurt_full_damage`.
func _on_player_hurt(
	peer_id: int, amount: float, source_position: Vector3, _kind: StringName
) -> void:
	if peer_id != _peer_id or not is_inside_tree():
		return
	var settings: PlayerHealthSettings = Combat.player_health.settings
	var from_source: Vector3 = _player.get_eye_position() - WorldOrigin.to_local(source_position)
	var strength: float = settings.hurt_share(amount)
	_head.add_hurt(strength, _head.global_basis.inverse() * from_source)
	var scale: float = 1.0 - (1.0 - settings.flinch_speed_scale) * strength
	if _flinch_left > 0.0:
		scale = minf(scale, _locomotion.speed_scale)
	_locomotion.speed_scale = scale
	_flinch_left = settings.flinch_seconds


func _on_player_respawned(peer_id: int, world_position: Vector3) -> void:
	if peer_id != _peer_id or not is_inside_tree():
		return
	_locomotion.teleport(WorldOrigin.to_local(world_position))
	_end_flinch()
