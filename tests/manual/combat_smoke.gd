extends Node
## One peer of the multi-process combat check. Run it through combat_smoke.sh.
##
## The scene holds a target dummy and a wall. A peer started with --shoot
## sends one honest claim and then several dishonest ones straight over the
## RPC, the way a tampered client could.
##
## User arguments (after `--`): --host or --join, --label=NAME, --port=N,
## --lifetime=SECONDS, --shoot.

const TICK_SECONDS: float = 0.5
const DEFAULT_LIFETIME_SECONDS: float = 5.0
const SHOOT_DELAY_SECONDS: float = 1.0
const HEAD: StringName = &"head"
const BODY: StringName = &"body"
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
## Open ground in front of the dummy, and a spot with the wall in the way.
const CLEAR_ORIGIN: Vector3 = Vector3(0.0, 1.6, 0.0)
const BLOCKED_ORIGIN: Vector3 = Vector3(0.0, 1.6, -20.0)
const UNKNOWN_TARGET_ID: int = 424242

var _label: String = "peer"

@onready var _damageable: Damageable = $TargetDummy/Damageable


func _ready() -> void:
	var options: Dictionary[String, String] = _parse_options(OS.get_cmdline_user_args())
	_label = options.get("label", _label)
	var port: int = int(options.get("port", str(NetManager.default_port)))
	var lifetime: float = float(options.get("lifetime", str(DEFAULT_LIFETIME_SECONDS)))

	EventBus.session_started.connect(func() -> void: _log("session_started"))
	EventBus.session_ended.connect(_on_session_ended)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	Combat.claim_rejected.connect(_on_claim_rejected)

	var error: Error = OK
	if options.has("host"):
		error = NetManager.host_game(port)
	else:
		error = NetManager.join_game(NetManager.default_address, port)
	if error != OK:
		_log("start_failed:%s" % error_string(error))
		get_tree().quit(1)
		return

	_start_timer(TICK_SECONDS, false, _on_tick)
	_start_timer(lifetime, true, _on_lifetime_elapsed)
	if options.has("shoot"):
		_start_timer(SHOOT_DELAY_SECONDS, true, _send_claims)


func _send_claims() -> void:
	var head: Hitbox = _damageable.get_hitboxes(HEAD)[0]
	var shot: HitscanResult = HitscanResult.new()
	shot.origin = CLEAR_ORIGIN
	shot.direction = CLEAR_ORIGIN.direction_to(head.global_position)
	Combat.claim_hit(head, shot, RIFLE)
	_log("sent_honest_claim")

	var target_id: int = _damageable.target_id
	var honest_direction: Vector3 = shot.direction
	var blocked_direction: Vector3 = BLOCKED_ORIGIN.direction_to(head.global_position)
	var far_origin: Vector3 = CLEAR_ORIGIN + Vector3(0.0, 0.0, RIFLE.max_range * 2.0)
	_send_raw(target_id, HEAD, BLOCKED_ORIGIN, blocked_direction, RIFLE.id)
	_send_raw(target_id, HEAD, far_origin, far_origin.direction_to(head.global_position), RIFLE.id)
	_send_raw(target_id, HEAD, CLEAR_ORIGIN, -honest_direction, RIFLE.id)
	_send_raw(UNKNOWN_TARGET_ID, HEAD, CLEAR_ORIGIN, honest_direction, RIFLE.id)
	_send_raw(target_id, &"tail", CLEAR_ORIGIN, honest_direction, RIFLE.id)
	_send_raw(target_id, HEAD, CLEAR_ORIGIN, honest_direction, &"made_up_cannon")
	_log("sent_dishonest_claims")


func _send_raw(
	target_id: int, zone: StringName, origin: Vector3, direction: Vector3, weapon_id: StringName
) -> void:
	Combat._submit_hit_claim.rpc_id(
		NetManager.HOST_PEER_ID, target_id, zone, origin, direction, weapon_id
	)


func _start_timer(seconds: float, one_shot: bool, callback: Callable) -> void:
	var timer: Timer = Timer.new()
	timer.wait_time = seconds
	timer.one_shot = one_shot
	timer.timeout.connect(callback)
	add_child(timer)
	timer.start()


func _on_tick() -> void:
	if NetManager.is_online():
		_log("tick")


func _on_lifetime_elapsed() -> void:
	_log("closing")
	NetManager.leave_game()
	get_tree().quit()


func _on_session_ended(reason: StringName) -> void:
	_log("session_ended:%s" % reason)
	if reason != NetManager.END_LEFT:
		get_tree().quit()


func _on_damage_dealt(_target_id: int, amount: float, zone: StringName, attacker: int) -> void:
	var mine: bool = attacker == NetManager.local_peer_id()
	_log("damage_dealt:%s:%d:%s" % [zone, roundi(amount), "mine" if mine else "theirs"])


func _on_enemy_killed(_enemy_id: int, _killer: int, _position: Vector3) -> void:
	_log("enemy_killed")


func _on_claim_rejected(_peer_id: int, verdict: HitValidator.Verdict) -> void:
	_log("rejected:%s" % HitValidator.Verdict.keys()[verdict])


func _log(event: String) -> void:
	print("SMOKE label=%s event=%s health=%d host=%s" % [
		_label, event, roundi(_damageable.health), NetManager.is_host(),
	])


func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in arguments:
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
