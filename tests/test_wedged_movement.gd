extends MovementCase
## The host puts up with a player who is jammed between rocks high over the
## ground, stands there, is moved out of them and runs and jumps about in
## them, through every quality of connection.

const Wedged: GDScript = preload("res://tests/test_player_wedged.gd")
## Where the player's feet are put, canonical, m: so high that only the rocks
## can hold them up.
const PLACE: Vector3 = Vector3(0.0, 6.0, -8.0)
const WAYS: int = 8


func before_each() -> void:
	super()
	stream()
	add_pad()


func _rock(turned: Quaternion, at: Vector3, size: Vector3) -> void:
	add_obstacle(PLACE + at, size)
	(get_child(get_child_count() - 1) as Node3D).quaternion = turned.normalized()


## The player among the rocks, for a while at rest and then every way.
func _stay_and_get_out() -> void:
	player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.place(PLACE + Vector3.UP * 0.02)
	await record(2 * TICKS)
	hold(&"move_forward")
	for way: int in WAYS:
		player.rotation.y = TAU * way / WAYS
		for tick: int in TICKS:
			hold(&"jump", tick % 20 < 4)
			await record(1)


## What it reports from the notch is not all believed: for the quarter of a
## second until it is let go it hangs there by its sides, and nothing is under
## its feet. That may never last until the host sends it back.
func test_held_fast_in_a_notch() -> void:
	for box: Array in Wedged.NOTCH:
		_rock(box[0], box[1], box[2])
	await _stay_and_get_out()
	await _assert_never_sent_back("notch")


func test_running_into_the_notch_again_and_again() -> void:
	for box: Array in Wedged.NOTCH:
		_rock(box[0], box[1], box[2])
	add_obstacle(PLACE + Vector3(0.0, -1.1, 0.0), Vector3(8.0, 1.0, 8.0))
	player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.place(PLACE + Vector3(0.0, -0.5, 1.5))
	hold(&"move_forward")
	for tick: int in 12 * TICKS:
		hold(&"jump", tick % 40 < 4)
		await record(1)
	assert_lt(player.get_world_position().z - PLACE.z, 0.6, "it is in there")
	await _assert_never_sent_back("running into the notch")


func _assert_never_sent_back(what: String) -> void:
	await ticks(3)
	for link: String in LINKS:
		var quality: Vector3 = LINKS[link]
		for draw: int in DRAWS:
			var replay: MovementReplay = MovementReplay.new(quality.x, quality.y, quality.z)
			replay.ticks_per_frame = SLOW_FRAME if draw % 2 == 1 else 1
			replay.run(track, surroundings, hash([what, link, draw]))
			assert_eq(replay.first_send_back, INF, "%s, %s, %d: %s" % [what, link, draw, replay.summary()])


func test_standing_in_a_gap_too_narrow_for_the_feet() -> void:
	for box: Array in Wedged.GAP:
		_rock(box[0], box[1], box[2])
	await _stay_and_get_out()
	await assert_believed("gap")


func test_standing_between_two_leaning_faces() -> void:
	for side: float in [-1.0, 1.0]:
		var turned: Quaternion = Quaternion(Vector3.FORWARD, deg_to_rad(10.0) * side)
		_rock(turned, Vector3(side * 0.25, 0.0, 0.0) + turned * Vector3(side * 0.5, 0.0, 0.0), Vector3(1.0, 6.0, 8.0))
	await _stay_and_get_out()
	assert_gt(track.places[2 * TICKS - 1].y, PLACE.y - 2.0, "it stood between them")
	await assert_believed("two faces")
