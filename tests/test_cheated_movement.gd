extends MovementCase
## A player whose peer reports what no body could do is sent back, through
## good connections and bad, and nobody else sees it go there.

const HONEST: int = 2 * TICKS


## A straight run of 12 s over the pad, 2 s of it honest.
func _run_over_the_pad() -> void:
	arrive(Vector2(0.0, 100.0), Vector2(0.0, -1.0))
	add_pad()
	hold(&"move_forward")
	hold(&"sprint")
	await ticks(TICKS)
	await record(12 * TICKS)
	assert_gt(track.fastest(30), 6.0)


## Seconds into the cheating.
func _cheated(tick: int) -> float:
	return maxf(tick - HONEST, 0.0) / TICKS


func test_the_run_itself_is_believed() -> void:
	await _run_over_the_pad()
	await assert_believed("run")


func test_running_half_as_fast_again() -> void:
	await _run_over_the_pad()
	var start: Vector3 = track.places[HONEST]
	var latest: float = await caught_after(func(tick: int, at: Vector3) -> Vector3:
		return start + (at - start) * 1.5 if tick > HONEST else at)
	assert_between(latest, 2.0, 7.0)


func test_running_twice_as_fast() -> void:
	await _run_over_the_pad()
	var start: Vector3 = track.places[HONEST]
	var latest: float = await caught_after(func(tick: int, at: Vector3) -> Vector3:
		return start + (at - start) * 2.0 if tick > HONEST else at)
	assert_between(latest, 2.0, 4.5)


func test_leaps_of_five_metres_every_second_of_a_run() -> void:
	await _run_over_the_pad()
	var latest: float = await caught_after(func(tick: int, at: Vector3) -> Vector3:
		return at + Vector3.LEFT * 5.0 * ceilf(_cheated(tick)))
	assert_between(latest, 2.0, 6.0)


func test_a_leap_of_twenty_metres() -> void:
	await _run_over_the_pad()
	var latest: float = await caught_after(func(tick: int, at: Vector3) -> Vector3:
		return at + Vector3.LEFT * 20.0 * minf(ceilf(_cheated(tick)), 1.0))
	assert_between(latest, 2.0, 3.0)


func test_flying() -> void:
	await _run_over_the_pad()
	var latest: float = await caught_after(func(tick: int, at: Vector3) -> Vector3:
		return at + Vector3.UP * minf(_cheated(tick) * 2.5, 6.0))
	assert_between(latest, 2.0, 6.0)


func test_shooting_up_into_the_air() -> void:
	await _run_over_the_pad()
	var latest: float = await caught_after(func(tick: int, at: Vector3) -> Vector3:
		return at + Vector3.UP * _cheated(tick) * 12.0)
	assert_between(latest, 2.0, 4.0)


func test_under_the_ground() -> void:
	await _run_over_the_pad()
	var latest: float = await caught_after(func(tick: int, at: Vector3) -> Vector3:
		return at + Vector3.DOWN * minf(_cheated(tick), 2.0))
	assert_between(latest, 2.0, 4.0)


func test_out_of_the_world() -> void:
	arrive(Vector2(7820.0, 300.0), Vector2(1.0, 0.0))
	await record(4 * TICKS)
	var latest: float = await caught_after(func(tick: int, at: Vector3) -> Vector3:
		return at + Vector3.RIGHT * 6.0 * minf(_cheated(tick) * 1e6, 100.0))
	assert_between(latest, 2.0, 3.0)


## Reports itself down, as the host says, and runs on.
func test_running_while_down() -> void:
	await _run_over_the_pad()
	track.words[HONEST] = true
	for tick: int in range(HONEST, track.stances.size()):
		track.stances[tick] = PlayerStance.Kind.DOWNED
	assert_between(await caught_after(Callable()), 4.0, 6.0)


## Takes no notice of having been put down.
func test_not_going_down() -> void:
	await _run_over_the_pad()
	track.words[HONEST] = true
	assert_between(await caught_after(Callable()), 7.0, 11.0)
