class_name BrainCase
extends SightCase
## Shared by the tests of the host's monster brain (offline here):
## SightCase's floor, with the origin moved off the canonical one, carries a
## CSG slab with the same top, which a MonsterPacks bakes into the ground
## its monsters walk. Monsters go straight into that container, each with a
## quick copy of the Ashmaw (shorter notice, search and howl) that a test
## may change before it makes them, and every state each one enters is
## noted with when it started.

## The slab the ground is baked from, m, and the box that is baked.
const SLAB: Vector3 = Vector3(60.0, 1.0, 60.0)
const BOUNDS_HEIGHT: float = 10.0
const BAKE_DELAY: float = 0.05
## A test stops waiting for the ground after this many physics frames.
const BAKE_FRAME_LIMIT: int = 300
## Network ids for monsters made here, clear of SightCase's.
const FIRST_BRAIN_ID: int = 14 << 40
const DEN: int = 0
const DEN_GROUP: StringName = &"brain_case_dens"
## The quick Ashmaw's timings, s, and its search, m.
const NOTICE: float = 0.3
const SEARCH_SECONDS: float = 1.5
const SEARCH_RADIUS: float = 4.0
const SEARCH_POINTS: int = 2
const HOWL_SECONDS: float = 0.6
## A long first pause, so a monster stands where it is put for a while, s.
const LONG_PAUSE: float = 3.0
## A presence sound's hearing radius, m: heard 28 m off in the open.
const SOUND_RADIUS: float = 20.0
## How high over the floor a test's sounds are made, m.
const SOUND_HEIGHT: float = 0.3

var packs: MonsterPacks
## The quick Ashmaw the monsters made from now on get.
var archetype: MonsterArchetype
## Every state each monster entered, by id: [state, param, aux, started_at].
var entered: Dictionary[int, Array] = {}
var _brained: int = 0


func before_each() -> void:
	super.before_each()
	entered = {}
	archetype = MonsterFixtures.ashmaw()
	archetype.notice_seconds = NOTICE
	archetype.howl_seconds = HOWL_SECONDS
	archetype.roam_pause_min = LONG_PAUSE
	archetype.roam_pause_max = LONG_PAUSE
	archetype.perception.search_seconds = SEARCH_SECONDS
	archetype.perception.search_radius = SEARCH_RADIUS
	archetype.perception.search_points = SEARCH_POINTS
	var level: Node3D = Node3D.new()
	_world.add_child(level)
	var slab: CSGBox3D = CSGBox3D.new()
	slab.size = SLAB
	slab.use_collision = true
	slab.collision_layer = PhysicsLayers.WORLD
	slab.position = WorldOrigin.to_local(STAND_AT + Vector3.DOWN * SLAB.y * 0.5)
	level.add_child(slab)
	packs = MonsterPacks.new()
	packs.den_group = DEN_GROUP
	packs.bake_delay_seconds = BAKE_DELAY
	packs.archetype = archetype
	var corner: Vector3 = STAND_AT - Vector3(SLAB.x, BOUNDS_HEIGHT, SLAB.z) * 0.5
	packs.nav_bounds = AABB(corner, Vector3(SLAB.x, BOUNDS_HEIGHT, SLAB.z))
	_world.add_child(packs)
	packs.nav_source = packs.get_path_to(level)


## A monster of the quick Ashmaw at `at` (canonical) facing `yaw`, in den
## `den`, put straight into the container; a replica when `replica`.
func _brainy(
	at: Vector3 = STAND_AT, yaw: float = 0.0, den: int = DEN, replica: bool = false,
	parent: Node = null,
) -> Monster:
	var monster: Monster = MONSTER_SCENE.instantiate()
	monster.archetype = archetype
	_brained += 1
	var id: int = FIRST_BRAIN_ID + _brained
	monster.prepare(id, &"ashmaw", den, replica, Combat.enemies)
	monster.transform = Transform3D(Basis(Vector3.UP, yaw), WorldOrigin.to_local(at))
	entered[id] = []
	monster.state_entered.connect(_note.bind(id))
	(parent if parent != null else packs).add_child(monster)
	return monster


func _brain(monster: Monster) -> MonsterBrain:
	return MonsterBrain.of(monster)


## Waits until the container's ground is baked; returns whether it was.
func _until_baked() -> bool:
	var frames: int = await _frames_until(packs.baker.is_ready, BAKE_FRAME_LIMIT)
	return frames <= BAKE_FRAME_LIMIT


## The states `monster` entered, in order.
func _states_of(monster: Monster) -> Array[int]:
	var states: Array[int] = []
	for entry: Array in entered[monster.get_target_id()]:
		states.append(entry[0])
	return states


## The last time `monster` entered `state`: [state, param, aux, started_at],
## or empty.
func _last(monster: Monster, state: int) -> Array:
	var found: Array = []
	for entry: Array in entered[monster.get_target_id()]:
		if entry[0] == state:
			found = entry
	return found


## Waits until `monster` is in `state`, for at most `seconds`; returns
## whether it got there.
func _until_in(monster: Monster, state: int, seconds: float) -> bool:
	await _frames_until(func() -> bool: return monster.state == state, _ticks(seconds))
	return monster.state == state


## A sound of someone about (a presence), made at `at` (canonical feet).
func _presence(at: Vector3, id: StringName = &"brain_test_step") -> void:
	var sound: SoundSet = SoundFixtures.sound(id)
	sound.hearing_radius = SOUND_RADIUS
	Sounds.make(sound, at + Vector3.UP * SOUND_HEIGHT)


static func _flat(vector: Vector3) -> float:
	return Vector2(vector.x, vector.z).length()


func _note(
	state: int, started_at: float, param: Vector3, aux: int, _late_by: float, id: int
) -> void:
	entered[id].append([state, param, aux, started_at])
