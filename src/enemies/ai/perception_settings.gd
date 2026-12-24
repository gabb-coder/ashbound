class_name PerceptionSettings
extends Resource
## How one kind of monster senses players: how far and how widely it sees,
## how fast it comes to notice what it sees, what it hears and how well it
## places it, what being hit tells it, and how long it remembers. Distances
## are metres, times seconds, angles degrees; factors scale a rate or a
## distance. The defaults are the Ashmaw's (archetypes/ashmaw.tres). How long
## it stands still when it first notices something is the archetype's
## notice_seconds.
##
## Awareness of a player runs from 0 to spotted_awareness. While it sees the
## player it rises at sight_gain × the distance, angle, stance and motion
## factors per second; while it does not, it falls at awareness_decay.

@export_group("Sight")
## Nothing further than this is seen, m.
@export var sight_range: float = 28.0
## Within this everything in view is seen at the full rate, and the view is
## the wider near_half_angle, m. Beyond it the rate falls off linearly to
## nothing at sight_range.
@export var near_sight_range: float = 5.0
## Half the width of the view cone, either side of where the head looks,
## degrees.
@export var sight_half_angle: float = 70.0
## Half the width of the view cone within near_sight_range, degrees.
@export var near_half_angle: float = 110.0
## Within this of where the head looks a player is seen at the full rate,
## degrees. The rest of the cone is the periphery.
@export var focus_half_angle: float = 25.0
## How fast a player in the periphery is noticed, × the focused rate.
@export var periphery_factor: float = 0.35
## How often it looks, Hz. Each monster looks on its own ticks, spread by
## its id, so a pack's sight checks fall on different ticks.
@export var sight_rate_hz: float = 10.0
## How fast awareness rises for a standing, walking player in focus within
## near_sight_range, awareness per second.
@export var sight_gain: float = 2.5
## How fast awareness falls while a player it has not spotted is out of
## sight, awareness per second.
@export var awareness_decay: float = 0.25
## Awareness at which it turns to look into what it half saw.
@export var suspicious_awareness: float = 0.35
## Awareness at which a player is spotted. Awareness stops rising here.
@export var spotted_awareness: float = 1.0
## How fast a crouched (or sliding) player is noticed, × a standing one's.
@export var crouch_factor: float = 0.6
## How fast a downed player is noticed, × a standing one's.
@export var downed_factor: float = 0.3
## How fast a sprinting player is noticed, × a standing one's.
@export var sprint_factor: float = 1.3
## How fast a player standing still is noticed, × a moving one's. The
## factor rises linearly to 1 at motion_full_speed.
@export var still_motion_factor: float = 0.5
## Players moving at this speed or faster are noticed at the full rate, m/s.
@export var motion_full_speed: float = 4.0
## Where on a standing player its line of sight aims: this far above the
## feet, m. When that is hidden it looks for the player's eyes instead.
@export var chest_height_stand: float = 1.1
## The same for a crouched or sliding player, m above the feet.
@export var chest_height_crouch: float = 0.7
## The same for a downed player, m above the feet.
@export var chest_height_downed: float = 0.3

@export_group("Hearing")
## A sound is heard this many times as far as its SoundSet says an enemy
## hears it (SoundSet.hearing_distance), ×.
@export var hearing_scale: float = 1.4
## Through anything solid a sound carries this share of that distance, ×.
@export var occluded_hearing_factor: float = 0.45
## The most rays the noises of one tick may cost, shared by every monster
## one Hearing listens for. More noises than this in a tick: the oldest are
## dropped, rays.
@export var hearing_rays_per_tick: int = 24
## A sound of the same set this close to one a monster has just heard is
## the same sound to it (bursts of fire, a scuffle), m.
@export var coalesce_distance: float = 3.0
## And this soon after it, s.
@export var coalesce_seconds: float = 0.25
## How far off it may place a sound, × the sound's distance from its head.
@export var localization_error_fraction: float = 0.08
## And never closer than this, m: even a near sound is placed only roughly.
@export var localization_error_min: float = 2.0
## How far towards the head a sound's line of sight starts from where it was
## made, so the surface it was made on (a struck wall, the ground under a
## step) does not hide it, m.
@export var noise_ray_offset: float = 0.05
## Sound sets whose id starts with one of these are a threat: gunfire and
## rounds striking.
@export var threat_prefixes: PackedStringArray = PackedStringArray(["rifle_fire", "impact_"])
## Sound sets whose id starts with one of these it cannot leave alone: it
## goes to them before any other sound and any hit, and digs at what gave them
## off (DIG).
@export var lure_prefixes: PackedStringArray = PackedStringArray()
## Of a sound set with exactly one of these ids only the one nearest to it,
## among all that could hear it and are not beaten, takes any notice: it is
## that one's to look into, and the others leave it to it.
@export var lone_ids: PackedStringArray = PackedStringArray()
## Sound sets with exactly these ids are a packmate calling.
@export var call_ids: PackedStringArray = PackedStringArray(["ashmaw_howl"])
## A call made nearer than this to its own head is its own, and it does not
## answer that, m: less than any packmate's head comes to it.
@export var own_call_distance: float = 0.6
## Sound sets whose id starts with one of these are not listened to (the
## pack's own noises), unless they are a call.
@export var ignore_prefixes: PackedStringArray = PackedStringArray(["ashmaw_"])
## How sure it is of where a threatening sound came from, 0 to 1.
@export var threat_certainty: float = 0.8
## How sure it is of where a sound of someone about came from, 0 to 1.
@export var presence_certainty: float = 0.4
## How sure it is of where a packmate's call came from, 0 to 1.
@export var call_certainty: float = 0.6

@export_group("Memory")
## A player it has not seen for this long is forgotten, s.
@export var memory_seconds: float = 12.0
## A spotted player out of sight for this long is lost: it is no longer
## spotted, and its awareness starts to fall, s.
@export var lost_sight_seconds: float = 3.0
## How long it searches around where it last knew something was, s.
@export var search_seconds: float = 10.0
## How far from that point it searches, m.
@export var search_radius: float = 10.0
## How many places it searches there.
@export var search_points: int = 3

@export_group("Being hit")
## A hit points it this far back along the round's path, towards whoever
## fired it, m.
@export var hit_bearing_distance: float = 15.0
## How sure it is of that bearing, 0 to 1.
@export var hit_certainty: float = 0.5
## A player it can see within hit_bearing_cone of that bearing gains this
## much awareness from the hit.
@export var hit_awareness: float = 0.5
## How close to the bearing a player must be for that, degrees.
@export var hit_bearing_cone: float = 20.0
