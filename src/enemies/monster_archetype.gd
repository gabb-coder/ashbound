class_name MonsterArchetype
extends Resource
## Everything that makes one kind of monster what it is: its health and
## poise, how it moves, where it roams, how its pack works together, how it
## dies, where its hitboxes sit and how it attacks. Health is hit points
## (hp), times seconds, distances metres, speeds m/s, accelerations m/s² and
## angles degrees. The defaults are the Ashmaw's (archetypes/ashmaw.tres).
##
## How it senses players is its perception (PerceptionSettings), and what is
## heard of it its sounds (MonsterSounds).

@export_group("Identity")
## Stable name, for logs, spawning and the damage its attacks deal.
@export var id: StringName = &"ashmaw"
## What the kill feed and the HUD call it.
@export var display_name: String = "ASHMAW"
## Health when spawned, hp: 9 body hits or 4 throat hits from the rifle.
@export var max_health: float = 180.0

@export_group("Poise")
## How much punishment it takes before a heavy stagger. Each hit takes
## damage × `zone_poise_scale` of it.
@export var poise: float = 80.0
## Poise starts to come back this long after the last hit, s.
@export var poise_regen_delay: float = 1.0
## How fast it comes back, poise per second.
@export var poise_regen_rate: float = 40.0
## How much poise a hit to each zone takes per point of damage, by zone name.
@export var zone_poise_scale: Dictionary[StringName, float] = {
	&"throat": 2.0, &"head": 1.0, &"body": 0.6,
}
## A hit on this zone during a windup, before its commit, staggers it
## lightly (unless it is immune).
@export var light_stagger_zone: StringName = &"throat"
## How long a light stagger (a throat hit during the windup) lasts, s.
@export var light_stagger_seconds: float = 0.4
## How long a heavy stagger (poise broken) lasts, s.
@export var heavy_stagger_seconds: float = 0.9
## How far a heavy stagger slides the body away from the hit, m.
@export var heavy_stagger_slide: float = 0.4
## No stagger of any kind for this long after one ends, s. Damage still
## lands.
@export var stagger_immunity_seconds: float = 2.0

@export_group("Movement")
## Wandering pace, m/s.
@export var roam_speed: float = 1.4
## Pace between search points, m/s.
@export var search_speed: float = 2.0
## Pace towards a noise that is only someone about, or a packmate's call, m/s.
@export var investigate_speed: float = 3.0
## Pace towards a threatening noise (a shot, an impact), m/s.
@export var threat_speed: float = 4.5
## Creeping pace near its quarry, inside `stalk_radius`, m/s.
@export var stalk_speed: float = 2.5
## Full run, m/s.
@export var run_speed: float = 6.5
## How fast it builds speed, m/s².
@export var acceleration: float = 6.0
## How fast it sheds speed, m/s².
@export var braking: float = 9.0
## How fast the body turns at or below `fast_turn_speed`, degrees per second.
@export var turn_rate_slow: float = 180.0
## How fast the body turns above `fast_turn_speed`, degrees per second.
## Slower: momentum has to be bent round.
@export var turn_rate_fast: float = 110.0
## The speed above which turning slows to `turn_rate_fast`, m/s.
@export var fast_turn_speed: float = 3.0
## The most its travel may point away from where the body faces, degrees.
@export var max_side_slip: float = 35.0
## How fast the body turns while it skids out of a strike, degrees per
## second.
@export var recover_turn_rate: float = 60.0
## How fast the body turns towards its victim during a windup, until the
## commit, degrees per second.
@export var windup_turn_rate: float = 180.0
## Downward pull on the body, m/s². The body applies it; the motor leaves
## vertical speed alone.
@export var gravity: float = 9.81
## A path corner this close is passed over for the next, m.
@export var corner_advance: float = 0.6
## Within this of its goal it counts as arrived, m.
@export var arrive_distance: float = 0.8
## Within this of its goal it starts to slow, m.
@export var slow_down_distance: float = 1.0
## How often a path is worked out afresh, s.
@export var repath_interval: float = 0.5
## A goal that moves further than this asks for a new path at once, m.
@export var repath_goal_move: float = 1.5

@export_group("Territory")
## How far from its den it wanders, m.
@export var roam_radius: float = 15.0
## Shortest pause between wanders, s.
@export var roam_pause_min: float = 2.0
## Longest pause between wanders, s.
@export var roam_pause_max: float = 5.0
## In a pause it casts its head about to listen, so far to either side,
## degrees, in so long from one side to the other and back, s; 0 for not.
@export var pause_sweep: float = 0.0
@export var pause_sweep_seconds: float = 5.0
## Closest it keeps to the pack leader while roaming, m.
@export var follow_leader_min: float = 4.0
## Furthest it lets the pack leader get while roaming, m.
@export var follow_leader_max: float = 6.0
## It never goes further than this from its den, m.
@export var leash_radius: float = 120.0
## Called to a point further than off_map_margin beyond the ground it can walk,
## m, it stands and looks that way for off_map_seconds, then runs home, and for
## off_map_shuns seconds after that heeds nothing more from out there, nor from
## within off_map_doubt m of it: it may have heard wrong. With 0
## off_map_seconds it goes to the edge and searches along it.
@export var off_map_seconds: float = 0.0
@export var off_map_margin: float = 4.0
@export var off_map_shuns: float = 30.0
@export var off_map_doubt: float = 10.0
## When a search further than this from its den has found nothing, m, it runs
## home at threat_speed; nearer, or with 0, it wanders back at roam_speed. And
## nothing nearer than this counts as beyond the ground it can walk.
@export var run_home_beyond: float = 0.0

@export_group("Pack")
## How many to a den.
@export var pack_size: int = 3
## How far from the quarry the pack's slots sit, m.
@export var slot_radius: float = 6.0
## The slots, as angles from where the quarry faces, degrees; positive turns
## left, as Godot's yaw does.
@export var slot_angles: PackedFloat32Array = PackedFloat32Array(
	[0.0, 75.0, -75.0, 180.0, 130.0, -130.0]
)
## A slot is never closer to the quarry than this, m.
@export var min_slot_radius: float = 3.0
## Extra cost of a path that crosses in front of the quarry when slots are
## handed out, m.
@export var front_cross_penalty: float = 4.0
## Slots are handed out again once the quarry has moved this far, m.
@export var reslot_move: float = 1.5
## Or turned this far, degrees.
@export var reslot_turn: float = 30.0
## And never more often than this, s.
@export var reslot_interval: float = 0.5
## Packmates closer than this push apart, m.
@export var separation_distance: float = 2.4
## None walks any nearer to a packmate than this: it goes round, m. (A lunge
## may still carry one closer.)
@export var min_spacing: float = 1.8
## How far ahead it looks, at the speed it and a packmate are closing in on
## each other, to turn aside in time, s.
@export var spacing_lead_seconds: float = 0.3
## How hard they push apart at the closest, m/s².
@export var separation_acceleration: float = 4.0
## Inside this of its quarry a monster stalks rather than runs, m.
@export var stalk_radius: float = 12.0
## At most this many may hold an attack token on one quarry.
@export var max_attackers_per_target: int = 2
## At most this many winding up at once, across the whole pack.
@export var max_windups: int = 2
## Windups on one quarry start at least this far apart, s.
@export var windup_gap: float = 0.6
## Each member waits this long after an attack before another, s.
@export var attack_cooldown: float = 3.0
## A token not used for an attack within this is taken back, s.
@export var token_timeout: float = 3.0
## A token is taken back from a holder further than this from the quarry, m.
@export var token_max_distance: float = 8.0
## The full width of the quarry's view cone; packmates outside it are
## flanking and get tokens first, degrees.
@export var flank_angle: float = 60.0
## How long a howl lasts, s.
@export var howl_seconds: float = 1.1
## A pack howls at most once in this long, s.
@export var howl_cooldown: float = 20.0

@export_group("Giving up")
## A hit that leaves it at or below this share of its health makes it give
## up and go home (YIELD), 0 to 1; 0 for a kind that never does.
@export_range(0.0, 1.0) var yield_health_share: float = 0.0
## The same while there is a single player to face.
@export_range(0.0, 1.0) var yield_health_share_alone: float = 0.0
## How fast it walks home, m/s.
@export var yield_speed: float = 1.1
## How far from its den it lies down, m.
@export var yield_rest_radius: float = 3.0
## How long it takes to lie down, s.
@export var lie_down_seconds: float = 1.6
## How long it takes to get up again when it is roused, s.
@export var get_up_seconds: float = 1.2
## Its body coming to rest on the ground at the end of that.
@export var settle_sound: SoundSet

@export_group("Digging")
## How it digs at a wall that rang (perception's lure_prefixes); null for a
## kind that never does.
@export var dig: DigSettings

@export_group("Alert")
## How long it stands still, head up, when it first notices something
## before it moves, s.
@export var notice_seconds: float = 0.6
## What it sees and hears, how fast it notices and how long it remembers.
@export var perception: PerceptionSettings = PerceptionSettings.new()

@export_group("Death")
## How long the body takes to fold to the ground, s.
@export var collapse_seconds: float = 0.8
## How long the corpse lies before it sinks, s.
@export var corpse_seconds: float = 20.0
## How long the corpse takes to sink away, s.
@export var sink_seconds: float = 3.0
## How far it sinks before it is removed, m.
@export var sink_depth: float = 0.9

@export_group("Strike geometry")
## The radius of a victim's capsule when bites are judged, m. Keep it equal
## to the player's collision capsule.
@export var victim_capsule_radius: float = 0.4
## Only players whose feet are this close are judged against a bite, m.
@export var strike_candidate_radius: float = 8.0
## How high its trunk is over its root, m. A head that something solid parts
## from it has gone through a wall: it neither sees nor bites from there.
@export var trunk_height: float = 0.8
## The point the head and throat turn about, root-local, m.
@export var head_pivot: Vector3 = Vector3(0.0, 0.85, -0.55)
## The furthest the head turns either way from straight ahead, degrees.
@export var max_head_yaw: float = 60.0

@export_group("Hitboxes")
## Where the hitboxes sit at rest and how each state moves them.
@export var pose: MonsterPoseSettings = MonsterPoseSettings.new()

@export_group("Sound")
## What is heard of it, besides its attacks' own sounds.
@export var sounds: MonsterSounds
## A one-shot sound for a state that reaches a peer later than this is
## skipped, s.
@export var late_sound_tolerance: float = 0.25
## The telegraph breaths (inhale, hiss) are skipped if later than this, so
## their cut still lands on the commit, s.
@export var timed_sound_tolerance: float = 0.05
## While searching it huffs once every this many strides.
@export var strides_per_huff_search: int = 6
## Walking home beaten it huffs once every this many strides.
@export var strides_per_huff_yield: int = 5

@export_group("Attacks")
## What it can do to a victim in reach, by index (WINDUP's and STRIKE's aux).
@export var attacks: Array[MonsterAttack] = []
## How long it gathers itself after calling a windup off before its commit
## because its victim is no longer up, s.
@export var called_off_recover_seconds: float = 0.3


## The attack at `index`, or null when there is none.
func get_attack(index: int) -> MonsterAttack:
	if index < 0 or index >= attacks.size():
		return null
	return attacks[index]
