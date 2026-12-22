extends RefCounted
## For monsters_smoke.gd: moves this peer's player as someone at the keys
## would, through the input actions PlayerInput reads, so PlayerMotor
## accelerates it as it does any player. walk() has it walk straight
## forward or back from a time on until it stands at a canonical z, and stop
## there; strafe() has it walk left and right across where it stands,
## STRAFE_SPAN each way at the walking pace, from a time on, starting right
## from the middle of the span; crouch() holds crouch down or lets it go.
## step() drives them once a physics tick; stop() lets every key go.
##
## Lines: walk to=; walked z=; strafe way=; crouched; stood.

## How far the strafer walks each way, m, and how fast it goes (the walking
## pace), m/s.
const STRAFE_SPAN: float = 2.0
const STRAFE_SPEED: float = 4.0
const KEYS: Array[StringName] = [
	&"move_left", &"move_right", &"move_back", &"move_forward", &"crouch",
]

## Prints one smoke log line: (event: String, details: String).
var _log: Callable
var _players: PlayerSpawner
var _strafe_from: float = INF
## From when it walks to the canonical z _walk_to (m), and the key it holds
## down to get there (empty until it sets off).
var _walk_from: float = INF
var _walk_to: float = 0.0
var _walk_key: StringName = &""


func _init(log_line: Callable, players: PlayerSpawner) -> void:
	_log = log_line
	_players = players


## From `from` (s on the smoke's timeline) it walks to canonical z `to`, m.
func walk(from: float, to: float) -> void:
	_walk_from = from
	_walk_to = to


## From `from` (s on the smoke's timeline) it strafes.
func strafe(from: float) -> void:
	_strafe_from = from


func crouch(down: bool) -> void:
	if down:
		Input.action_press(&"crouch")
	else:
		Input.action_release(&"crouch")
	_log.call("crouched" if down else "stood", "")


## Once a physics tick; `now` is the smoke's timeline, s.
func step(now: float) -> void:
	var player: Player = _players.get_local_player()
	if player == null:
		return
	if now >= _walk_from:
		_walk(WorldOrigin.to_world(player.global_position).z)
	if now >= _strafe_from:
		_strafe(now - _strafe_from)


func stop() -> void:
	for key: StringName in KEYS:
		Input.action_release(key)


func _walk(z: float) -> void:
	if _walk_key.is_empty():
		_walk_key = &"move_back" if _walk_to > z else &"move_forward"
		Input.action_press(_walk_key)
		_log.call("walk", "to=%.2f" % _walk_to)
	var there: bool = z >= _walk_to if _walk_key == &"move_back" else z <= _walk_to
	if there:
		Input.action_release(_walk_key)
		_walk_from = INF
		_log.call("walked", "z=%.2f" % z)


func _strafe(since: float) -> void:
	var leg: float = STRAFE_SPAN / STRAFE_SPEED
	var right: bool = int(floor(since / leg + 0.5)) % 2 == 0
	var going: StringName = &"move_right" if right else &"move_left"
	var other: StringName = &"move_left" if right else &"move_right"
	if not Input.is_action_pressed(going):
		Input.action_release(other)
		Input.action_press(going)
		_log.call("strafe", "way=%s" % ("right" if right else "left"))
