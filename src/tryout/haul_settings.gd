class_name HaulSettings
extends Resource
## How the drag try-out feels: when the fetcher comes in, how it takes hold,
## how it hauls and how the one in the coat lies and swings behind it.
## Distances are metres, speeds m/s, times seconds, angles degrees.

@export_group("Finding")
## It is first seen this far off, coming out of the haze.
@export var first_seen: float = 46.0
## How long it stands there before it howls, and after that before it comes.
@export var watch_seconds: float = 2.5
@export var after_howl_seconds: float = 1.4
## It comes in at this speed, and circles this far out at this one.
@export var come_speed: float = 6.0
@export var ring_radius: float = 9.0
@export var ring_speed: float = 3.2
## It works its way round to the side away from the lamp, and paces there
## this far to either side of it.
@export var pace_angle: float = 32.0
## It circles at least this long before it stops to look at you, and then
## looks this long.
@export var circle_at_least: float = 4.5
@export var stare_seconds: float = 1.1
## Nobody this near the lamp needs fetching.
@export var lamp_radius: float = 17.0
## It keeps this far from hot ground and from the Standing Man.
@export var keep_clear: float = 3.0
## Out here you are told that you are far from the lamp, and here it lets you
## go and the try-out ends: nobody is hauled from further off than that.
@export var far_out: float = 65.0
@export var too_far_out: float = 85.0

@export_group("Standing still")
## Slower than this counts as standing still, and faster than this as
## running.
@export var still_speed: float = 0.4
@export var running_speed: float = 4.6
## Weapon raised further than this counts as aiming, 0 to 1.
@export_range(0.0, 1.0) var aiming_from: float = 0.15
## Standing still this long, not aiming, with no shot fired, lets it take
## you; it may stop to look at you after this much of that.
@export var still_seconds: float = 3.0
@export var stare_after: float = 0.7
## It stays off this long once it has been run from or shot at.
@export var wary_seconds: float = 3.5

@export_group("Coming close")
## It walks up at this speed, slowing over the last stretch to this one,
## and stops this far from you.
@export var close_speed: float = 2.5
@export var last_speed: float = 1.1
@export var last_stretch: float = 3.0
@export var stand_off: float = 2.8
## The breath it draws lasts this long (the length of its recordings), and is
## then held until this moment.
@export var breath_seconds: float = 0.55
@export var held_until: float = 1.45
## Its throat, slack, and swollen: radius.
@export var throat_slack: float = 0.11
@export var throat_radius: float = 0.27
## Its spring lasts this long, and its jaws close this long into it.
@export var spring_seconds: float = 0.52
@export var grip_at: float = 0.29

@export_group("Hauling")
## How fast you are going as you hit the ground, and how quickly the ground
## stops you.
@export var yank_speed: float = 2.9
@export var drag_braking: float = 5.0
## Each heave: how fast, how hard, for how long, and the rest after it.
@export var heave_speed: float = 2.4
@export var heave_acceleration: float = 10.0
@export var heave_seconds: float = 0.36
@export var heave_rest: float = 0.42
@export var heaves: int = 2
## Then it runs with you.
@export var run_speed: float = 4.3
@export var run_acceleration: float = 3.0
## How much its pull rises and falls with each step, share of the speed.
@export_range(0.0, 0.5) var pull_swing: float = 0.16
## Past this share of the way it stops, lets go to look at you, and takes a
## better hold.
@export_range(0.0, 1.0) var regrip_share: float = 0.58
@export var regrip_seconds: float = 3.0
## Over the last stretch it slows to a walk.
@export var arrive_distance: float = 3.5
@export var arrive_speed: float = 1.3
## It hauls you past hot ground at least this far from its middle.
@export var vent_clearance: float = 3.4
## You end up this far from the Standing Man.
@export var lamp_gap: float = 0.75
## You may tear loose once it has had you this long: a jump, a shot or
## setting off at a run.
@export var tear_loose_after: float = 0.8

@export_group("Its body")
## With you in its jaws its head hangs this much lower, m, turned this far.
@export var haul_head_drop: float = 0.42
@export var haul_head_yaw: float = 52.0
@export var haul_head_pitch: float = -14.0
@export var max_head_yaw: float = 78.0
## How far its jaw stays open round the padding.
@export var grip_jaw: float = 11.0
## Ground it covers in a stride at a trot while it hauls: short, labouring
## steps; and how far its back then bobs.
@export var haul_stride: float = 1.25
@export var haul_bob: float = 0.05
## Looking you over, it steps back this far so that you see its face.
@export var look_step_back: float = 0.9
## Sitting, how far its haunches are down and its chest is up, and how far
## its hind paws come forward.
@export var sit_haunch_drop: float = 0.34
@export var sit_chest_rise: float = 0.05
@export var sit_hind_reach: float = 0.3
@export var sit_seconds: float = 0.7
## Where it sits, from your shoulders: down your side, and out from it.
@export var sit_along: float = 1.75
@export var sit_aside: float = 1.55
## and how far it faces across you from the way your feet point: side on to
## you, with its head clear of your legs, degrees.
@export var sit_facing: float = 50.0
## How fast it steps off you sideways before it turns.
@export var step_off_speed: float = 1.1

@export_group("Your body")
## Shoulders to soles, and shoulders to hips.
@export var body_length: float = 1.42
@export var back_length: float = 0.5
## How high the shoulders are standing, held in its jaws, laid down while it
## looks at you, and propped on the Standing Man at the end.
@export var standing_height: float = 1.42
@export var held_height: float = 0.42
@export var laid_height: float = 0.27
@export var propped_height: float = 0.56
## How far the eyes are above the shoulders, standing and lying.
@export var eye_above_standing: float = 0.2
@export var eye_above_lying: float = 0.15
## How long the fall takes, and how quickly the shoulders are raised or
## lowered after it, per second.
@export var fall_seconds: float = 0.46
@export var height_rate: float = 5.0
## How far from the middle of the back its teeth have the coat.
@export var grip_aside: float = 0.2
## How long getting up takes.
@export var rise_seconds: float = 1.1
## How far you can turn your head from your feet, and lift and lower it.
@export var most_look_aside: float = 130.0
@export var most_look_down: float = 40.0

@export_group("What you see and feel")
## The view follows your body round this quickly, per second, but turns no
## faster than this, degrees/s: with all camera motion, and with none.
@export var view_turn_rate: float = 14.0
@export var view_turn_speed: float = 270.0
@export var view_turn_speed_calm: float = 110.0
## How far your head is thrown back as you go down, degrees, and which way it
## then points: along your own legs.
@export var fall_pitch: float = 24.0
@export var lying_pitch: float = -7.0
## The swing of your head with each of its steps: sideways and up, m, and
## roll, degrees.
@export var sway_side: float = 0.022
@export var sway_up: float = 0.014
@export var sway_roll: float = 2.2
## How much quieter its paws skid than an Ashmaw's, since it is beside your ear
## when they do, dB.
@export var near_skid_db: float = -9.0
## Lumps in the ground: how far apart, how high, m, and how much of a full
## shake each gives at a run, 0 to 1.
@export var lump_spacing: float = 1.7
@export var lump_height: float = 0.05
@export_range(0.0, 1.0) var lump_shake: float = 0.42
## The jolt as its jaws close, 0 to 1.
@export_range(0.0, 1.0) var grip_shake: float = 0.95

@export_group("Sitting with you")
## After it lets go: until it howls, until the answer comes from far off,
## until it looks round at you, and until the end card.
@export var howl_after: float = 1.6
## It keeps its muzzle up this long, and howls again this far into it.
@export var howl_held_seconds: float = 2.4
@export var second_howl_after: float = 1.2
## How much quieter it howls next to you than across the field, dB.
@export var near_howl_db: float = -14.0
@export var answer_after: float = 3.4
@export var answer_distance: float = 95.0
@export var look_back_after: float = 5.0
@export var end_after: float = 11.5
## After you shot it, how long until the card that says so.
@export var shot_card_after: float = 4.0


## How far the view turns in `delta` s with `left` still to turn, radians.
## `camera_motion` is the player's setting, 0 to 1.
func view_turn(left: float, camera_motion: float, delta: float) -> float:
	var fastest: float = deg_to_rad(
		lerpf(view_turn_speed_calm, view_turn_speed, camera_motion)
	) * delta
	return clampf(left * (1.0 - exp(-view_turn_rate * delta)), -fastest, fastest)
