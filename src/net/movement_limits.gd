class_name MovementLimits
extends Resource
## How far what a player's own peer reports of its movement may stray from
## what a body can do before the host stops believing it. The speeds come
## from PlayerMovementSettings, so a change to how players move needs no
## change here. Distances are metres, times seconds, speeds m/s.
##
## Every value leans towards believing: a player who did nothing wrong must
## never be sent back, whatever their connection does, unless it goes dead for
## longer than longest_silence. What that costs is that a cheat of a few tenths
## over the top speed can pass. README.md lists what else can.

@export_group("Reports")
## A report that took longer than this to arrive is of no use any more, s.
@export var oldest_report: float = 1.5
## A report stamped further ahead of the host's clock than this comes from a
## peer whose clock has not settled yet, s.
@export var furthest_ahead: float = 0.5
## Most reports a second taken from one player, and most at once after a
## stalled connection lets go of them. Peers send 20 a second.
@export var reports_per_second: float = 60.0
## Seconds the host's word that a player is down, or somewhere else, may take
## to show in what that player reports. Lost sends are repeated, so it can
## take several.
@export var word_seconds: float = 6.0
## What keeps a player's reports away keeps the host's word from it as well, so
## time in which none came is not counted in that; but no more of it than
## this, or falling silent now and then would be a way never to obey, s.
@export var word_silence_seconds: float = 12.0
## Nothing more is earned in a silence that has lasted this long, s. Longer
## than all but the worst breaks in a connection that outlives them.
@export var longest_silence: float = 5.0

@export_group("Speed")
## How much faster than the fastest body a player may seem to move.
@export var speed_margin: float = 1.15
## Distance across the ground that is never held against a player, m: uneven
## arrival, and the moment it takes to shed a slide's or a fall's speed.
@export var distance_slack: float = 1.5
## Distance across the ground allowed for each metre of height lost. Ground
## steep enough to make a sliding body faster than a running one falls away
## by 1 m in no more than this many.
@export var distance_per_drop: float = 1.6
## Fastest anything but a monster carries a body across the ground, m/s: a
## little over the slide off a wall as steep as a body can slide on.
@export var fastest_drop: float = 12.0
## Height that is never held against a player, m: a jump, or the start of a
## vault.
@export var climb_slack: float = 2.0
## By how much more the slack reaches when time is counted by when reports
## arrive instead of by their stamps, s of movement.
@export var arrival_slack_seconds: float = 0.15
## More than this beyond what is allowed is a jump to another place, m.
@export var teleport_distance: float = 10.0

@export_group("Height")
## A body in the air may be this far above the arc of a jump, m.
@export var air_slack: float = 1.5
## Feet this near something are taken to stand on it, m.
@export var support_reach: float = 0.4
## How fast a body can close on the ground or leave it, m/s: it may have
## touched down and jumped again between two reports.
@export var touchdown_speed: float = 5.0
## How far over the ground a jump can take a body, m: many times its own
## height where the ground falls away under it.
@export var highest_hop: float = 4.5
## A player may be taken to have touched down without being seen to for this
## long after it last was, s, and this often in a row however long that takes.
@export var unseen_seconds: float = 4.0
@export var unseen_touchdowns: int = 2
## Feet further under the ground than this went through it, m.
@export var deepest: float = 0.6

@export_group("Monsters")
## Monsters this near where a player is reported may be shoving it along or
## holding it up, m. Players see them a moment in the past, so further than
## a monster's own length.
@export var monster_reach: float = 5.0
## How high the back of the tallest monster is over its feet, m.
@export var monster_back: float = 1.2
## How much faster still a player may go for being shoved or carried, m/s: a
## little over the fastest monster's run.
@export var monster_speed: float = 7.0

@export_group("Down")
## Seconds a body that goes down has to come to rest before it may only crawl.
@export var settle_seconds: float = 2.0

@export_group("Sending Back")
## How long nothing a player reports has been believed before the host sends
## them back to where it last believed them to be, s.
@export var patience: float = 0.5
## Least time between sending the same player back twice, s: the reports
## already on their way are not a new offence.
@export var send_back_interval: float = 1.5


## Fastest a player may move across the ground, m/s.
func run_speed(movement: PlayerMovementSettings) -> float:
	return movement.get_top_ground_speed(movement.sprint_speed) * speed_margin


## Fastest a player with a lid in their hands may move across the ground, m/s.
func carry_speed(movement: PlayerMovementSettings) -> float:
	return movement.get_top_ground_speed(movement.carry_speed) * speed_margin


## Fastest a downed player may move across the ground, m/s.
func crawl_speed(movement: PlayerMovementSettings) -> float:
	return movement.get_top_ground_speed(movement.crawl_speed) * speed_margin


## Fastest a player may go on gaining height, m/s: a vault's climb, which is
## faster than running up the steepest ground.
func climb_speed(movement: PlayerMovementSettings) -> float:
	return movement.vault_rise_speed * speed_margin
