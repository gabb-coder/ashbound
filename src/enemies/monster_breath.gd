class_name MonsterBreath
extends RefCounted
## A monster's breathing: one phase that both the heave of its chest and the
## sound of its breath follow, so they cannot drift apart. It breathes
## faster the harder it has been running, once a stride at a gallop, and
## gets its breath back slowly afterwards.
##
## Pure: holds no scene references.

## How far through a breath it is: in from 0 to 0.5, out from 0.5 to 1.
var phase: float = 0.0
## How out of breath it is, 0 to 1.
var exertion: float = 0.0

var _settings: MonsterFigureSettings


func _init(settings: MonsterFigureSettings) -> void:
	_settings = settings


## Advances by `delta` s with it working at `effort` (0 still, 1 flat out)
## and having covered `stride` of a stride, `gallop` (0 to 1) of the way
## into a gallop. Returns whether it began to breathe out.
func advance(delta: float, effort: float, stride: float, gallop: float) -> bool:
	var rate: float = (
		_settings.exertion_rise_rate if effort > exertion else _settings.exertion_fall_rate
	)
	exertion = lerpf(exertion, clampf(effort, 0.0, 1.0), 1.0 - exp(-rate * delta))
	var paced: float = delta * lerpf(
		_settings.breath_rate_rest, _settings.breath_rate_run, exertion
	)
	var before: float = phase
	phase += lerpf(paced, stride, clampf(gallop, 0.0, 1.0))
	var out: bool = before < 0.5 and phase >= 0.5
	phase = fposmod(phase, 1.0)
	return out


## How full its chest is, 0 to 1.
func fill() -> float:
	return 0.5 - 0.5 * cos(phase * TAU)


## How much bigger than at rest its chest is now, as a share of its size.
func heave() -> float:
	return fill() * lerpf(_settings.chest_heave_rest, _settings.chest_heave_run, exertion)
