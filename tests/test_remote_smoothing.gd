extends GutTest
## How evenly another player is drawn when the updates about it come through
## a poor connection: the clock, the buffer and the stand-in link together.
## A sender runs at a steady speed; the speed it is drawn at is compared.

const SPEED: float = 4.0
const SEND_INTERVAL: float = 0.05
const FRAME: float = 1.0 / 120.0
const WARM_UP_SECONDS: float = 2.0
const RUN_SECONDS: float = 20.0
const SEED: int = 7
const SHOW_DELAY: float = 0.15


## Returns the root-mean-square error of the drawn speed, in m/s. With
## `stamp_on_arrival`, updates are placed by when they arrive instead of by
## when they were sent.
func _drawn_speed_error(
	delay: float, jitter: float, loss: float, stamp_on_arrival: bool = false
) -> float:
	var link: LinkConditioner = LinkConditioner.new(SEED)
	link.delay = delay
	link.jitter = jitter
	link.loss = loss
	var clock: RemoteClock = RemoteClock.new()
	var buffer: SnapshotInterpolator = SnapshotInterpolator.new()
	# Held in an array so the deliveries read the time they run at.
	var now: Array[float] = [0.0]
	var next_send: float = 0.0
	var last_x: float = 0.0
	var frames: int = 0
	var squared: float = 0.0
	while now[0] < RUN_SECONDS:
		while next_send <= now[0]:
			link.submit(next_send, _receive.bind(clock, buffer, now, next_send, stamp_on_arrival))
			next_send += SEND_INTERVAL
		link.release_due(now[0])
		if buffer.sample(now[0] - SHOW_DELAY):
			if now[0] > WARM_UP_SECONDS:
				squared += pow((buffer.position.x - last_x) / FRAME - SPEED, 2.0)
				frames += 1
			last_x = buffer.position.x
		now[0] += FRAME
	return sqrt(squared / frames)


func _receive(
	clock: RemoteClock, buffer: SnapshotInterpolator, now: Array[float], sent: float,
	stamp_on_arrival: bool,
) -> void:
	var time: float = now[0] if stamp_on_arrival else clock.to_local(sent, now[0])
	buffer.push(time, Vector3(sent * SPEED, 0.0, 0.0), 0.0, 0.0)


func test_a_clean_link_draws_the_true_speed() -> void:
	assert_lt(_drawn_speed_error(0.0, 0.0, 0.0), 0.05)


func test_delay_and_jitter_do_not_show() -> void:
	assert_lt(_drawn_speed_error(0.1, 0.04, 0.0), 0.05)


func test_placing_updates_by_arrival_would_let_jitter_through() -> void:
	assert_gt(_drawn_speed_error(0.1, 0.04, 0.0, true), 1.0)


func test_one_update_in_ten_lost_does_not_show() -> void:
	assert_lt(_drawn_speed_error(0.1, 0.04, 0.1), 0.05)


func test_a_bad_link_still_draws_close_to_the_true_speed() -> void:
	assert_lt(_drawn_speed_error(0.2, 0.08, 0.2), 0.5)
