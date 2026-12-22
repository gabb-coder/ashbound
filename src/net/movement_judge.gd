class_name MovementJudge
extends RefCounted
## Decides whether to believe where one player's peer says it is. The host
## has one for every other player.
##
## A player earns distance at a little over the top speed, and spends it by
## moving. Time is counted twice over: by the stamps on the reports, which a
## stall in the connection cannot upset, and by when they arrive, which a
## step of that peer's clock cannot. A report that is good by either is
## believed. One that is not changes nothing, so distance goes on being
## earned, and a player refused by some accident is believed again shortly.
##
## Holds no reference to the scene. Places are canonical, times are s on the
## session clock.

enum Verdict {
	ACCEPTED,
	## Too old, out of order, or from before the host moved the player. Not
	## used, and nothing against the player.
	STALE,
	TOO_FAST,
	## Further than any speed explains.
	TELEPORT,
	TOO_HIGH,
	## Staying up in the air.
	HOVERING,
	UNDERGROUND,
	OUTSIDE_THE_WORLD,
	## Up and about long after the host said the player was down.
	NOT_DOWN,
}

const DOWNED: PlayerStance.Kind = PlayerStance.Kind.DOWNED

var limits: MovementLimits
var movement: PlayerMovementSettings
## Where the player was last believed to be, or put by the host.
var place: Vector3 = Vector3.INF
## What last held it up, and whether it comes down when nothing does.
var footing: MovementFooting

var _by_stamp: MovementAllowance
var _by_arrival: MovementAllowance
## When the host put the player where `place` is, or NAN once a report has shown
## it there. Until then its reports from elsewhere were sent before it knew.
var _put_there_at: float = NAN
## True from a respawn until a report that shows the player up again. Until
## then it lies where it died, not yet told.
var _awaiting_rise: bool = false
## When the host put the player down, or NAN while it is up.
var _put_down_at: float = NAN
## When the last report came, of whatever worth.
var _heard_at: float = -INF
## Stamp of the first report that showed the player down since the host last
## put it down, let it up or moved it, or NAN.
var _lies_since: float = NAN


func _init(movement_limits: MovementLimits, movement_settings: PlayerMovementSettings) -> void:
	limits = movement_limits
	movement = movement_settings
	footing = MovementFooting.new(limits, movement)
	_by_stamp = MovementAllowance.new(limits, 0.0)
	_by_arrival = MovementAllowance.new(limits, limits.arrival_slack_seconds)


## The host puts the player at `at` as of `now`: a spawn, a respawn or a
## correction. That is where it is from this moment, with everything still
## to spend. `gets_up` is for a player that lies dead until it hears of it.
func expect(at: Vector3, now: float, gets_up: bool = false) -> void:
	place = at
	_by_stamp.fill(maxf(now, _by_stamp.counted_to))
	_by_arrival.fill(now)
	_put_there_at = now
	_awaiting_rise = gets_up
	_lies_since = NAN
	footing.stand(at)


## The host put the player down at `now`, or let it up again. Down once more,
## it may have run in between without a report of that getting through.
func set_down(is_down: bool, now: float) -> void:
	var was_down: bool = not is_nan(_put_down_at)
	if is_down != was_down:
		_put_down_at = now if is_down else NAN
		_lies_since = NAN


## Judges a report that arrives at `now`: the player's feet were at `at`, in
## posture `stance`, at `sent_at` by its own clock. One that is not accepted
## moves nothing.
func judge(
	sent_at: float, at: Vector3, stance: PlayerStance.Kind, now: float,
	surroundings: MovementSurroundings,
) -> Verdict:
	_note_silence(now)
	if now - sent_at > limits.oldest_report or sent_at - now > limits.furthest_ahead:
		return Verdict.STALE
	# NAN, for a player that is where the host put it, is not within any time.
	var may_not_know: bool = now - _put_there_at <= limits.word_seconds
	if _is_out_of_order(sent_at) or (may_not_know and _awaiting_rise and stance == DOWNED):
		return Verdict.STALE
	var verdict: Verdict = _check(sent_at, at, stance, now, surroundings)
	if verdict == Verdict.ACCEPTED:
		place = at
		_note_posture(sent_at, stance)
	elif may_not_know:
		return Verdict.STALE
	return verdict


func _check(
	sent_at: float, at: Vector3, stance: PlayerStance.Kind, now: float,
	surroundings: MovementSurroundings,
) -> Verdict:
	if not surroundings.is_in_world(at):
		return Verdict.OUTSIDE_THE_WORLD
	var clearance: float = at.y - surroundings.ground_height(at)
	if clearance < -limits.deepest:
		return Verdict.UNDERGROUND
	if stance != DOWNED and now - _put_down_at > limits.word_seconds:
		return Verdict.NOT_DOWN
	if not place.is_finite():
		_by_stamp.fill(sent_at)
		_by_arrival.fill(now)
		footing.stand(at, clearance)
		return Verdict.ACCEPTED

	var speed: float = (
		limits.crawl_speed(movement) if _only_crawls(sent_at, stance)
		else limits.run_speed(movement)
	)
	var climb: float = limits.climb_speed(movement)
	var moved: Vector3 = at - place
	var stamped: MovementAllowance = _by_stamp.after(moved, sent_at, speed, climb)
	var arrived: MovementAllowance = _by_arrival.after(moved, now, speed, climb)
	if not (stamped.is_enough() or arrived.is_enough()) and surroundings.is_near_monster(at):
		speed += limits.monster_speed
		stamped = _by_stamp.after(moved, sent_at, speed, climb)
		arrived = _by_arrival.after(moved, now, speed, climb)
	if not (stamped.is_enough() or arrived.is_enough()):
		if clearance > limits.support_reach:
			footing.note_aloft(sent_at, now)
		return _what_is_wrong(stamped, arrived)
	if not footing.allows(sent_at, now, at, clearance, stance, surroundings):
		return Verdict.HOVERING
	_by_stamp = stamped.settled()
	_by_arrival = arrived.settled()
	return Verdict.ACCEPTED


## What keeps a player's reports away keeps the host's word from it as well,
## so the time it has to act on that word begins again once it is heard.
func _note_silence(now: float) -> void:
	if now - _heard_at > limits.oldest_report:
		if not is_nan(_put_down_at):
			_put_down_at = now
		if not is_nan(_put_there_at):
			_put_there_at = now
	_heard_at = now


func _is_out_of_order(sent_at: float) -> bool:
	return place.is_finite() and sent_at <= _by_stamp.counted_to


func _note_posture(sent_at: float, stance: PlayerStance.Kind) -> void:
	_awaiting_rise = false
	_put_there_at = NAN
	if stance != DOWNED:
		_lies_since = NAN
	elif is_nan(_lies_since):
		_lies_since = sent_at


## A body that goes down still has a run, a jump or a slide to come out of.
func _only_crawls(sent_at: float, stance: PlayerStance.Kind) -> bool:
	return stance == DOWNED and sent_at - _lies_since > limits.settle_seconds


func _what_is_wrong(stamped: MovementAllowance, arrived: MovementAllowance) -> Verdict:
	var short: float = -maxf(stamped.distance, arrived.distance)
	if short > limits.teleport_distance:
		return Verdict.TELEPORT
	return Verdict.TOO_FAST if short > 0.0 else Verdict.TOO_HIGH
