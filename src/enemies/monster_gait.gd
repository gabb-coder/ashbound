class_name MonsterGait
extends RefCounted
## Which of a four-legged body's paws are down, worked out from the ground
## it has covered: a walk sets them down one at a time, a trot in diagonal
## pairs, a gallop hind pair then front pair with a moment in the air. The
## phase comes from distance, never from a clock, so paws do not skate and a
## body that stops, stops stepping.
##
## Pure: holds no scene references.

## The legs, in the order a walk sets them down.
enum Leg { HIND_LEFT, FORE_LEFT, HIND_RIGHT, FORE_RIGHT }
const LEGS: int = 4

## When each leg comes down, as a share of the stride after the left hind,
## at a walk, a trot and a gallop (a rotary one). A value past 1 is the same
## moment a stride later: each leg reaches its next gait by the short way
## round.
const WALK: Array[float] = [0.0, 0.25, 0.5, 0.75]
const TROT: Array[float] = [0.0, 0.5, 0.5, 1.0]
const GALLOP: Array[float] = [0.0, 0.5, 0.1, 1.4]

## How far through the stride it is, 0 to 1, by the left hind paw: 0 as it
## lands.
var phase: float = 0.0
## The gait it is in: 0 a walk, 1 a trot, 2 a gallop, and between while it
## changes.
var level: float = 0.0
## Whole strides it has finished.
var strides: int = 0

## The foreleg it goes lame on, and how lame it is, 0 to 1: that paw spends
## less of the stride on the ground (limp_shorten), and the other fore paw
## comes down sooner to relieve it (limp_hurry).
var lame: int = Leg.FORE_LEFT
var limp: float = 0.0

var _settings: MonsterFigureSettings


func _init(settings: MonsterFigureSettings) -> void:
	_settings = settings


## Advances by `distance` metres of ground covered at `speed` m/s over
## `delta` s. Returns how much of a stride that was.
func advance(distance: float, speed: float, delta: float) -> float:
	var wanted: float = float(_settings.gait_for(speed))
	level = lerpf(level, wanted, 1.0 - exp(-_settings.gait_change_rate * delta))
	var share: float = maxf(distance, 0.0) / maxf(_settings.stride_at(level), 0.01)
	phase += share
	while phase >= 1.0:
		phase -= 1.0
		strides += 1
	return share


## How far `leg` (a Leg) is through its own cycle, 0 to 1: down from 0 to
## duty(), in the air from there to 1.
func leg_phase(leg: int) -> float:
	var offset: float = MonsterFigureSettings.by_gait(level, WALK[leg], TROT[leg], GALLOP[leg])
	if leg == sound_leg():
		offset -= _settings.limp_hurry * limp
	return fposmod(phase - offset, 1.0)


## Share of its cycle each paw is down.
func duty() -> float:
	return _settings.duty_at(level)


## Whether `leg` should be on the ground.
func is_down(leg: int) -> bool:
	var share: float = duty()
	if leg == lame:
		share *= 1.0 - _settings.limp_shorten * limp
	return leg_phase(leg) < share


## The foreleg it is not lame on.
func sound_leg() -> int:
	return Leg.FORE_RIGHT if lame == Leg.FORE_LEFT else Leg.FORE_LEFT


## Which foreleg has its weight now, for the nod of a lame walk: from 1, all
## on the lame one, to -1, all on the sound one; 0 when it is not lame.
func favour() -> float:
	return limp * cos((leg_phase(lame) - 0.5 * duty() * (1.0 - _settings.limp_shorten)) * TAU)


## How much of a gallop it is in, 0 to 1.
func gallop_share() -> float:
	return clampf(level - 1.0, 0.0, 1.0)


## The body's rise and fall now, m: twice a stride at a walk and a trot,
## once at a gallop.
func bob() -> float:
	var trot: float = _settings.bob_trot * clampf(level, 0.0, 1.0) * (1.0 - gallop_share())
	var gallop: float = _settings.bob_gallop * gallop_share()
	return trot * cos(phase * TAU * 2.0) + gallop * cos((phase - 0.8) * TAU)


## How far the back is bent now, -1 (gathered, hind paws under it) to 1
## (stretched out): only at a gallop.
func flex() -> float:
	return gallop_share() * cos((phase - 0.15) * TAU)
