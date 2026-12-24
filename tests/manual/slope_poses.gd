extends "res://tests/manual/slope_walk.gd"
## Holds one fetcher in each of its poses on real generated slopes, facing up
## the hill and across it, prints how far the drawn head and trunk are from
## the hitboxes there and how near the drawn body comes to the ground, and
## films it. SCENE=slope_poses slope_walk.sh OUT_FOLDER runs it.

const Id = MonsterStateId.Id
## Each pose: name, state, aux, seconds into it.
const POSES: Array[Array] = [
	["stand", Id.HUNT, 0, 1.0], ["search", Id.SEARCH, 0, 1.0], ["howl", Id.HOWL, 0, 0.9],
	["windup", Id.WINDUP, 0, 0.45], ["stagger", Id.STAGGER, 0, 0.2],
	["lying", Id.YIELD, MonsterStateId.YIELD_LYING, 3.0], ["dead", Id.DEAD, 0, 2.0],
]


func _look_at_place(place: SlopeGround.Place, bumpy: bool) -> void:
	if bumpy:
		return
	await _settle_at(place)
	var side: Vector3 = place.up.cross(Vector3.UP)
	print("slope: %.1f  pose  hitbox off the drawn bone   lowest bone off ground" % place.slope)
	for way: Array in [["up", place.up], ["across", side]]:
		for pose: Array in POSES:
			_label = "%.1f_%s_%s" % [place.slope, way[0], pose[0]]
			await _hold(place, way, pose)


func _hold(place: SlopeGround.Place, way: Array, pose: Array) -> void:
	var facing: float = MonsterMotor.yaw_of(way[1])
	_monster = Combat.enemies.spawn(MonsterKinds.FETCHER, -1, place.at, facing)
	_monster.get_node(^"Brain").process_mode = Node.PROCESS_MODE_DISABLED
	_wanted = way[1]
	_monster.thinking.connect(func(delta: float) -> void: _monster.drive(Vector3.ZERO, facing, delta))
	await get_tree().create_timer(0.6, true, true).timeout
	_monster.set_state(pose[1], Vector3.ZERO, pose[2])
	await get_tree().create_timer(pose[3], true, true).timeout
	var figure: MonsterFigure = _monster.get_node(^"Figure")
	var skeleton: Skeleton3D = figure.find_children("*", "Skeleton3D", true, false)[0]
	var head: Vector3 = figure.global_transform * figure.head_position()
	var off: float = head.distance_to(_monster.hitboxes.get_hitbox(MonsterPose.HEAD).global_position)
	var lowest: float = INF
	for bone: int in skeleton.get_bone_count():
		var at: Vector3 = WorldOrigin.to_world(
			figure.global_transform * skeleton.get_bone_pose_position(bone)
		)
		lowest = minf(lowest, at.y - _manager.ground_height(at))
	print("slope: %s  %-8s %-8s  %6.3f   %6.3f" % [_label, way[0], pose[0], off, lowest])
	_since_still = STILL_EVERY
	_watching = true
	await get_tree().create_timer(0.05, true, true).timeout
	_watching = false
	Combat.enemies.despawn(_monster)
	await get_tree().process_frame
