class_name DigMotion
extends RefCounted
## How a digging monster moves: strokes of the forepaws in turn, in bursts,
## with pauses to listen between. Worked out from how long it has been
## digging alone, so every peer draws, hears and hits the same.
##
## Pure: holds no scene references.

## Shares of a stroke: the paw is up at the wall by the first, down its foot
## by the second (raking all the way), and back under the body by the end.
const UP_BY: float = 0.4
const DOWN_BY: float = 0.7


## The stroke `t` s into the digging: x its number, counted from 0, and y how
## far through it is, 0 to 1; x is -1 while it listens.
static func stroke_at(settings: DigSettings, t: float) -> Vector2:
	var on: float = t - settings.ease_seconds
	if on < 0.0:
		return Vector2(-1.0, 0.0)
	var cycle: int = floori(on / _cycle(settings))
	var strokes: float = (on - cycle * _cycle(settings)) / settings.stroke_seconds
	if strokes >= settings.burst_strokes:
		return Vector2(-1.0, 0.0)
	return Vector2(cycle * settings.burst_strokes + floorf(strokes), fposmod(strokes, 1.0))


## How many strokes have met the wall by `t` s into the digging.
static func struck_by(settings: DigSettings, t: float) -> int:
	var on: float = t - settings.ease_seconds - UP_BY * settings.stroke_seconds
	if on < 0.0:
		return 0
	var cycle: int = floori(on / _cycle(settings))
	var in_burst: int = floori((on - cycle * _cycle(settings)) / settings.stroke_seconds) + 1
	return cycle * settings.burst_strokes + mini(in_burst, settings.burst_strokes)


## Where a paw `progress` (0 to 1) through its stroke is, as shares of how
## high (x) and how far ahead (y) it goes.
static func paw_at(progress: float) -> Vector2:
	var out: float = smoothstep(0.0, UP_BY, progress)
	var down: float = smoothstep(UP_BY, DOWN_BY, progress)
	var back: float = smoothstep(DOWN_BY, 1.0, progress)
	return Vector2(out * (1.0 - down), out * (1.0 - back))


## How far it is bent to its work, 0 as it listens to 1.
static func bent(settings: DigSettings, t: float) -> float:
	var ease_by: float = maxf(settings.ease_seconds, 0.01)
	if t < ease_by:
		return smoothstep(0.0, ease_by, t)
	var in_cycle: float = fposmod(t - ease_by, _cycle(settings))
	var burst: float = settings.burst_strokes * settings.stroke_seconds
	var up: float = smoothstep(burst, burst + ease_by, in_cycle)
	var down: float = smoothstep(_cycle(settings) - ease_by, _cycle(settings), in_cycle)
	return 1.0 - up + down


## Bends the body to it: fills MonsterPose's `offsets`, `t` s in.
static func pose(offsets: Dictionary, settings: DigSettings, t: float) -> void:
	var into: float = smoothstep(0.0, maxf(settings.ease_seconds, 0.01), t)
	var share: float = lerpf(settings.listening_share * into, 1.0, bent(settings, t))
	offsets[MonsterPose.CHEST_DROP] = settings.chest_drop * share
	offsets[MonsterPose.HEAD_RISE] = -settings.head_drop * share
	offsets[MonsterPose.HEAD_FORWARD] = -settings.head_back * share


## How far it has lifted its head `t` s after it stopped to listen, m: up
## from its work, past where it carries it.
static func lifted(settings: DigSettings, t: float) -> float:
	var up: float = smoothstep(0.0, maxf(settings.ease_seconds, 0.01), t)
	return lerpf(-settings.head_drop, settings.listen_head_rise, up)


## How far to its left it turns its head as it listens, radians: one side,
## then the other, whichever comes first by `odd`.
static func turned(settings: DigSettings, t: float, odd: bool) -> float:
	var swing: float = sin(TAU * t / maxf(settings.listen_sweep_seconds, 0.01))
	return deg_to_rad(settings.listen_sweep) * swing * (-1.0 if odd else 1.0)


static func _cycle(settings: DigSettings) -> float:
	return settings.burst_strokes * settings.stroke_seconds + settings.pause_seconds
