class_name MovementReplay
extends RefCounted
## Plays a MovementTrack to a host's WatchedPlayer through a made-up
## connection: the player's peer sends its state 20 times a second, stamped by
## its own NetClock, which has to ask that host the time over the same
## connection. The host's word (a respawn, going down) takes its time the
## other way.

const SEND_EVERY: int = 3
## When the track begins on the host's clock, s, and by how much the player's
## own clock differs from it.
const START: float = 100.0
const CLOCK_GAP: float = -63.7
const ASK_OFTEN: float = 0.1
const ASK_SELDOM: float = 2.0
const OFTEN_ASKED: int = 8
## Time the player's computer takes over one physics tick, s.
const TICK_COST: float = 0.0005

## Seconds.
var delay: float = 0.0
var jitter: float = 0.0
## Share of sends lost, 0 to 1.
var loss: float = 0.0
## Now and then nothing gets through for up to this long, s: lost for good, or
## held up and then let go all at once.
var longest_outage: float = 0.0
var longest_stall: float = 0.0
var outage_every: float = 20.0
## The player's clock is this far off at random until it is next corrected, s.
var clock_error: float = 0.0
## Physics ticks the player's peer runs in one drawn frame.
var ticks_per_frame: int = 1
## (tick, place) -> place: what the player's peer reports instead of the truth.
var cheat: Callable

## What came of it.
var verdicts: Dictionary[MovementJudge.Verdict, int] = {}
var refusals: int = 0
var send_backs: int = 0
## Seconds into the track the player was first sent back; INF for never.
var first_send_back: float = INF
var reports: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _clock: NetClock
var _gaps: Array[Vector2] = []
var _stalls: Array[Vector2] = []


func _init(link_delay: float, link_jitter: float, link_loss: float) -> void:
	delay = link_delay
	jitter = link_jitter
	loss = link_loss


func run(track: MovementTrack, surroundings: MovementSurroundings, seed_value: int) -> void:
	_rng.seed = seed_value
	_plan_outages(track.seconds())
	var events: Array[Array] = _hosts_words(track)
	events.append_array(_reports(track))
	events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var watched: WatchedPlayer = WatchedPlayer.new(
		preload("res://src/net/default_movement_limits.tres"),
		preload("res://src/player/default_movement_settings.tres"),
	)
	watched.judge.expect(track.places[0], START - _reliable_trip())
	for event: Array in events:
		var act: Callable = event[1]
		act.call(watched, float(event[0]), surroundings)


func summary() -> String:
	var parts: PackedStringArray = []
	for verdict: MovementJudge.Verdict in verdicts:
		parts.append("%s %d" % [MovementJudge.Verdict.find_key(verdict), verdicts[verdict]])
	return "%d reports: %s; sent back %d times, first at %.2f s" % [
		reports, ", ".join(parts), send_backs, first_send_back,
	]


## In the order the host said it, which is the order the player hears it in.
func _hosts_words(track: MovementTrack) -> Array[Array]:
	var ticks: Array[int] = track.respawns.duplicate()
	ticks.append_array(track.words.keys())
	ticks.append_array(track.lids.keys())
	ticks.sort()
	var events: Array[Array] = []
	var said_at: float = -INF
	for tick: int in ticks:
		said_at = maxf(said_at + TICK_COST, START + float(tick) / MovementTrack.TICKS - _word_trip())
		if track.respawns.has(tick):
			events.append([said_at, _respawn.bind(track.places[tick])])
		elif track.lids.has(tick):
			events.append([said_at, _set_carrying.bind(track.lids[tick])])
		else:
			events.append([said_at, _set_down.bind(track.words[tick])])
	return events


func _respawn(
	watched: WatchedPlayer, now: float, _surroundings: MovementSurroundings, at: Vector3
) -> void:
	watched.judge.expect(at, now, true)
	watched.judge.set_down(false, now)


func _set_down(
	watched: WatchedPlayer, now: float, _surroundings: MovementSurroundings, is_down: bool
) -> void:
	watched.judge.set_down(is_down, now)


func _set_carrying(
	watched: WatchedPlayer, now: float, _surroundings: MovementSurroundings, carries: bool
) -> void:
	watched.judge.set_carrying(carries, now)


func _reports(track: MovementTrack) -> Array[Array]:
	var events: Array[Array] = []
	_clock = NetClock.new()
	var next_ask: float = START
	var asked: int = 0
	var answers: Array[Array] = []
	var error: float = 0.0
	for tick: int in track.places.size():
		# All the ticks of a frame run at its end, one right after another.
		var frame_end: int = (tick / ticks_per_frame + 1) * ticks_per_frame
		var now: float = START + float(frame_end) / MovementTrack.TICKS
		now += tick % ticks_per_frame * TICK_COST
		if now >= next_ask:
			asked += 1
			next_ask = now + (ASK_OFTEN if asked < OFTEN_ASKED else ASK_SELDOM)
			error = _rng.randf_range(-clock_error, clock_error)
			var there: float = _arrival(now)
			var back: float = _arrival(there)
			if is_finite(back):
				answers.append([back, now, there])
		while not answers.is_empty() and answers[0][0] <= now:
			var answer: Array = answers.pop_front()
			_clock.add_answer(answer[1] + CLOCK_GAP, answer[2], answer[0] + CLOCK_GAP)
		if tick % SEND_EVERY != 0:
			continue
		var place: Vector3 = track.places[tick]
		if cheat.is_valid():
			place = cheat.call(tick, place)
		var arrives: float = _arrival(now)
		if is_finite(arrives):
			var stamp: float = _clock.to_session(now + CLOCK_GAP) + error
			events.append([arrives, _take.bind(stamp, place, track.stances[tick])])
	return events


func _take(
	watched: WatchedPlayer, now: float, surroundings: MovementSurroundings,
	stamp: float, place: Vector3, stance: PlayerStance.Kind,
) -> void:
	reports += 1
	watched.take(stamp, place, stance, now, surroundings)
	verdicts[watched.verdict] = verdicts.get(watched.verdict, 0) + 1
	refusals += 1 if watched.starts_refusals else 0
	if watched.must_go_back:
		send_backs += 1
		first_send_back = minf(first_send_back, now - START)
		watched.judge.send_back(now)


## When what is sent at `at` arrives, s; INF if it never does.
func _arrival(at: float) -> float:
	if not is_finite(at) or _rng.randf() < loss:
		return INF
	for gap: Vector2 in _gaps:
		if at >= gap.x and at < gap.y:
			return INF
	var arrives: float = at + delay + _rng.randf() * jitter
	for stall: Vector2 in _stalls:
		if arrives >= stall.x and arrives < stall.y:
			return stall.y
	return arrives


## How long the host's word takes, s: now and then it is said just as nothing
## gets through any more.
func _word_trip() -> float:
	return _reliable_trip() + maxf(_rng.randf_range(-1.0, 1.0), 0.0) * longest_outage


## How long something takes that is sent again until it arrives, s.
func _reliable_trip() -> float:
	var trip: float = delay + _rng.randf() * jitter
	while _rng.randf() < loss:
		trip += 2.0 * delay + _rng.randf() * jitter
	return trip


func _plan_outages(length: float) -> void:
	_gaps.clear()
	_stalls.clear()
	var at: float = START
	while at < START + length:
		at += _rng.randf_range(0.3, 1.7) * outage_every
		if longest_outage > 0.0:
			_gaps.append(Vector2(at, at + _rng.randf_range(0.2, 1.0) * longest_outage))
		at += outage_every * 0.5
		if longest_stall > 0.0:
			_stalls.append(Vector2(at, at + _rng.randf_range(0.2, 1.0) * longest_stall))
