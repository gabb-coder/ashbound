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
## What is owed by one of the two is forgiven, so by themselves they could be
## spent in turn, each earning while the other pays. A third count forgives
## nothing: no report can be further from its stamp than the oldest and the
## earliest one taken, and with that much to spare every report has to be good
## by the time it arrives too.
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
var _in_all: MovementAllowance
## That the host put the player where `place` is, until a report has shown it
## there. Before that its reports from elsewhere were sent before it knew.
var _put_there: HostWord
## That the host put the player down, until it is let up.
var _put_down: HostWord
## That the host gave the player a lid to carry, until it is out of their hands.
var _gave_lid: HostWord
## True from a respawn until a report that shows the player up again. Until
## then it lies where it died, not yet told.
var _awaiting_rise: bool = false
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
	_in_all = MovementAllowance.new(
		limits, limits.oldest_report + limits.furthest_ahead, limits.longest_silence
	)
	_put_there = HostWord.new(limits)
	_put_down = HostWord.new(limits)
	_gave_lid = HostWord.new(limits)


## The host puts the player at `at` as of `now`: a spawn, a respawn or a
## placement. That is where it is from this moment, with everything still to
## spend. `gets_up` is for a player that lies dead until it hears of it.
func expect(at: Vector3, now: float, gets_up: bool = false) -> void:
	_by_stamp.fill(maxf(now, _by_stamp.counted_to))
	_by_arrival.fill(now)
	_in_all.fill(now)
	_put(at, now, gets_up)


## The host sends the player back to where something last held it up. It has
## no more to spend than it had, or offending would pay.
func send_back(now: float) -> void:
	_put(footing.place, now, false)


func _put(at: Vector3, now: float, gets_up: bool) -> void:
	place = at
	_by_stamp.counted_to = maxf(now, _by_stamp.counted_to)
	_put_there.say(now)
	_awaiting_rise = gets_up
	_lies_since = NAN
	footing.stand(at)


## The host put the player down at `now`, or let it up again. Down once more,
## it may have run in between without a report of that getting through.
func set_down(is_down: bool, now: float) -> void:
	if is_down == _put_down.is_out():
		return
	_lies_since = NAN
	if is_down:
		_put_down.say(now)
	else:
		_put_down.clear()


## The player has a lid in their hands as of `now`, by the host's word, or has
## none any more.
func set_carrying(is_carrying: bool, now: float) -> void:
	if is_carrying == _gave_lid.is_out():
		return
	if is_carrying:
		_gave_lid.say(now)
	else:
		_gave_lid.clear()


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
	var may_not_know: bool = _put_there.may_be_unheard(now)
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
	if stance != DOWNED and _put_down.must_be_heard(now):
		return Verdict.NOT_DOWN
	if not place.is_finite():
		_by_stamp.fill(sent_at)
		_by_arrival.fill(now)
		_in_all.fill(now)
		footing.stand(at, clearance)
		return Verdict.ACCEPTED

	var speed: float = _top_speed(sent_at, stance, now)
	var next: Array[MovementAllowance] = _after(at, sent_at, now, speed, surroundings)
	if _is_short(next) and surroundings.is_near_monster(at):
		next = _after(at, sent_at, now, speed + limits.monster_speed, surroundings)
	if _is_short(next):
		if clearance > limits.support_reach:
			footing.note_aloft(sent_at, now)
		return _what_is_wrong(next)
	if not footing.allows(sent_at, now, at, clearance, stance, surroundings):
		return Verdict.HOVERING
	_by_stamp = next[0].settled()
	_by_arrival = next[1].settled()
	_in_all = next[2]
	return Verdict.ACCEPTED


## What would be left by the stamps, by the arrivals and in all, after going
## from `place` to `at` at up to `speed` m/s. Nobody gets up a face too steep to
## stand on: a jump or a run onto it takes a body as far as the slack does.
func _after(
	at: Vector3, sent_at: float, now: float, speed: float, surroundings: MovementSurroundings
) -> Array[MovementAllowance]:
	var climb: float = limits.climb_speed(movement)
	var can_climb: bool = not surroundings.is_too_steep(place, at)
	return [
		_by_stamp.after(at - place, sent_at, speed, climb, can_climb),
		_by_arrival.after(at - place, now, speed, climb, can_climb),
		_in_all.after(at - place, now, speed, climb, can_climb),
	]


func _is_short(next: Array[MovementAllowance]) -> bool:
	return not ((next[0].is_enough() or next[1].is_enough()) and next[2].is_enough())


func _note_silence(now: float) -> void:
	if now - _heard_at > limits.oldest_report:
		_put_there.note_silence(_heard_at, now)
		_put_down.note_silence(_heard_at, now)
		_gave_lid.note_silence(_heard_at, now)
	_heard_at = now


func _is_out_of_order(sent_at: float) -> bool:
	return place.is_finite() and sent_at <= _by_stamp.counted_to


func _note_posture(sent_at: float, stance: PlayerStance.Kind) -> void:
	_awaiting_rise = false
	_put_there.clear()
	if stance != DOWNED:
		_lies_since = NAN
	elif is_nan(_lies_since):
		_lies_since = sent_at


func _top_speed(sent_at: float, stance: PlayerStance.Kind, now: float) -> float:
	if _only_crawls(sent_at, stance):
		return limits.crawl_speed(movement)
	if _gave_lid.must_be_heard(now):
		return limits.carry_speed(movement)
	return limits.run_speed(movement)


## A body that goes down still has a run, a jump or a slide to come out of.
func _only_crawls(sent_at: float, stance: PlayerStance.Kind) -> bool:
	return stance == DOWNED and sent_at - _lies_since > limits.settle_seconds


func _what_is_wrong(next: Array[MovementAllowance]) -> Verdict:
	var short: float = -minf(maxf(next[0].distance, next[1].distance), next[2].distance)
	if short > limits.teleport_distance:
		return Verdict.TELEPORT
	return Verdict.TOO_FAST if short > 0.0 else Verdict.TOO_HIGH
