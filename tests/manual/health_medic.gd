extends RefCounted
## For health_smoke.gd: a medic's hands on the keyboard. During its windows,
## while its own player is up, it walks to a downed teammate and holds
## interact by them, as a player reviving someone would; the player's own
## revive search (PlayerVitalsLink) does the rest. The player faces -z as it
## spawned, so each move key steps it along one of the world's axes.

## Stops walking toward a downed teammate once this close along each axis,
## m. Braking from a walk carries it about 0.4 m further, so it ends well
## inside revive reach (2 m) but not on top of them.
const APPROACH_STOP: float = 0.8
const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
const DOWNED: PlayerCondition.Kind = PlayerCondition.Kind.DOWNED
const KEYS: Array[StringName] = [
	&"interact", &"move_right", &"move_left", &"move_back", &"move_forward",
]

var _players: PlayerSpawner
## The stretches of the shell's timeline it revives in: x from, y to.
var _windows: Array[Vector2] = []


## `windows` is "FROM-TO[,FROM-TO...]", seconds on the shell's timeline.
func _init(players: PlayerSpawner, windows: String) -> void:
	_players = players
	for window: String in windows.split(",", false):
		var ends: PackedFloat64Array = window.split_floats("-", false)
		_windows.append(Vector2(ends[0], ends[1]))


func is_on_call() -> bool:
	return not _windows.is_empty()


## Call each physics tick with the time on the shell's timeline.
func tend(now: float) -> void:
	var me: Player = _players.get_local_player()
	var target: Player = null
	var up: bool = Combat.player_health.get_condition(NetManager.local_player_id()) == ALIVE
	if me != null and up and _in_window(now):
		target = _downed_teammate()
	var gap: Vector3 = Vector3.ZERO
	if target != null:
		gap = target.global_position - me.global_position
	hold(&"interact", target != null)
	hold(&"move_right", gap.x > APPROACH_STOP)
	hold(&"move_left", gap.x < -APPROACH_STOP)
	hold(&"move_back", gap.z > APPROACH_STOP)
	hold(&"move_forward", gap.z < -APPROACH_STOP)


## Lets go of every key it may be holding.
func stop() -> void:
	for action: StringName in KEYS:
		hold(action, false)


static func hold(action: StringName, held: bool) -> void:
	if held == Input.is_action_pressed(action):
		return
	if held:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _in_window(now: float) -> bool:
	for window: Vector2 in _windows:
		if now >= window.x and now <= window.y:
			return true
	return false


func _downed_teammate() -> Player:
	for peer_id: int in GameState.get_player_ids():
		var player: Player = _players.get_player(peer_id)
		var down: bool = Combat.player_health.get_condition(peer_id) == DOWNED
		if down and peer_id != NetManager.local_player_id() and player != null:
			return player
	return null
