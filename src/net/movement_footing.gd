class_name MovementFooting
extends RefCounted
## Tells a player who stays up in the air from one who jumps, climbs or falls,
## by what last held it up. For MovementJudge. Places are canonical.
##
## In the air a body may be no higher than a jump begun where it was first
## seen there would have taken it. The longer nothing was heard of it, the
## further off the ground it can be and still have touched down meanwhile.

const VAULT: PlayerStance.Kind = PlayerStance.Kind.VAULT

## Where something last held the player up.
var place: Vector3 = Vector3.INF

## How high the player was then: over that place if it may have touched the
## ground and left it again unseen.
var _level: float = 0.0
var _limits: MovementLimits
var _movement: PlayerMovementSettings
## The arc of the jump under way: when it was first seen, by the stamp and by
## the arrival of the report, and from what height; NAN while the player is
## held up.
var _stamp: float = NAN
var _arrival: float = NAN
var _height: float = 0.0
## When the player was last seen, held up or not, likewise.
var _seen_stamp: float = -INF
var _seen_arrival: float = -INF
## Whether that arc has already been begun again for a vault.
var _has_vaulted: bool = false


func _init(limits: MovementLimits, movement: PlayerMovementSettings) -> void:
	_limits = limits
	_movement = movement


## The player stands at `at`, `clearance` over the ground. Where that is a
## little under it, which is no offence, the ground above is what holds it up.
func stand(at: Vector3, clearance: float = 0.0) -> void:
	place = at + Vector3.DOWN * minf(clearance, 0.0)
	_level = at.y
	_stamp = NAN
	_arrival = NAN
	_has_vaulted = false


## A report stamped `sent_at` that came at `now` showed the player off the
## ground, so it has not touched down unseen before that.
func note_aloft(sent_at: float, now: float) -> void:
	_seen_stamp = sent_at
	_seen_arrival = now


## Whether a report stamped `sent_at` that arrives at `now` can be of a body
## that comes down again: at `at`, `clearance` over the ground and in posture
## `stance`.
func allows(
	sent_at: float, now: float, at: Vector3, clearance: float, stance: PlayerStance.Kind,
	surroundings: MovementSurroundings,
) -> bool:
	var unheard: float = maxf(sent_at - _seen_stamp, now - _seen_arrival)
	note_aloft(sent_at, now)
	var near: float = _limits.support_reach
	if clearance <= near or surroundings.is_held_up(at, near) or surroundings.is_near_monster(at):
		stand(at, clearance)
		return true
	var reach: float = near + _limits.touchdown_speed * unheard
	if clearance <= reach:
		stand(at + Vector3.DOWN * clearance)
		_level = at.y
		return true
	if surroundings.is_held_up(at, reach):
		stand(at)
		return true
	var climbs: bool = stance == VAULT and not _has_vaulted
	if is_nan(_stamp) or climbs:
		_stamp = sent_at
		_arrival = now
		# It cannot have got further up than this without being seen.
		_height = minf(at.y, _level + _movement.vault_max_height + _movement.jump_height)
		_has_vaulted = climbs
	var aloft: float = maxf(minf(sent_at - _stamp, now - _arrival), 0.0)
	var rise: float = (_movement.get_jump_speed() - 0.5 * _movement.gravity * aloft) * aloft
	return at.y <= _height + rise + _limits.air_slack
