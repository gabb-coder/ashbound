class_name MovementCase
extends TerrainWalkCase
## Shared by the tests of what the host makes of players' reports of their
## movement: records the real player, and plays that to the host's judge
## through connections of every quality (MovementReplay), with the ground and
## whatever else the player met still standing there.

## Delay and jitter in seconds, and the share of sends lost.
const LINKS: Dictionary[String, Vector3] = {
	"clean": Vector3.ZERO,
	"120/40/10": Vector3(0.12, 0.04, 0.10),
	"250/80/5": Vector3(0.25, 0.08, 0.05),
	"250/200/30": Vector3(0.25, 0.20, 0.30),
}
const DRAWS: int = 6
## The slowest computer drawn for has this many physics ticks in a frame.
const SLOW_FRAME: int = 4

var track: MovementTrack
var surroundings: WorldSurroundings


func before_each() -> void:
	super()
	track = MovementTrack.new()
	surroundings = WorldSurroundings.new(
		get_viewport().find_world_3d(),
		preload("res://src/net/default_movement_limits.tres"),
		preload("res://src/player/default_movement_settings.tres"),
	)


## Lets `count` ticks go by and notes where the player is after each.
func record(count: int) -> void:
	for _tick: int in count:
		await get_tree().physics_frame
		track.note(player)


## The host respawns the player at `at` (canonical).
func respawn(at: Vector3) -> void:
	player._locomotion.set_downed(false)
	player.place(at)
	track.respawns.append(track.places.size())
	track.note(player)


## The level's own flat ground round the start, which is not streamed.
func add_pad() -> void:
	var pad: Rect2 = GroundFixtures.SETTINGS.pad
	var middle: Vector2 = pad.get_center()
	add_obstacle(Vector3(middle.x, -0.5, middle.y), Vector3(pad.size.x, 1.0, pad.size.y))


## A box of `size` in the way, its middle at `at` (canonical).
func add_obstacle(at: Vector3, size: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var holder: CollisionShape3D = CollisionShape3D.new()
	holder.shape = box
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(SurfaceMaterial.META_KEY, GroundFixtures.SETTINGS.soil)
	body.add_child(holder)
	body.add_child(OriginShiftFollower.new())
	body.position = WorldOrigin.to_local(at)
	add_child_autofree(body)


func set_down(is_down: bool) -> void:
	player._locomotion.set_downed(is_down)
	track.words[track.places.size()] = is_down


## Plays the track over every kind of connection, several times each, with
## outages, stalls and clocks that are off, and expects not one refusal.
func assert_believed(what: String) -> void:
	# The physics engine has to have heard of the last move of the origin.
	await ticks(3)
	var reports: int = 0
	for link: String in LINKS:
		var quality: Vector3 = LINKS[link]
		for draw: int in DRAWS:
			var replay: MovementReplay = MovementReplay.new(quality.x, quality.y, quality.z)
			if draw > 0:
				replay.longest_outage = 2.0
				replay.longest_stall = 1.2
				replay.outage_every = 8.0
				replay.clock_error = 0.03
			replay.ticks_per_frame = SLOW_FRAME if draw % 2 == 1 else 1
			replay.run(track, surroundings, hash([what, link, draw]))
			reports += replay.reports
			assert_eq(replay.refusals, 0, "%s, %s, %d: %s" % [what, link, draw, replay.summary()])
			assert_gt(
				replay.verdicts.get(MovementJudge.Verdict.ACCEPTED, 0),
				roundi(track.seconds() * 20.0 * (1.0 - quality.z) * 0.2), "%s, %s" % [what, link],
			)
	gut.p("%s: %.0f s, %d reports, fastest %.2f m/s over 0.5 s" % [
		what, track.seconds(), reports, track.fastest(30),
	])


## Plays the track as `cheat` bends it over every kind of connection and
## returns the worst of them, the latest the player was sent back, s.
func caught_after(cheat: Callable) -> float:
	await ticks(3)
	var latest: float = 0.0
	for link: String in LINKS:
		var quality: Vector3 = LINKS[link]
		var replay: MovementReplay = MovementReplay.new(quality.x, quality.y, quality.z)
		replay.cheat = cheat
		replay.run(track, surroundings, hash(link))
		gut.p("%s: %s" % [link, replay.summary()])
		latest = maxf(latest, replay.first_send_back)
	return latest
