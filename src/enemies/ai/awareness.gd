class_name Awareness
extends RefCounted
## How fast a monster comes to notice a player it can see, from how far off
## the player is, how far from where the head looks, how the player holds
## itself and how fast it moves. Pure: everything comes in as arguments.
##
## The rate is sight_gain × distance × angle × stance × motion, awareness per
## second. For the Ashmaw a standing player walking at 4 m/s in focus at 14 m
## is noticed at 2.5 × 0.61 = 1.52/s and spotted in 0.66 s; a crouched one
## standing still in the periphery at 14 m at 2.5 × 0.61 × 0.35 × 0.6 × 0.5 =
## 0.16/s, suspicious after 2.2 s and spotted after 6.2 s.

## Shortest falloff span, so a near range equal to the full range cannot
## divide by nothing, m.
const MIN_FALLOFF_SPAN: float = 0.001


## Whether a player `distance` m off and `angle_degrees` from where the head
## looks is in view at all: within sight_range and inside the cone, which is
## wider within near_sight_range.
static func in_view(distance: float, angle_degrees: float, settings: PerceptionSettings) -> bool:
	return distance <= settings.sight_range and angle_degrees <= half_angle(distance, settings)


## Half the width of the view cone at `distance` m, degrees.
static func half_angle(distance: float, settings: PerceptionSettings) -> float:
	if distance <= settings.near_sight_range:
		return settings.near_half_angle
	return settings.sight_half_angle


## 1 within near_sight_range, falling linearly to 0 at sight_range.
static func distance_factor(distance: float, settings: PerceptionSettings) -> float:
	if distance <= settings.near_sight_range:
		return 1.0
	var span: float = maxf(settings.sight_range - settings.near_sight_range, MIN_FALLOFF_SPAN)
	return clampf((settings.sight_range - distance) / span, 0.0, 1.0)


## 1 in focus, periphery_factor in the rest of the cone, 0 outside it.
static func angle_factor(
	angle_degrees: float, distance: float, settings: PerceptionSettings
) -> float:
	if angle_degrees > half_angle(distance, settings):
		return 0.0
	if angle_degrees <= settings.focus_half_angle:
		return 1.0
	return settings.periphery_factor


## How the way a player holds itself changes how fast it is noticed: low
## postures less, a sprint more.
static func stance_factor(stance: PlayerStance.Kind, settings: PerceptionSettings) -> float:
	match stance:
		PlayerStance.Kind.CROUCH, PlayerStance.Kind.SLIDE:
			return settings.crouch_factor
		PlayerStance.Kind.DOWNED:
			return settings.downed_factor
		PlayerStance.Kind.SPRINT:
			return settings.sprint_factor
	return 1.0


## still_motion_factor for a player standing still, rising linearly to 1 at
## motion_full_speed (m/s) and staying there.
static func motion_factor(speed: float, settings: PerceptionSettings) -> float:
	var share: float = clampf(speed / maxf(settings.motion_full_speed, MIN_FALLOFF_SPAN), 0.0, 1.0)
	return lerpf(settings.still_motion_factor, 1.0, share)


## Where line of sight to a player in `stance` aims, m above its feet.
static func chest_height(stance: PlayerStance.Kind, settings: PerceptionSettings) -> float:
	match stance:
		PlayerStance.Kind.CROUCH, PlayerStance.Kind.SLIDE:
			return settings.chest_height_crouch
		PlayerStance.Kind.DOWNED:
			return settings.chest_height_downed
	return settings.chest_height_stand


## How fast awareness rises for a player seen `distance` m off,
## `angle_degrees` from where the head looks, in `stance`, moving at `speed`
## m/s, awareness per second. 0 out of view.
static func sight_rate(
	distance: float, angle_degrees: float, stance: PlayerStance.Kind, speed: float,
	settings: PerceptionSettings,
) -> float:
	if not in_view(distance, angle_degrees, settings):
		return 0.0
	return (
		settings.sight_gain
		* distance_factor(distance, settings)
		* angle_factor(angle_degrees, distance, settings)
		* stance_factor(stance, settings)
		* motion_factor(speed, settings)
	)
