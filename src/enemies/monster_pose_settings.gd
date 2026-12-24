class_name MonsterPoseSettings
extends Resource
## Where a monster's hitboxes sit at rest and how far each state moves them.
## Positions are metres in the root's own space, with the root on the ground
## and forward = −Z; times are seconds into the state. MonsterPose reads
## these; the attack-specific moves live on each MonsterAttack.

@export_group("Rest")
## The throat sac under the jaw: the weak point, m.
@export var throat_centre: Vector3 = Vector3(0.0, 0.70, -0.88)
## The armoured skull, m.
@export var head_centre: Vector3 = Vector3(0.0, 0.95, -1.05)
## The chest and shoulders, m.
@export var chest_centre: Vector3 = Vector3(0.0, 0.78, -0.40)
## The belly, m. It rides the spine between the chest and the haunches, so it
## sinks by a share of each, set by where it sits between them.
@export var belly_centre: Vector3 = Vector3(0.0, 0.66, 0.15)
## The haunches, m.
@export var haunch_centre: Vector3 = Vector3(0.0, 0.66, 0.60)
## The throat sac's radius at rest, m.
@export var throat_radius: float = 0.16
## The head's radius, m.
@export var head_radius: float = 0.22
## The chest's radius, m.
@export var chest_radius: float = 0.40
## The belly's radius, m.
@export var belly_radius: float = 0.32
## The haunches' radius, m.
@export var haunch_radius: float = 0.34
## The throat sac's radius fully swollen at an attack's commit, m.
@export var throat_inflated_radius: float = 0.24

@export_group("On a hill")
## The body lies along the ground (MonsterSlope) between this far ahead of
## the root and this far behind it, about where its paws stand, m.
@export var slope_fore: float = 0.45
@export var slope_hind: float = 0.6
## Across the hill it goes by the ground this far to each side, m, and leans
## this share of the way over with it, 0 to 1: its legs take up the rest, to
## keep its weight over its paws.
@export var slope_side: float = 0.35
@export_range(0.0, 1.0) var slope_side_share: float = 0.5
## It leans no further than this, degrees: only cliffs are steeper.
@export var slope_most: float = 40.0
## Standing on something this far above the land it starts to stand level,
## and from this far it does, m.
@export var slope_leaves_from: float = 0.2
@export var slope_leaves_by: float = 0.5

@export_group("Held poses")
## The sniff, the notice, the howl and the heavy stagger ease in over this
## at the state's start, and those with a set length ease out over it before
## their end, s, so the hitboxes glide rather than jump.
@export var hold_ease_seconds: float = 0.15

@export_group("Roam")
## How far the head drops in a sniff pause, m.
@export var sniff_head_drop: float = 0.08

@export_group("Investigate")
## How far the head comes up while the monster first notices something, m.
@export var notice_head_rise: float = 0.08

@export_group("Howl")
## The haunches sink as the monster sits back to howl, m.
@export var howl_haunch_drop: float = 0.10
## The chest lifts, m.
@export var howl_chest_rise: float = 0.05
## The head goes up, m.
@export var howl_head_rise: float = 0.25
## And back towards the shoulders, m.
@export var howl_head_back: float = 0.20
## The throat sac's mean radius while it howls, m.
@export var howl_throat_radius: float = 0.22
## How far the sac's radius swings either side of that, m.
@export var howl_throat_pulse: float = 0.02
## How fast the sac pulses, Hz. A sine of the time into the howl, so every
## peer poses it the same.
@export var howl_pulse_rate: float = 6.0

@export_group("Stagger")
## How far a light stagger knocks the head along the hit, m.
@export var light_head_push: float = 0.10
## How long the knock takes to reach that, s; the head comes back over the
## rest of the stagger.
@export var light_push_seconds: float = 0.15
## How far a heavy stagger drops the chest, m.
@export var heavy_chest_drop: float = 0.25
## How far it drops the head, m.
@export var heavy_head_drop: float = 0.20

@export_group("Giving up")
## Walking home beaten it carries its head and chest this much lower, m, and
## sinks to that over this long, s.
@export var yield_head_drop: float = 0.34
@export var yield_chest_drop: float = 0.08
@export var yield_ease_seconds: float = 0.6
## Lying down, how far below standing its head, chest and haunches rest, m.
@export var lying_head_drop: float = 0.66
@export var lying_chest_drop: float = 0.4
@export var lying_haunch_drop: float = 0.33


## Hitbox centres at rest, in MonsterPose's order: Throat, Head, Chest,
## Belly, Haunch, m.
func rest_centres() -> PackedVector3Array:
	return PackedVector3Array(
		[throat_centre, head_centre, chest_centre, belly_centre, haunch_centre]
	)


## Hitbox radii at rest, in the same order, m.
func rest_radii() -> PackedFloat32Array:
	return PackedFloat32Array(
		[throat_radius, head_radius, chest_radius, belly_radius, haunch_radius]
	)


## How much of the chest's drop the belly takes (the rest is the haunches'),
## from where it sits between them along the body, 0 to 1.
func belly_chest_share() -> float:
	var span: float = haunch_centre.z - chest_centre.z
	if is_zero_approx(span):
		# Chest and haunches level along the body: half of each.
		return 0.5
	return clampf((haunch_centre.z - belly_centre.z) / span, 0.0, 1.0)
