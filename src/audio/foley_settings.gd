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
## The body scraping along the ground: as a slide starts, and again and again
## for as long as it goes on.
@export var slide: SoundSet
## Speed along the ground from which a scrape is at full loudness, m/s.
@export var slide_full_speed: float = 7.0
## How far a body slides from one scrape to the next, m. A recording lasts 0.6
## s, so the next one comes in before it ends from about 4 m/s up.
@export var slide_scrape_distance: float = 2.5

@export_group("Wedged")
## Cloth and kit scraping along stone as a body that is held fast between
## solids works itself loose (WedgeHold): as it starts, and again and again on
## its way.
@export var wedge_scrape: SoundSet
## Loudness of that scrape: it goes no faster than half a metre in a second.
@export_range(0.0, 1.0) var wedge_scrape_loudness: float = 0.2
## How far the body goes from one scrape to the next, m: at that speed a
## recording lasts for as long.
@export var wedge_scrape_distance: float = 0.3

@export_group("Down on the ground")
## A downed body dragging itself along, once a stride's length.
@export var crawl: SoundSet
## Loudness of that drag.
@export_range(0.0, 1.0) var crawl_loudness: float = 0.35
## A body going down meeting the ground: knees, torso, kit.
@export var fall: SoundSet
## Loudness of that fall.
@export_range(0.0, 1.0) var fall_loudness: float = 1.0
## How far through going down (PlayerStance downed amount, 0 to 1) the body
## meets the ground and the fall is heard. At 0.85 the eye is within about
## 10 cm of where it settles; the sound's own thuds follow over 0.15 s.
@export_range(0.0, 1.0) var downed_contact_share: float = 0.85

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
