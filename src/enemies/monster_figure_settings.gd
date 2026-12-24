class_name MonsterFigureSettings
extends Resource
## How a monster's body looks and carries itself: its gaits, how it bobs,
## leans and breathes, how it goes down, and what it is covered in. Purely
## cosmetic: hitboxes come from MonsterPose alone. Distances are metres,
## speeds m/s, angles degrees, times seconds. The defaults are the Ashmaw's
## (archetypes/ashmaw_figure.tres).

@export_group("Gait")
## Ground covered in one full stride (all four paws once) at a walk, a trot
## and a gallop, m.
@export var walk_stride: float = 1.1
@export var trot_stride: float = 1.6
@export var gallop_stride: float = 2.6
## It breaks into a trot at this speed, and into a gallop at this one, m/s.
@export var trot_from: float = 2.0
@export var gallop_from: float = 4.5
## Share of a stride each paw spends on the ground, by gait. Under half,
## there is a moment with every paw in the air.
@export_range(0.05, 0.95) var walk_duty: float = 0.65
@export_range(0.05, 0.95) var trot_duty: float = 0.5
@export_range(0.05, 0.95) var gallop_duty: float = 0.28
## How quickly it passes from one gait to the next, per second.
@export var gait_change_rate: float = 5.0
## How high a paw swings at a walk and at a gallop, m.
@export var swing_height_walk: float = 0.12
@export var swing_height_gallop: float = 0.22
## Turning on the spot moves the paws as if it walked this far for each
## radian it turned, m.
@export var turn_step_radius: float = 0.7
## A standing body steps a paw back under it from further out than this, m,
## and this is how long that step takes, s.
@export var settle_stray: float = 0.15
@export var settle_seconds: float = 0.18
## A moving body's paw that is left further behind than this steps out of
## turn, m: more than half of any gait's time on the ground covers.
@export var overreach: float = 0.48
## How far a swinging paw folds back at the wrist or hock, degrees.
@export var paw_fold: float = 45.0
## Slower than this it is standing: paws in the air come down, m/s.
@export var standing_speed: float = 0.08
## A drawn step longer than this is a teleport, not a stride, m.
@export var teleport_distance: float = 2.0

@export_group("Body")
## How far the body rises and falls with each stride at a trot and at a
## gallop, m.
@export var bob_trot: float = 0.03
@export var bob_gallop: float = 0.06
## How much of that the head follows: it carries its head steadier than its
## back, 0 to 1.
@export_range(0.0, 1.0) var head_bob_share: float = 0.4
## How far the back bends and straightens at a gallop, degrees.
@export var spine_flex: float = 6.0
## How far it leans into a turn: seconds of its turn rate, and at most, degrees.
@export var lean_per_yaw_rate: float = 0.05
@export var max_lean: float = 8.0
## How far its nose dips or lifts as it brakes or drives off: degrees for
## each m/s², and at most.
@export var pitch_per_acceleration: float = 0.5
@export var max_pitch: float = 4.0
## How far the tail trails behind a turn: seconds of its turn rate, and at
## most, degrees.
@export var tail_lag_seconds: float = 0.18
@export var max_tail_swing: float = 35.0
## How far the tail droops at its root, and again at its tip, degrees.
@export var tail_droop: float = 28.0
@export var tail_tip_droop: float = 14.0
## How fast its speed, lean and tail settle, and how fast a pose cut short
## by a new state gives way to the next, per second (1 - exp(-rate * dt)).
@export var smoothing_rate: float = 18.0
## How it flinches when it is hit.
@export var reaction: HitReactionSettings

@export_group("Head")
## How far the nose points down (negative) or up as it goes about, sniffs,
## searches, notices something, howls and winds up to strike, degrees.
@export var carried_head_pitch: float = -8.0
@export var sniff_head_pitch: float = -45.0
@export var search_head_pitch: float = -22.5
@export var notice_head_pitch: float = 6.0
@export var howl_head_pitch: float = 55.0
@export var windup_head_pitch: float = -2.0
## How far the jaw hangs open: panting at a run, howling, staggering,
## winding up and striking, degrees.
@export var pant_jaw: float = 9.0
@export var howl_jaw: float = 32.0
@export var stagger_jaw: float = 19.0
@export var windup_jaw: float = 14.0
@export var strike_jaw: float = 38.0
## How far back the ears lie at rest and with something in front of it, and
## how far up they stand when it notices something, degrees from flat.
@export var ears_rest: float = 25.0
@export var ears_pinned: float = 5.0
@export var ears_up: float = 65.0
## How far the ears splay out to the sides, degrees.
@export var ear_splay: float = 24.0
## One that goes by its ears holds an ear to the world and not its nose:
## except to howl and to strike, its head is turned this far aside from where
## it attends to, and cocked this far over, degrees. To which side is its own.
@export var head_aside: float = 0.0
@export var head_cock: float = 0.0
## How quickly the head, jaw and ears take up a new pose, per second.
@export var expression_rate: float = 14.0

@export_group("Breath")
## Breaths a second at rest and at a run. At a gallop it breathes once a
## stride.
@export var breath_rate_rest: float = 0.3
@export var breath_rate_run: float = 1.6
## How quickly it gets out of breath, and gets its breath back, per second.
@export var exertion_rise_rate: float = 0.5
@export var exertion_fall_rate: float = 0.2
## How much the chest swells with each breath at rest and out of breath, as
## a share of its size.
@export var chest_heave_rest: float = 0.02
@export var chest_heave_run: float = 0.05

@export_group("Leaping and falling")
## In a lunge the paws reach this far ahead of and behind where they stand,
## and this far off the ground at its middle, m.
@export var leap_reach: float = 0.45
@export var leap_height: float = 0.16
## The leap is this share of the lunge's travel; it brakes on its paws for
## the rest, the forepaws braced up to this far ahead, m, and is heard to
## skid if it lands faster than this, m/s.
@export_range(0.1, 1.0) var leap_share: float = 0.7
@export var skid_reach: float = 0.15
@export var skid_from: float = 1.5
## Legs caught in the air by a stagger come down at this, shares a second.
@export var limb_drop_rate: float = 8.0
## How far a raking paw lifts and draws ahead in the windup, and how far on
## it reaches at the contact, m.
@export var rake_lift: float = 0.36
@export var rake_draw: float = 0.12
@export var rake_reach: float = 0.75
## How far it rolls onto its side as it dies, degrees, and how high its
## spine then lies, m.
@export var fallen_roll: float = 82.0
@export var fallen_height: float = 0.26
## How high a fallen head rests, m.
@export var fallen_head_height: float = 0.15

@export_group("Giving up")
## Beaten and walking home, and lying there: how far its nose points down,
## degrees, and how out of breath it stays, 0 to 1.
@export var yield_head_pitch: float = -30.0
@export var lying_head_pitch: float = -4.0
@export_range(0.0, 1.0) var yield_effort: float = 0.65
@export_range(0.0, 1.0) var lying_effort: float = 0.3
## Its ears hang back, degrees from flat.
@export var yield_ears: float = 8.0
## It is lame on one foreleg: how far its head and shoulders dip as the
## sound one takes its weight and lift as the lame one does, m, how far they
## roll off the lame side, degrees, how much shorter the lame leg's time on
## the ground is, as a share of it, and how much sooner the sound one comes
## down to relieve it, in strides.
@export var limp_nod: float = 0.05
@export var limp_roll: float = 4.0
@export_range(0.0, 0.9) var limp_shorten: float = 0.4
@export_range(0.0, 0.25) var limp_hurry: float = 0.12
## How quickly the limp comes on and goes, per second.
@export var limp_rate: float = 3.0
## Lying down, how far ahead of where they stand its fore and hind paws
## rest, m.
@export var lying_fore_reach: float = 0.34
@export var lying_hind_reach: float = 0.3

@export_group("Drawing")
## It fades out over the margin beyond this far from the camera, m, and past
## that is neither posed nor drawn. By then it is a few pixels tall and has
## lost a third of its contrast to the sandbox's haze.
@export var visibility_range_end: float = 300.0
@export var visibility_fade_margin: float = 40.0
## What its hide, ash plates, throat sac, claws and teeth, and eyes are
## made of.
@export var hide_material: Material
@export var plate_material: Material
@export var throat_material: Material
@export var claw_material: Material
@export var eye_material: Material
## Its eyes are gone under a crust of ash plate.
@export var eyes_crusted: bool = false

## The bodies MonsterFigureBuilder has made in these materials, by the pose
## they rest in: built once each and shared by every monster.
var built: Dictionary[MonsterPoseSettings, ArrayMesh] = {}


## Ground covered in one stride at `level` (MonsterGait's: 0 walk, 1 trot,
## 2 gallop, and between).
func stride_at(level: float) -> float:
	return by_gait(level, walk_stride, trot_stride, gallop_stride)


## Share of a stride a paw is down at `level`.
func duty_at(level: float) -> float:
	return by_gait(level, walk_duty, trot_duty, gallop_duty)


## The gait a body moving at `speed` m/s uses: 0 walk, 1 trot, 2 gallop.
func gait_for(speed: float) -> int:
	if speed >= gallop_from:
		return 2
	return 1 if speed >= trot_from else 0


## A value between those of the three gaits, at `level`.
static func by_gait(level: float, walk: float, trot: float, gallop: float) -> float:
	if level <= 1.0:
		return lerpf(walk, trot, maxf(level, 0.0))
	return lerpf(trot, gallop, minf(level - 1.0, 1.0))
