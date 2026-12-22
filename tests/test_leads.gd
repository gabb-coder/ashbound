extends GutTest
## Leads and AttackReach, pure: whom a monster hunts (spotted and up, in
## sight first, then the nearest), what it looks into (a fresh sound or hit,
## else a newer suspicion of a player seen up), where its leash stops it, which attack reaches
## a quarry and whether they are in front of it.

const EXACT: float = 0.0001
const FROM: Vector3 = Vector3(10.0, 0.0, 10.0)
const NOW: float = 50.0
const NEAR: int = 2
const FAR: int = 3
const DOWNED: int = 4
const SUSPECT: int = 5
const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
const DOWN: PlayerCondition.Kind = PlayerCondition.Kind.DOWNED

var settings: PerceptionSettings
var memory: PerceptionMemory


func before_each() -> void:
	settings = MonsterFixtures.ashmaw().perception
	memory = PerceptionMemory.new(settings)


func _see(peer: int, at: Vector3, gain: float, condition: PlayerCondition.Kind = ALIVE) -> void:
	memory.saw(peer, at, Vector3.ZERO, 0.0, condition, gain, NOW)



func test_the_quarry_is_spotted_and_up_in_sight_first_then_the_nearest() -> void:
	assert_eq(Leads.quarry(memory, FROM), 0, "nobody")
	_see(FAR, FROM + Vector3(10.0, 0.0, 0.0), settings.spotted_awareness)
	_see(NEAR, FROM + Vector3(4.0, 0.0, 0.0), settings.spotted_awareness)
	_see(DOWNED, FROM + Vector3(1.0, 0.0, 0.0), settings.spotted_awareness, DOWN)
	_see(SUSPECT, FROM + Vector3(0.5, 0.0, 0.0), settings.suspicious_awareness)
	assert_eq(Leads.quarry(memory, FROM), NEAR, "the nearest up and spotted")
	memory.missed_all_but([FAR] as Array[int], 0.1, NOW + 0.1)
	assert_eq(Leads.quarry(memory, FROM), FAR, "one in sight before one out of it")


func test_it_looks_into_a_fresh_percept_first_then_the_strongest_newer_suspicion() -> void:
	var heard: Percept = Percept.new(Percept.Kind.PRESENCE, FROM, NOW, 0.4)
	assert_null(Leads.lead([] as Array[Percept], memory, -INF), "nothing")
	_see(SUSPECT, FROM + Vector3(3.0, 0.0, 0.0), settings.suspicious_awareness)
	_see(FAR, FROM + Vector3(6.0, 0.0, 0.0), settings.suspicious_awareness + 0.1)
	_see(NEAR, FROM + Vector3(1.0, 0.0, 0.0), settings.spotted_awareness)
	_see(DOWNED, FROM + Vector3(2.0, 0.0, 0.0), settings.suspicious_awareness * 0.5)
	assert_eq(Leads.lead([heard] as Array[Percept], memory, -INF), heard, "a fresh percept first")
	var lead: Percept = Leads.lead([] as Array[Percept], memory, NOW - 1.0)
	assert_eq(lead.kind, Percept.Kind.PRESENCE)
	assert_eq(lead.position, FROM + Vector3(6.0, 0.0, 0.0), "the most aware, not the spotted")
	assert_almost_eq(lead.certainty, settings.suspicious_awareness + 0.1, EXACT)
	assert_null(Leads.lead([] as Array[Percept], memory, NOW), "none seen since")


func test_a_body_seen_down_is_nothing_to_look_into() -> void:
	var strong: float = settings.spotted_awareness - 0.01
	_see(DOWNED, FROM + Vector3(2.0, 0.0, 0.0), strong, DOWN)
	assert_null(Leads.lead([] as Array[Percept], memory, NOW - 1.0), "a downed body: no lead")
	_see(SUSPECT, FROM + Vector3(3.0, 0.0, 0.0), settings.suspicious_awareness)
	var lead: Percept = Leads.lead([] as Array[Percept], memory, NOW - 1.0)
	assert_not_null(lead, "one seen up is")
	if lead != null:
		assert_eq(lead.position, FROM + Vector3(3.0, 0.0, 0.0), "though less aware of it")


func test_the_leash_stops_a_point_at_its_edge_on_the_way_there() -> void:
	var home: Vector3 = Vector3(5.0, 1.0, 5.0)
	var inside: Vector3 = home + Vector3(3.0, 2.0, -4.0)
	assert_eq(Leads.leashed(inside, home, 6.0), inside, "inside: as it is")
	var beyond: Vector3 = home + Vector3(30.0, 2.0, -40.0)
	var held: Vector3 = Leads.leashed(beyond, home, 6.0)
	assert_almost_eq(Vector2(held.x - home.x, held.z - home.z).length(), 6.0, EXACT, "at the edge")
	assert_almost_eq(held.x - home.x, 3.6, EXACT, "on the way there")
	assert_almost_eq(held.z - home.z, -4.8, EXACT)
	assert_eq(held.y, beyond.y, "its height kept")


func test_the_rake_is_picked_in_its_range_and_the_lunge_otherwise_in_reach() -> void:
	var archetype: MonsterArchetype = MonsterFixtures.ashmaw()
	var capsule: float = archetype.victim_capsule_radius
	var lunge: MonsterAttack = archetype.attacks[MonsterFixtures.LUNGE]
	var rake: MonsterAttack = archetype.attacks[MonsterFixtures.RAKE]
	assert_eq(AttackReach.pick(archetype, capsule + rake.min_range), MonsterFixtures.RAKE)
	assert_eq(AttackReach.pick(archetype, capsule + rake.max_range), MonsterFixtures.RAKE)
	var between: float = capsule + (rake.max_range + lunge.min_range) * 0.5
	assert_eq(AttackReach.pick(archetype, between), MonsterFixtures.LUNGE, "between: the lunge")
	assert_eq(AttackReach.pick(archetype, capsule + lunge.min_range), MonsterFixtures.LUNGE)
	assert_eq(AttackReach.pick(archetype, capsule + lunge.max_range), MonsterFixtures.LUNGE)
	assert_eq(AttackReach.pick(archetype, capsule + lunge.max_range + 0.01), -1, "out of reach")
	# Its way to the close-in goal counts as done within arrive_distance of
	# it: coming in, it stops in the middle of the lunge's range, and an
	# attack reaches wherever it stops.
	var close_in: float = AttackReach.close_in_distance(archetype)
	var stops: float = archetype.arrive_distance
	var middle: float = capsule + (lunge.min_range + lunge.max_range) * 0.5
	assert_almost_eq(close_in + stops, middle, EXACT, "coming in, it stops mid-range")
	assert_eq(AttackReach.pick(archetype, close_in + stops), MonsterFixtures.LUNGE, "to lunge")
	assert_gte(AttackReach.pick(archetype, close_in), 0, "on the goal, an attack reaches")
	assert_gte(AttackReach.pick(archetype, close_in - stops), 0, "and as far in as it may stop")
	# Where both ranges hold, the closer-reaching rake, wherever it is listed.
	lunge.min_range = 0.0
	var close: float = capsule + rake.max_range * 0.5
	assert_eq(AttackReach.pick(archetype, close), MonsterFixtures.RAKE, "close in: the rake")
	var short: float = (lunge.min_range + lunge.max_range) * 0.5 - stops + capsule
	assert_almost_eq(AttackReach.close_in_distance(archetype), short, EXACT, "it closes in")


func test_a_quarry_is_in_front_within_the_angle_either_way() -> void:
	var facing: float = 0.7
	var ahead: Vector3 = MonsterMotor.forward_of(facing) * 3.0
	assert_true(AttackReach.in_front(facing, ahead, 30.0))
	assert_true(AttackReach.in_front(facing, ahead.rotated(Vector3.UP, deg_to_rad(29.0)), 30.0))
	assert_true(AttackReach.in_front(facing, ahead.rotated(Vector3.UP, deg_to_rad(-29.0)), 30.0))
	assert_false(AttackReach.in_front(facing, ahead.rotated(Vector3.UP, deg_to_rad(31.0)), 30.0))
	assert_false(AttackReach.in_front(facing, -ahead, 30.0), "behind")
	assert_true(AttackReach.in_front(facing, ahead + Vector3.UP * 5.0, 30.0), "across the ground")
