extends YardCase
## A called pack still comes in unseen with the yard filled: from either den
## there is a hidden place for each of the largest pack, for the vents its
## animals are called to, whoever stands round those.

const CUE: PackCueSettings = preload("res://src/story/default_pack_cue.tres")
## Vents Two, Five and Six.
const CALLED_TO: Array[Vector3] = [
	Vector3(-7.0, 0.0, -20.0), Vector3(1.0, 0.0, 11.0), Vector3(-20.0, 0.0, -38.0),
]
## Where up to four players stand round one, and how high their eyes are, m.
const ROUND: Array[Vector3] = [
	Vector3(1.0, 1.6, 1.0), Vector3(-3.0, 1.6, 2.0), Vector3(2.0, 1.6, -4.0),
	Vector3(-2.0, 1.6, -2.0),
]
const LARGEST_PACK: int = 6
## Its way may be so many times as long as straight, and so much more, m.
const DETOUR: float = 1.5
const DETOUR_MORE: float = 12.0


func test_a_whole_pack_comes_in_hidden_from_either_den() -> void:
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var blocked: Callable = func(from: Vector3, to: Vector3) -> bool:
		return WorldRay.is_blocked(space, from, to)
	var cue: PackCuePlace = PackCuePlace.new(CUE, baker.closest_point, baker.find_path, blocked)
	for vent: Vector3 in CALLED_TO:
		var eyes: PackedVector3Array = PackedVector3Array()
		for stand: Vector3 in ROUND:
			eyes.append(vent + stand)
		for den: Vector3 in [DEN_EAST, DEN_NORTH]:
			var taken: PackedVector3Array = PackedVector3Array()
			for number: int in LARGEST_PACK:
				var at: Vector3 = cue.find(vent, den, taken, eyes)
				var what: String = "%d for %s from %s at %s" % [number, vent, den, at]
				assert_true(at.is_finite(), what)
				assert_false(cue.is_seen(at, vent, eyes), "hidden: " + what)
				assert_between(at.distance_to(vent), CUE.nearest - 1.0, CUE.furthest + 1.0, what)
				var length: float = way_length(at, vent, CUE.way_end_leeway)
				assert_lt(length, at.distance_to(vent) * DETOUR + DETOUR_MORE, what)
				taken.append(at)
			gut.p("%s from %s: %s" % [vent, den, taken])
