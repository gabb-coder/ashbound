extends FigureCase
## A beaten monster as it is seen and heard, on every peer alike: head low,
## lame on one foreleg and short of breath on the way home, then down on its
## belly, its hitboxes with it, with a sound for each.

const YIELD: int = MonsterStateId.Id.YIELD
const WALKING: int = MonsterStateId.YIELD_WALKING
const LYING: int = MonsterStateId.YIELD_LYING
const RISING: int = MonsterStateId.YIELD_RISING
const LIMPING: Vector3 = Vector3(0.0, 0.0, -1.1)
const FETCHER: MonsterArchetype = preload("res://src/enemies/archetypes/fetcher.tres")
## A drawn part may differ from its hitbox by this much, m: the nod and the
## bob are on top of the pose.
const LEEWAY: float = 0.09
## No hitbox moves faster than this going down, m/s.
const FASTEST_DROP: float = 1.5

## Every sound made: [id, loudness, session time].
var _heard: Array[Array] = []


func before_each() -> void:
	super.before_each()
	_heard = []
	EventBus.noise_made.connect(_on_noise)


func after_each() -> void:
	EventBus.noise_made.disconnect(_on_noise)
	super.after_each()


func _on_noise(sound: SoundSet, _at: Vector3, loudness: float, _maker: int) -> void:
	_heard.append([String(sound.id), loudness, NetManager.session_time()])


func _count(id: String) -> int:
	return _heard.filter(func(made: Array) -> bool: return made[0] == id).size()


## A fetcher that does only what the test tells it to.
func _fetcher() -> Monster:
	var monster: Monster = _monster(FETCHER)
	monster.get_node(^"Brain").process_mode = Node.PROCESS_MODE_DISABLED
	_figure(monster).paw_landed.connect(
		func(at: Vector3, surface: SurfaceMaterial, speed: float) -> void:
			_landings.append([at, surface, speed, monster.pose_time]))
	return monster


## Hitbox centres `t` s into YIELD with `aux`.
func _centres(aux: int, t: float) -> PackedVector3Array:
	var centres: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	MonsterPose.apply(FETCHER, YIELD, t, aux, Vector3.ZERO, 0.0, centres, radii)
	return centres


func test_the_hitboxes_go_low_and_then_down_without_a_jump() -> void:
	var rest: PackedVector3Array = FETCHER.pose.rest_centres()
	var step: float = 1.0 / Engine.physics_ticks_per_second
	var last: PackedVector3Array = _centres(WALKING, 0.0)
	assert_eq(last, rest, "from where it stood")
	for part: Array in [[WALKING, 2.0], [LYING, 3.0]]:
		for tick: int in roundi(part[1] / step):
			var now: PackedVector3Array = _centres(part[0], tick * step)
			for slot: int in MonsterPose.COUNT:
				assert_lte(now[slot].distance_to(last[slot]) / step, FASTEST_DROP)
			last = now
	var walking: PackedVector3Array = _centres(WALKING, 5.0)
	assert_lt(walking[MonsterPose.HEAD].y, rest[MonsterPose.CHEST].y, "head below its back")
	assert_gt(last[MonsterPose.HEAD].y, 0.15, "its head on the ground, not in it")
	for slot: int in [MonsterPose.CHEST, MonsterPose.BELLY, MonsterPose.HAUNCH]:
		assert_lt(last[slot].y, 0.45, "its body lies")


func test_it_gets_up_from_lying_to_standing_without_a_jump() -> void:
	var step: float = 1.0 / Engine.physics_ticks_per_second
	var last: PackedVector3Array = _centres(LYING, 60.0)
	for tick: int in roundi(FETCHER.get_up_seconds / step) + 1:
		var now: PackedVector3Array = _centres(RISING, tick * step)
		for slot: int in MonsterPose.COUNT:
			assert_lte(now[slot].distance_to(last[slot]) / step, FASTEST_DROP)
		last = now
	assert_eq(last, FETCHER.pose.rest_centres(), "as the state after it begins")
	var face: MonsterExpression = MonsterExpression.new()
	var folded: Array[float] = []
	for share: float in [0.0, 0.5, 1.0]:
		var into: float = FETCHER.get_up_seconds * share
		face.update(FETCHER, MonsterFigureSettings.new(), YIELD, into, RISING, Vector3.ZERO, 0.0)
		folded.append(snappedf(face.lie, 0.01))
	assert_eq(folded, [1.0, 0.5, 0.0] as Array[float], "its legs unfold with it")


func test_it_is_seen_and_heard_to_get_up() -> void:
	var monster: Monster = _fetcher()
	monster.set_state(YIELD, Vector3.ZERO, LYING)
	await _drive(monster, Vector3.ZERO, 2.5)
	_heard.clear()
	var heights: Array[float] = []
	var worst: Array[float] = [0.0]
	var watch: Callable = func() -> void:
		var head: Vector3 = _bone(monster, MonsterBones.Bone.HEAD).origin
		heights.append(head.y)
		worst[0] = maxf(worst[0], head.distance_to(_figure(monster).trunk.centres[MonsterPose.HEAD]))
	monster.set_state(YIELD, Vector3.ZERO, RISING)
	await _drive(monster, Vector3.ZERO, FETCHER.get_up_seconds, watch)
	assert_lt(heights[0], 0.4, "from the ground")
	assert_gt(heights[-1], 0.85, "to its feet")
	assert_between(heights[heights.size() / 4], 0.4, 0.8, "by degrees")
	assert_lt(worst[0], LEEWAY, "its hitboxes with it")
	assert_eq(_count("ashmaw_huff"), 1)
	gut.p("steps %d breaths %d" % [_count("ashmaw_step"), _count("ashmaw_breath")])


func test_it_is_drawn_where_its_hitboxes_are() -> void:
	var monster: Monster = _fetcher()
	await _drive(monster, LIMPING, 0.5)
	monster.set_state(YIELD)
	var parts: Dictionary[int, int] = {
		MonsterPose.HEAD: MonsterBones.Bone.HEAD, MonsterPose.CHEST: MonsterBones.Bone.CHEST,
		MonsterPose.HAUNCH: MonsterBones.Bone.HAUNCH,
	}
	var worst: Array[float] = [0.0]
	var watch: Callable = func() -> void:
		for slot: int in parts:
			var judged: Vector3 = _figure(monster).trunk.centres[slot]
			worst[0] = maxf(worst[0], _bone(monster, parts[slot]).origin.distance_to(judged))
	await _drive(monster, LIMPING, 3.0, watch)
	assert_gt(worst[0], 0.02, "its head nods")
	assert_lt(worst[0], LEEWAY, "but not off what is aimed at")
	monster.set_state(YIELD, Vector3.ZERO, LYING)
	await _drive(monster, Vector3.ZERO, 2.5)
	worst[0] = 0.0
	await _drive(monster, Vector3.ZERO, 0.5, watch)
	assert_lt(worst[0], LEEWAY, "lying too")
	assert_lt(_bone(monster, MonsterBones.Bone.CHEST).origin.y, 0.45, "it is down")


func test_it_goes_lame_unevenly_and_only_when_beaten() -> void:
	var gait: MonsterGait = MonsterGait.new(MonsterFigureSettings.new())
	gait.lame = MonsterGait.Leg.FORE_LEFT
	var even: Array[float] = _fore_shares(gait)
	assert_almost_eq(even[0], even[1], 0.02, "sound: each forepaw is down as long")
	assert_almost_eq(even[2], 0.5, 0.02, "and they come down evenly")
	gait.limp = 1.0
	var lame: Array[float] = _fore_shares(gait)
	assert_lt(lame[0], lame[1] - 0.15, "lame: less weight on the bad one")
	assert_lt(lame[2], 0.42, "and the sound one hurries down after it")


## Over a stride: the share of it the left forepaw is down, that the right
## one is, and how long after the left the right comes down.
func _fore_shares(gait: MonsterGait) -> Array[float]:
	const STEPS: int = 400
	var down: Array[int] = [0, 0]
	var landed: Array[float] = [NAN, NAN]
	var legs: Array[int] = [MonsterGait.Leg.FORE_LEFT, MonsterGait.Leg.FORE_RIGHT]
	for step: int in STEPS:
		gait.phase = float(step) / STEPS
		for side: int in 2:
			down[side] += 1 if gait.is_down(legs[side]) else 0
			if gait.leg_phase(legs[side]) < 1.0 / STEPS:
				landed[side] = gait.phase
	return [
		float(down[0]) / STEPS, float(down[1]) / STEPS, fposmod(landed[1] - landed[0], 1.0),
	]


func test_it_is_heard_all_the_way_home_and_lying_down() -> void:
	var monster: Monster = _fetcher()
	await _drive(monster, LIMPING, 0.5)
	_heard.clear()
	monster.set_state(YIELD)
	await _drive(monster, LIMPING, 7.0)
	assert_gte(_count("ashmaw_huff"), 2, "as it gives up, and on the way")
	assert_gte(_count("ashmaw_breath"), 4, "breathing hard")
	assert_gte(_count("ashmaw_step"), 16, "and every paw")
	_heard.clear()
	var lay_at: float = NetManager.session_time()
	monster.set_state(YIELD, Vector3.ZERO, LYING)
	await _drive(monster, Vector3.ZERO, 3.0)
	assert_eq(_count("ashmaw_settle"), 1, "its body coming to rest")
	for made: Array in _heard:
		if made[0] == "ashmaw_settle":
			var after: float = made[2] - lay_at
			assert_almost_eq(after, FETCHER.lie_down_seconds, 0.15, "as it is seen to")
	_heard.clear()
	await _drive(monster, Vector3.ZERO, 5.0)
	assert_gte(_count("ashmaw_breath"), 1, "it goes on breathing")


func test_one_already_lying_is_not_heard_to_lie_down() -> void:
	var monster: Monster = _fetcher()
	await _drive(monster, Vector3.ZERO, 0.2)
	_heard.clear()
	var long_ago: float = monster.pose_time - 60.0
	monster.state = YIELD
	monster.state_aux = LYING
	monster.state_started_at = long_ago
	monster.state_entered.emit(YIELD, long_ago, Vector3.ZERO, LYING, 60.0)
	await _drive(monster, Vector3.ZERO, 0.5)
	assert_eq(_count("ashmaw_settle") + _count("ashmaw_huff"), 0)
	assert_lt(_bone(monster, MonsterBones.Bone.CHEST).origin.y, 0.45, "it is just there")


func test_its_settling_sound_is_sound() -> void:
	assert_eq(FETCHER.settle_sound.get_problems(), PackedStringArray())
