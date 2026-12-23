class_name HaulerBody
extends RefCounted
## Makes the fetcher of the drag try-out: the game's own animal, with a
## longer held breath, a softer spring, a pose for hauling and one for
## sitting, and nobody's mind but Hauler's. The shared resources it starts
## from are copied, so nothing else changes.

const FETCHER: String = "res://src/enemies/fetcher.tscn"
const LUNGE: int = 0
## Its network id: clear of the ids EnemySync gives out.
const TARGET_ID: int = 1 << 41
## How far its throat sits up and back from an Ashmaw's, m.
const THROAT_TUCK: Vector3 = Vector3(0.0, 0.09, 0.05)
## From the head's centre to where its teeth meet, in the head's space, m.
const JAWS: Vector3 = Vector3(0.0, -0.05, -0.17)


## Not yet in the tree. `take_sound` is heard as its jaws close.
static func make(settings: HaulSettings, take_sound: SoundSet, sigh: SoundSet) -> Monster:
	var monster: Monster = (load(FETCHER) as PackedScene).instantiate()
	var brain: Node = monster.get_node(^"Brain")
	monster.remove_child(brain)
	brain.free()
	monster.prepare(TARGET_ID, MonsterKinds.FETCHER, -1, false, Combat.enemies)
	var archetype: MonsterArchetype = monster.archetype.duplicate()
	archetype.max_head_yaw = settings.max_head_yaw
	archetype.lie_down_seconds = settings.sit_seconds
	archetype.settle_sound = sigh
	archetype.sounds = archetype.sounds.duplicate()
	archetype.pose = _pose(archetype.pose, settings)
	var attacks: Array[MonsterAttack] = [_spring(archetype.get_attack(LUNGE), settings, take_sound)]
	archetype.attacks = attacks
	monster.archetype = archetype
	var figure: MonsterFigure = monster.get_node(^"Figure") as MonsterFigure
	var look: MonsterFigureSettings = figure.settings.duplicate()
	look.trot_stride = settings.haul_stride
	look.bob_trot = settings.haul_bob
	look.lying_fore_reach = 0.02
	look.lying_hind_reach = settings.sit_hind_reach
	# A low, reaching spring, not a pounce.
	look.leap_height = 0.1
	figure.settings = look
	figure.expression = HaulExpression.new(settings)
	return monster


## Where its teeth meet, from its root, with its head hanging as it does when
## it hauls, turned `head_yaw` (radians, positive to the left).
static func jaws(archetype: MonsterArchetype, settings: HaulSettings, head_yaw: float) -> Vector3:
	var pivot: Vector3 = archetype.head_pivot
	var turn: Basis = Basis(Vector3.UP, head_yaw)
	var head: Vector3 = archetype.pose.head_centre + Vector3.DOWN * settings.haul_head_drop
	var nose_down: Basis = Basis(Vector3.RIGHT, deg_to_rad(settings.haul_head_pitch))
	return pivot + turn * (head - pivot + nose_down * JAWS)


## It has you beside it: from here on its howl is kept down, as one made an
## arm's length from somebody's ear.
static func hush_howl(monster: Monster, settings: HaulSettings) -> void:
	var howl: SoundSet = monster.archetype.sounds.howl.duplicate()
	var layers: Array[SoundLayer] = []
	for layer: SoundLayer in howl.layers:
		var quieter: SoundLayer = layer.duplicate()
		quieter.volume_db += settings.near_howl_db
		layers.append(quieter)
	howl.layers = layers
	monster.archetype.sounds.howl = howl


static func _pose(from: MonsterPoseSettings, settings: HaulSettings) -> MonsterPoseSettings:
	var pose: MonsterPoseSettings = from.duplicate()
	# Tucked under the jaw, where it stays with the head as that hangs.
	pose.throat_centre += THROAT_TUCK
	pose.throat_radius = settings.throat_slack
	pose.throat_inflated_radius = settings.throat_radius
	pose.sniff_head_drop = settings.haul_head_drop
	# Lying down, for this one, is sitting.
	pose.yield_chest_drop = 0.0
	pose.yield_head_drop = 0.0
	pose.lying_chest_drop = -settings.sit_chest_rise
	pose.lying_head_drop = -settings.sit_chest_rise
	pose.lying_haunch_drop = settings.sit_haunch_drop
	pose.howl_haunch_drop = settings.sit_haunch_drop
	pose.howl_chest_rise = settings.sit_chest_rise
	return pose


static func _spring(
	from: MonsterAttack, settings: HaulSettings, take_sound: SoundSet
) -> MonsterAttack:
	var spring: MonsterAttack = from.duplicate()
	spring.commit_at = settings.breath_seconds
	spring.windup_seconds = settings.held_until
	spring.inflate_from = 0.05
	spring.contact_at = settings.grip_at
	spring.travel_seconds = settings.spring_seconds
	spring.strike_loudness = 0.4
	spring.contact_sound = take_sound
	return spring
