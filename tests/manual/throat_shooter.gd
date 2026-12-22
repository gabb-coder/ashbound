extends RefCounted
## For monsters_smoke.gd: a peer that shoots monsters' throats while they
## wind up an attack. Each physics tick, while it is on, its player is up
## and a monster it draws is in WINDUP, it fires a real rifle round (fire())
## from its player's eye at that monster's throat hitbox where this peer
## draws it: at most MAX_ROUNDS each windup, SHOT_SPACING apart, and none
## once the monster has left the windup as this peer draws it. With `every`
## above 1 it shoots only every that-many-th windup it sees, whichever
## monster's (with 2, the second, fourth and so on), and lets the ones
## between through, so some attacks land. It takes REACTION_SECONDS from when
## it first sees a windup to fire. With `hold` it
## also waits that long into each windup, on the session clock: the host holds
## back so a client's rounds, which reach it later, strike first.
##
## Lines: fired monster= zone=throat windup= round=; let_through monster=
## windup=; claimed monster= zone=: one of its rounds struck that monster's
## hitbox of that zone.

## Rounds at one windup, and the time between them, s: more than the rifle's
## 0.1 s a shot, so the claim rate limit lets every one through.
const MAX_ROUNDS: int = 4
const SHOT_SPACING: float = 0.15
## A round on the very frame a windup shows would meet the pose the host kept
## for the tick before it, when the monster was still hunting. Quicker than
## any player, so it asks more of the host than one would, s.
const REACTION_SECONDS: float = 0.05
const THROAT: StringName = &"throat"
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")

var on: bool = false
## Shoots every this-many-th windup it sees, letting the others by.
var every: int = 1
## How long into a windup it holds its fire, s.
var hold: float = 0.0

## Prints one smoke log line: (event: String, details: String).
var _log: Callable
var _players: PlayerSpawner
## Each monster's windup this peer last saw begin (its started_at), and
## rounds fired at the one now; how many windups it has seen in all.
var _windup: Dictionary[int, float] = {}
var _rounds: Dictionary[int, int] = {}
var _windups_seen: int = 0
## When this peer first saw each monster's windup now, local s.
var _seen_at: Dictionary[int, float] = {}
## When this peer last fired, local s.
var _last_shot: float = -INF


func _init(log_line: Callable, players: PlayerSpawner) -> void:
	_log = log_line
	_players = players
	Combat.rounds.round_landed.connect(_on_round_landed)


## Fires one rifle round from `player`'s eye (this peer's own) towards
## `point` (local) as its weapon would, without the weapon's spread: Combat
## claims it if it strikes a hitbox, it sounds where it leaves the eye, and
## every other peer is told of it as of any shot (EventBus.local_shot_fired),
## so it flies, sounds and lands there too.
static func fire(player: Player, point: Vector3) -> Shot:
	var eye: Vector3 = player.get_eye_position()
	var shot: Shot = Shot.create(
		WorldOrigin.to_world(eye), eye.direction_to(point), NetManager.session_time(), RIFLE,
		NetManager.local_peer_id(),
	)
	Combat.rounds.launch(shot, [player.get_rid()], true)
	Sounds.make(RIFLE.sounds.fire, shot.origin, 1.0, shot.shooter_peer_id, "a smoke round")
	EventBus.local_shot_fired.emit(shot.origin, shot.direction, shot.fire_time)
	return shot


## Once a physics tick.
func step() -> void:
	var player: Player = _players.get_local_player()
	if not on or player == null or not NetManager.is_online():
		return
	var me: int = NetManager.local_peer_id()
	if Combat.player_health.get_condition(me) != PlayerCondition.Kind.ALIVE:
		return
	if NetManager.local_time() - _last_shot < SHOT_SPACING:
		return
	for monster: Monster in Combat.enemies.get_monsters():
		if _shoot(player, monster):
			return


func _shoot(player: Player, monster: Monster) -> bool:
	var id: int = monster.get_target_id()
	var drawn: bool = monster.visible and monster.damageable.is_alive()
	if not drawn or monster.state != MonsterStateId.Id.WINDUP:
		return false
	if _windup.get(id, NAN) != monster.state_started_at:
		_windup[id] = monster.state_started_at
		_seen_at[id] = NetManager.local_time()
		_windups_seen += 1
		_rounds[id] = 0
		if _windups_seen % every != 0:
			_rounds[id] = MAX_ROUNDS
			_log.call("let_through", "monster=%d windup=%.4f" % [id, monster.state_started_at])
	if _rounds[id] >= MAX_ROUNDS or NetManager.session_time() - monster.state_started_at < hold:
		return false
	if NetManager.local_time() - _seen_at[id] < REACTION_SECONDS:
		return false
	var throats: Array[Hitbox] = monster.damageable.get_hitboxes(THROAT)
	if throats.is_empty():
		return false
	fire(player, throats[0].global_position)
	_rounds[id] += 1
	_last_shot = NetManager.local_time()
	_log.call("fired", "monster=%d zone=throat windup=%.4f round=%d" % [
		id, monster.state_started_at, _rounds[id]
	])
	return true


## Every landing of this peer's own rounds on a monster, which Combat claims.
func _on_round_landed(_shot: Shot, hit: HitscanResult, _velocity: Vector3, owned: bool) -> void:
	var hitbox: Hitbox = hit.collider as Hitbox
	if owned and hitbox != null and Combat.enemies.get_monster(hitbox.damageable.target_id) != null:
		_log.call("claimed", "monster=%d zone=%s" % [hitbox.damageable.target_id, hitbox.zone])
