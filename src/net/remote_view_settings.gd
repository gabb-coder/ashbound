class_name RemoteViewSettings
extends Resource
## Tuning for how clients see host-driven movers (monsters, test rails): how
## often the host sends them, how far in the past a client draws them, and
## how often a client tells the host how old the poses its rounds meet are.
## Times are seconds, distances metres.

@export_group("Stream")
## How often the host sends mover snapshots, Hz. The physics rate should be a
## whole multiple of it.
@export var send_rate_hz: float = 20.0
## Most movers packed into one snapshot packet. 24 keeps a packet near 730 B,
## under the 1392 B ENet MTU.
@export var movers_per_packet: int = 24

@export_group("View delay")
## How long each snapshot's lateness (arrival minus send stamp) is remembered
## when picking the view delay, s.
@export var lateness_window_seconds: float = 2.0
## Lateness below this is treated as a bad reading and ignored, s. Negative
## readings are allowed down to it because clock sync is never exact.
@export var lateness_floor: float = -0.5
## Lateness above this is treated as a bad reading and ignored, s.
@export var lateness_ceiling: float = 2.0
## Added to the worst lateness and one send interval to make the view delay,
## s: covers frame and tick rounding.
@export var view_margin_seconds: float = 0.02
## The view delay never goes below this, s.
@export var min_view_delay: float = 0.06
## The view delay never goes above this, s. Past it, movers are carried on
## briefly from their last snapshot instead.
@export var max_view_delay: float = 0.35
## Fastest the view delay grows when snapshots get later, seconds of delay
## per second. 0.25 plays movers back at 75% speed for a moment instead of
## freezing them.
@export var slew_up: float = 0.25
## Fastest the view delay shrinks when snapshots get earlier, seconds of
## delay per second. 0.02 is a 2% speed-up, too little to see.
@export var slew_down: float = 0.02
## Snapshots needed before the view delay is trusted and starts to slew
## instead of jumping to its target, count.
@export var seed_samples: int = 3

@export_group("Pose age report")
## A client reports a new pose age to the host once it has changed by at
## least this much, s.
@export var report_min_change: float = 0.005
## Least time between two pose age reports, s.
@export var report_min_interval: float = 0.1
## Most time between two pose age reports once the view delay is trusted, s.
@export var report_max_interval: float = 0.25

@export_group("Replicas")
## How long past the newest snapshot a replica keeps moving at its last
## speed, s.
@export var max_extrapolation: float = 0.1
## A mover snapshot further than this from the one before it is a jump, drawn
## as a cut rather than a slide, m. 4 m between 20 Hz snapshots is 80 m/s,
## beyond any body.
@export var mover_snap_distance: float = 4.0
## The same for other players' replicas, m (used from sub-step 5b).
@export var player_snap_distance: float = 5.0
## How long another player's own updates may disagree with the host about
## whether it is down before the host's word is drawn anyway, s. The body
## is drawn falling, getting up and respawning when its updates show it,
## which is a moment after the host's word reaches this peer.
@export var player_condition_wait: float = 1.5
