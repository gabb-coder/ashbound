class_name FoleySettings
extends Resource
## How loud a body is as it moves, and the sounds of it that do not depend
## on what is underfoot. Loudness is 0 to 1 throughout.

@export_group("Footfalls")
## Loudness of a footfall at walking pace.
@export_range(0.0, 1.0) var walk_loudness: float = 0.5
## Loudness of a footfall at a full sprint.
@export_range(0.0, 1.0) var sprint_loudness: float = 1.0
## Share of that loudness left when fully crouched.
@export_range(0.0, 1.0) var crouch_scale: float = 0.45
## How far below the feet to look for what is underfoot, m.
@export var ground_reach: float = 0.6

@export_group("Leaving and meeting the ground")
## Loudness of pushing off into a jump.
@export_range(0.0, 1.0) var jump_loudness: float = 0.6
## Upward speed leaving the ground from which it counts as a jump and not a
## step off an edge, m/s.
@export var jump_min_speed: float = 1.0
## The body coming down, on top of the footfall itself.
@export var land: SoundSet
## Meeting the ground slower than this is not heard as a landing, m/s: the
## foot coming down off a 5 cm lip, or a body settling where it was put.
@export var quiet_landing_speed: float = 1.0
## Landing speed at or below which a landing is at its quietest, m/s.
@export var soft_landing_speed: float = 2.0
## Loudness of that quietest landing.
@export_range(0.0, 1.0) var soft_landing_loudness: float = 0.35
## Landing speed from which a landing is at full loudness, m/s.
@export var hard_landing_speed: float = 7.0

@export_group("Slide")
## The body scraping along the ground as a slide starts.
@export var slide: SoundSet
## Speed from which a slide starts at full loudness, m/s.
@export var slide_full_speed: float = 7.0

@export_group("Gear")
## Clothing and kit shifting as the body changes what it is doing.
@export var gear_shift: SoundSet
## Loudness of dropping into or rising from a crouch.
@export_range(0.0, 1.0) var crouch_shift: float = 0.5
## Loudness of breaking into or out of a sprint.
@export_range(0.0, 1.0) var sprint_shift: float = 0.3
## Loudness of going up and over a ledge.
@export_range(0.0, 1.0) var vault_shift: float = 1.0
## Loudness of bringing the weapon up to the eye or back down.
@export_range(0.0, 1.0) var aim_shift: float = 0.35
