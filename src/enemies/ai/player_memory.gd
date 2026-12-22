class_name PlayerMemory
extends RefCounted
## What one monster knows of one player: how aware of it it is, whether it
## has spotted it, and where, how and when it last saw it. Positions are
## canonical, times the host's tick stamps (s). Pure.
##
## Awareness rises only while it sees the player. Below spotted_awareness it
## falls at awareness_decay while the player is out of sight. Once it reaches
## spotted_awareness the player is spotted, and stays spotted (awareness held
## there, as it neither rises past it nor falls while spotted) until it has
## been out of sight for lost_sight_seconds; then it is lost and awareness
## falls from there. The memory is forgotten
## memory_seconds after the player was last seen.

var peer_id: int = 0
## 0 to spotted_awareness.
var awareness: float = 0.0
var spotted: bool = false
## Whether its latest look saw the player.
var visible: bool = false
## Where the player's feet were when last seen, canonical.
var seen_position: Vector3 = Vector3.INF
## How the player was moving then, m/s.
var seen_velocity: Vector3 = Vector3.ZERO
## Which way the player faced then, yaw in radians.
var seen_yaw: float = 0.0
## Whether the player was up, down or dead then.
var seen_condition: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
## Whether the player was protected then (PlayerHealth.is_protected): open
## to no attack.
var seen_protected: bool = false
## When it last saw the player, and when it spotted it; NAN for never.
var seen_at: float = NAN
var spotted_at: float = NAN

var _settings: PerceptionSettings


func _init(peer: int, settings: PerceptionSettings) -> void:
	peer_id = peer
	_settings = settings


## It sees the player at `at` (its feet, canonical), moving at `velocity`,
## facing `yaw`, in `condition`, protected or not (`shielded`), at `now`;
## awareness rises by `gain`.
func see(
	at: Vector3, velocity: Vector3, yaw: float, condition: PlayerCondition.Kind, gain: float,
	now: float, shielded: bool = false,
) -> void:
	visible = true
	seen_protected = shielded
	seen_position = at
	seen_velocity = velocity
	seen_yaw = yaw
	seen_condition = condition
	seen_at = now
	awareness = minf(awareness + maxf(gain, 0.0), _settings.spotted_awareness)
	if not spotted and awareness >= _settings.spotted_awareness:
		spotted = true
		spotted_at = now


## It looked, `elapsed` s after its last look, and did not see the player.
func miss(elapsed: float, now: float) -> void:
	visible = false
	if spotted and has_lost_sight(now):
		spotted = false
	if not spotted:
		awareness = maxf(awareness - _settings.awareness_decay * elapsed, 0.0)


## Whether it is aware enough to look into what it half saw.
func is_suspicious() -> bool:
	return awareness >= _settings.suspicious_awareness


## Seconds since it last saw the player at `now`; INF for never.
func unseen_for(now: float) -> float:
	return now - seen_at if not is_nan(seen_at) else INF


## Whether the player has been out of sight longer than lost_sight_seconds.
func has_lost_sight(now: float) -> bool:
	return not visible and unseen_for(now) > _settings.lost_sight_seconds


## Whether it is time to forget the player: unseen longer than
## memory_seconds.
func is_expired(now: float) -> bool:
	return not visible and unseen_for(now) > _settings.memory_seconds


## Where it takes the player to be at `now`, canonical: while in sight,
## where it was seen carried on along the ground at the velocity seen, for
## at most the time between two looks; out of sight, where it was last seen.
func position_at(now: float) -> Vector3:
	if not visible:
		return seen_position
	var rate: float = _settings.sight_rate_hz
	var ahead: float = clampf(now - seen_at, 0.0, 1.0 / rate if rate > 0.0 else 0.0)
	return seen_position + Vector3(seen_velocity.x, 0.0, seen_velocity.z) * ahead
