class_name LagCompensationSettings
extends Resource
## How the host judges a claim against where the target was when the
## shooter saw it. Times are seconds on the session clock, distances metres.

## Ring entries kept beyond the ones the window needs: one either side, so a
## time at the very edge of the window still has two entries to lerp between.
const SPARE_ENTRIES: int = 2
## Entries a window may fall short by and still round down, so that floating
## point noise (1.15 s × 60 = 69.00000000000001) does not cost a whole entry.
const ROUNDING_SLACK: float = 0.000001

@export_group("Rewind")
## The most a claim may ask the host to look back: `now − r_c`, where `r_c`
## is when the round met the target on the shooter's view, s.
@export var max_rewind_seconds: float = 1.0
## W: the residual timing error a rewound pose is allowed, s. The target is
## also sampled W either side, and half the distance it moved in that time is
## added to the reach (velocity slack).
@export var rewind_window_seconds: float = 0.05
## Added to a hitbox's radius when judging a rewound target, m. The static
## path (targets with no history) keeps HitValidator.AIM_TOLERANCE.
@export var rewound_aim_tolerance: float = 0.25
## How much earlier along the round's path another target's hitbox must be
## truly crossed before a claim is refused as SHIELDED, m.
@export var zone_slack: float = 0.3
## How far across the round's line the shooter's view of a target may have
## stood from its rewound pose when the host judges which of its zones the
## round went into first, m. A claimed zone the round met after a weaker one,
## or missed beside one it went into, still stands if shifting the whole
## pose this far (plus the zone's velocity slack) would have put it first.
## More forgives more pose error, but lets a forged weak-point claim stand
## anywhere within that band of one.
@export var zone_order_tolerance: float = 0.02
## Extra history kept beyond `max_rewind_seconds + rewind_window_seconds`, s.
@export var history_margin_seconds: float = 0.1

@export_group("Pose age")
## Lower clamp on a reported pose age, and the age assumed for a peer that
## has not reported one yet, s.
@export var min_pose_age: float = 0.06
## Upper clamp on a reported pose age, s: the clients' longest view delay
## plus one physics tick.
@export var max_pose_age: float = 0.37
## Pose-age reports kept per peer, entries.
@export var pose_age_reports_kept: int = 16
## The host tick clock re-anchors to the session clock when it has drifted
## further than this from it, s.
@export var stamp_reanchor_seconds: float = 0.02

@export_group("Shields")
## Other movers whose newest position lies within this distance of the
## round's line to the target are checked as shields, m.
@export var shield_search_radius: float = 3.0
## At most this many other movers are checked as shields per claim.
@export var max_shield_candidates: int = 8

@export_group("Player trails")
## How much of each player's reported movement the host keeps, s.
@export var trail_seconds: float = 3.0
## How far past a player's newest reported position a fire time may be and
## still be judged from the trail rather than the latest position, s.
@export var trail_lead_allowance: float = 0.1
## A player's state stamped more than this before the newest in their trail
## means their clock stepped back: they started before the host and sent
## states before their clock synced. The trail starts again from it, s. Well
## above how far out of order states arrive, and short enough that a smaller
## step holds the trail only briefly.
@export var trail_restart_seconds: float = 0.25
## 5c: how long past the moment a victim saw a monster's jaws close (its
## view time: the contact plus its pose age) the host waits for that
## victim's trail to reach it before judging the bite at their newest
## report, s. It covers the report's own trip back: one way on a lagged,
## jittered link (250 + 80 ms) plus a report or two lost at 20 a second.
@export var strike_trail_wait: float = 0.45


## Entries a target's PositionHistory needs when the host records it
## `ticks_per_second` times a second.
func history_capacity(ticks_per_second: int) -> int:
	var seconds: float = max_rewind_seconds + rewind_window_seconds + history_margin_seconds
	return ceili(seconds * ticks_per_second - ROUNDING_SLACK) + SPARE_ENTRIES


## Entries a player's trail needs when their state arrives
## `states_per_second` times a second.
func trail_capacity(states_per_second: float) -> int:
	return ceili(trail_seconds * states_per_second - ROUNDING_SLACK) + SPARE_ENTRIES
