extends GutTest
## The client's adaptive view delay for host-driven movers: it aims at the
## worst recent lateness plus a send interval and a margin, jumps there once
## seeded, then slews, fast up and slow down.

const SETTINGS: RemoteViewSettings = preload("res://src/net/default_remote_view.tres")
const EPSILON: float = 0.00001
## One send interval plus the margin at the shipped settings, s.
const ADDED: float = 1.0 / 20.0 + 0.02
const FRAME: float = 1.0 / 60.0
const SEND_INTERVAL: float = 1.0 / 20.0
const SEED: int = 11

var _delay: ViewDelay


func before_each() -> void:
	_delay = ViewDelay.new(SETTINGS)


## Notes one snapshot per entry of `lateness`, arriving `spacing` seconds
## apart from `start`.
func _note(lateness: Array[float], start: float = 10.0, spacing: float = SEND_INTERVAL) -> float:
	var arrived: float = start
	for late: float in lateness:
		_delay.note_arrival(arrived - late, arrived)
		arrived += spacing
	return arrived


func test_the_shipped_settings_load_with_their_limits() -> void:
	assert_almost_eq(SETTINGS.min_view_delay, 0.06, EPSILON)
	assert_almost_eq(SETTINGS.max_view_delay, 0.35, EPSILON)
	assert_almost_eq(SETTINGS.slew_up, 0.25, EPSILON)
	assert_almost_eq(SETTINGS.slew_down, 0.02, EPSILON)
	assert_eq(SETTINGS.seed_samples, 3)
	assert_almost_eq(1.0 / SETTINGS.send_rate_hz + SETTINGS.view_margin_seconds, ADDED, EPSILON)


func test_it_seeds_to_the_worst_lateness_after_three_snapshots() -> void:
	_note([0.10, 0.14] as Array[float])
	assert_false(_delay.is_seeded())
	_note([0.12] as Array[float], 10.2)
	assert_true(_delay.is_seeded())
	assert_almost_eq(_delay.current(), 0.14 + ADDED, EPSILON, "jumps straight to the aim")


func test_before_seeding_it_follows_the_aim_and_starts_at_the_most_allowed() -> void:
	assert_almost_eq(_delay.step(FRAME), SETTINGS.max_view_delay, EPSILON, "nothing seen yet")
	_note([0.05] as Array[float])
	assert_almost_eq(_delay.step(FRAME), 0.05 + ADDED, EPSILON, "no slewing before seeding")


func test_it_slews_up_at_its_limit_without_overshooting() -> void:
	var arrived: float = _note([0.05, 0.05, 0.05] as Array[float])
	var start: float = _delay.current()
	_note([0.20] as Array[float], arrived)
	assert_almost_eq(_delay.step(0.1), start + 0.25 * 0.1, EPSILON)
	assert_almost_eq(_delay.step(0.1), start + 0.25 * 0.2, EPSILON)
	assert_almost_eq(_delay.step(1.0), 0.20 + ADDED, EPSILON, "stops at the aim")


func test_it_slews_down_slowly_once_late_snapshots_leave_the_window() -> void:
	var arrived: float = _note([0.20, 0.20, 0.20] as Array[float])
	var high: float = _delay.current()
	arrived = _note([0.05] as Array[float], arrived)
	assert_almost_eq(_delay.step(1.0), high, EPSILON, "the late ones are still remembered")
	_note([0.05] as Array[float], arrived + SETTINGS.lateness_window_seconds)
	assert_almost_eq(_delay.target(), 0.05 + ADDED, EPSILON, "forgotten after the window")
	assert_almost_eq(_delay.step(1.0), high - 0.02, EPSILON)
	assert_almost_eq(_delay.step(100.0), 0.05 + ADDED, EPSILON, "stops at the aim")


func test_it_stays_within_its_limits() -> void:
	_note([-0.1, -0.1, -0.1] as Array[float])
	assert_almost_eq(_delay.current(), SETTINGS.min_view_delay, EPSILON)
	_delay.reset()
	_note([0.5, 0.5, 0.5] as Array[float])
	assert_almost_eq(_delay.current(), SETTINGS.max_view_delay, EPSILON)


func test_a_clock_step_shifts_the_delay_and_every_reading() -> void:
	_note([0.10, 0.10, 0.10] as Array[float])
	_delay.step(1.0)
	var before: float = _delay.current()
	_delay.note_clock_step(0.03)
	assert_almost_eq(_delay.current(), before + 0.03, EPSILON)
	assert_almost_eq(_delay.target(), before + 0.03, EPSILON, "stored lateness moved too")
	assert_almost_eq(_delay.step(1.0), before + 0.03, EPSILON, "so nothing slews")
	_delay.note_clock_step(-0.05)
	assert_almost_eq(_delay.target(), before - 0.02, EPSILON)
	assert_almost_eq(_delay.step(0.0), before - 0.02, EPSILON)


## A clock step carries the delay with the clock, but never past its limits:
## the pose age a client reports stays within what the host accepts.
func test_a_clock_step_never_takes_the_delay_past_its_limits() -> void:
	_note([0.5, 0.5, 0.5] as Array[float])
	_delay.note_clock_step(0.03)
	assert_almost_eq(_delay.current(), SETTINGS.max_view_delay, EPSILON, "no higher than the most")
	assert_almost_eq(_delay.step(FRAME), SETTINGS.max_view_delay, EPSILON)
	_delay.reset()
	_note([-0.1, -0.1, -0.1] as Array[float])
	_delay.note_clock_step(-0.03)
	assert_almost_eq(_delay.current(), SETTINGS.min_view_delay, EPSILON, "no lower than the least")


func test_readings_outside_the_floor_and_ceiling_are_ignored() -> void:
	_note([-0.6, 2.5, NAN, INF] as Array[float])
	assert_false(_delay.is_seeded(), "none of them counted")
	assert_almost_eq(_delay.target(), SETTINGS.max_view_delay, EPSILON, "nothing remembered")
	_note([0.10, 0.10, 0.10, -0.6, 2.5] as Array[float], 20.0)
	assert_almost_eq(_delay.target(), 0.10 + ADDED, EPSILON)


func test_reset_forgets_everything() -> void:
	_note([0.10, 0.10, 0.10] as Array[float])
	_delay.reset()
	assert_false(_delay.is_seeded())
	assert_almost_eq(_delay.current(), SETTINGS.max_view_delay, EPSILON)


## 20 s of 20 Hz snapshots over a link with 120 ms lag, 40 ms jitter and 10%
## loss, released on 60 Hz client frames.
func test_it_settles_between_0_21_and_0_25_at_lag_120_jitter_40() -> void:
	var link: LinkConditioner = LinkConditioner.new(SEED)
	link.delay = 0.12
	link.jitter = 0.04
	link.loss = 0.1
	# Held in an array so each delivery reads the frame it runs in.
	var now: Array[float] = [0.0]
	var next_send: float = 0.0
	var lowest: float = INF
	var highest: float = -INF
	while now[0] < 20.0:
		while next_send <= now[0]:
			link.submit(next_send, _arrive.bind(next_send, now))
			next_send += SEND_INTERVAL
		link.release_due(now[0])
		var delay: float = _delay.step(FRAME)
		if now[0] > 3.0:
			lowest = minf(lowest, delay)
			highest = maxf(highest, delay)
		now[0] += FRAME
	assert_true(_delay.is_seeded())
	assert_gte(lowest, 0.21)
	assert_lte(highest, 0.25)


func _arrive(sent_at: float, now: Array[float]) -> void:
	_delay.note_arrival(sent_at, now[0])
