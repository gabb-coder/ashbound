class_name WatchedPlayer
extends RefCounted
## What the host makes of one other player's reports, one after another:
## which to use, and when that player has to go back to where it was last
## believed to be. One refused report is no reason; it takes `patience`
## seconds without a believed one, or one that no accident explains.
##
## Holds no reference to the scene. Places are canonical, times are s on the
## session clock.

## Refusals that no accident explains.
const PLAIN: Array[MovementJudge.Verdict] = [
	MovementJudge.Verdict.TELEPORT,
	MovementJudge.Verdict.UNDERGROUND,
	MovementJudge.Verdict.OUTSIDE_THE_WORLD,
]

var judge: MovementJudge
## About the report taken last.
var verdict: MovementJudge.Verdict = MovementJudge.Verdict.STALE
## Whether it was the first refused since one was believed.
var starts_refusals: bool = false
## Whether the player has to be sent back now, to `judge.footing.place`: the
## place it was last believed to be, or the ground it left if that is in the
## air.
var must_go_back: bool = false

var _limits: MovementLimits
## When the first of the reports refused in a row came, or NAN.
var _refused_since: float = NAN
var _sent_back_at: float = -INF
## Reports that may still be taken, refilled with time.
var _reports_left: float
var _refilled_at: float = 0.0


func _init(limits: MovementLimits, movement: PlayerMovementSettings) -> void:
	_limits = limits
	_reports_left = limits.reports_per_second
	judge = MovementJudge.new(limits, movement)


## Takes the report that arrives at `now`: the player was at `at` in posture
## `stance` at `sent_at` by its own clock. Returns whether to use it.
func take(
	sent_at: float, at: Vector3, stance: PlayerStance.Kind, now: float,
	surroundings: MovementSurroundings,
) -> bool:
	starts_refusals = false
	must_go_back = false
	verdict = MovementJudge.Verdict.STALE
	if not _may_report(now):
		return false
	verdict = judge.judge(sent_at, at, stance, now, surroundings)
	if verdict == MovementJudge.Verdict.ACCEPTED:
		_refused_since = NAN
	elif verdict != MovementJudge.Verdict.STALE:
		_refuse(now)
	return verdict == MovementJudge.Verdict.ACCEPTED


func _refuse(now: float) -> void:
	if is_nan(_refused_since):
		_refused_since = now
		starts_refusals = true
	var is_due: bool = verdict in PLAIN or now - _refused_since >= _limits.patience
	if not is_due or now - _sent_back_at < _limits.send_back_interval:
		return
	if judge.footing.place.is_finite():
		_sent_back_at = now
		must_go_back = true


## A peer that floods the host with reports has the rest dropped.
func _may_report(now: float) -> bool:
	var most: float = _limits.reports_per_second
	_reports_left = minf(_reports_left + maxf(now - _refilled_at, 0.0) * most, most)
	_refilled_at = now
	if _reports_left < 1.0:
		return false
	_reports_left -= 1.0
	return true
