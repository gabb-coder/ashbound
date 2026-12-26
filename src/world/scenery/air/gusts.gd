class_name Gusts
extends RefCounted
## The wind over the open land: how hard it blows at a moment of the session
## and a place. Pure, so every peer sees and hears the same gust pass, one who
## joins late too, and nothing is sent. What looks like chance is worked out
## from the number of the gust in whole numbers.

const PRIME_A: int = 73856093
const PRIME_B: int = 19349663
const CHANCES: int = 1000
## Gusts are counted from this long before the session began, s, so that the
## first is over even at the far end of the land.
const BEFORE: float = 1200.0
const SUMS: int = 3
## What all gusts before each one brought, SUMS numbers for each: worked out
## once, as far as anyone has asked.
static var _sums: Dictionary[GustSettings, PackedFloat64Array] = {}


## How hard it blows, `lull` to 1, at `now` (s on the session clock) and
## `place` (canonical x and z, m).
static func strength_at(now: float, place: Vector2, by: GustSettings) -> float:
	var there: float = _moment(now, place, by)
	var number: int = floori(there / by.every)
	return by.lull + (1.0 - by.lull) * hardness(number, place, by) * _envelope(
		there - number * by.every, number, by
	)


## How hard it blew on average for the last `seconds`: what hangs heavy
## follows the wind late and goes on after it.
static func mean_over(now: float, seconds: float, place: Vector2, by: GustSettings) -> float:
	if seconds <= 0.0:
		return strength_at(now, place, by)
	return (run_at(now, place, by) - run_at(now - seconds, place, by)) / seconds


## How much wind has gone by since the session began: strength over time, s.
## Never falls; for what the wind turns or carries along.
static func run_at(now: float, place: Vector2, by: GustSettings) -> float:
	var there: float = _moment(now, place, by)
	var number: int = floori(there / by.every)
	var blown: float = _run_in(there - number * by.every, number, by) * hardness(number, place, by)
	return by.lull * there + (1.0 - by.lull) * (blown + _run_before(number, place, by))


## How strong gust `number` is where it is strongest, 0 to 1.
static func peak(number: int, by: GustSettings) -> float:
	return lerpf(by.weakest, 1.0, chance(number, 1))


## The same at `place`: a gust is a streak, not a wall.
static func hardness(number: int, place: Vector2, by: GustSettings) -> float:
	var beside: float = _across(place, by) / by.streak_width + chance(number, 2)
	return peak(number, by) * (1.0 - by.ragged * (0.5 + 0.5 * sin(TAU * beside)))


## A share of 1 that is always the same for the same two numbers.
static func chance(number: int, which: int) -> float:
	var mixed: int = (number * PRIME_A) ^ ((which + 1) * PRIME_B)
	mixed = (mixed ^ (mixed >> 13)) * 1274126177
	return float(posmod(mixed ^ (mixed >> 16), CHANCES)) / CHANCES


## The moment the wind that is here now left the middle of the world, counted
## from BEFORE.
static func _moment(now: float, place: Vector2, by: GustSettings) -> float:
	return BEFORE + now - place.dot(by.toward.normalized()) / by.front_speed


static func _across(place: Vector2, by: GustSettings) -> float:
	return place.dot(by.toward.normalized().orthogonal())


## When gust `number` begins (s into its stretch) and how long it blows.
static func _span(number: int, by: GustSettings) -> Vector2:
	var blow: float = lerpf(by.least_blow, by.most_blow, chance(number, 3))
	var spare: float = maxf(by.every - by.comes_in - by.goes_in - blow, 0.0)
	return Vector2(spare * chance(number, 4), blow)


## Its share of its own strength, `into` its stretch, s.
static func _envelope(into: float, number: int, by: GustSettings) -> float:
	var span: Vector2 = _span(number, by)
	var age: float = into - span.x
	return smoothstep(0.0, by.comes_in, age) * (
		1.0 - smoothstep(0.0, by.goes_in, age - by.comes_in - span.y)
	)


## All of that from the beginning of its stretch until `into`.
static func _run_in(into: float, number: int, by: GustSettings) -> float:
	var span: Vector2 = _span(number, by)
	var age: float = into - span.x
	var falling: float = clampf(age - by.comes_in - span.y, 0.0, by.goes_in)
	return (
		by.comes_in * _smooth_sum(clampf(age / by.comes_in, 0.0, 1.0))
		+ clampf(age - by.comes_in, 0.0, span.y)
		+ falling - by.goes_in * _smooth_sum(falling / by.goes_in)
	)


## The area under smoothstep(0, 1, x) from 0 to `x`.
static func _smooth_sum(x: float) -> float:
	return x * x * x - x * x * x * x * 0.5


## What all the gusts before `number` brought to `place`, since the first.
## How ragged they are is a sine of the place, so a sum of each and two of their waves do for all places.
static func _run_before(number: int, place: Vector2, by: GustSettings) -> float:
	if number <= 0:
		return 0.0
	var sums: PackedFloat64Array = _sums.get_or_add(by, PackedFloat64Array([0.0, 0.0, 0.0]))
	if sums.size() < (number + 1) * SUMS:
		for gust: int in range(sums.size() / SUMS - 1, number):
			var whole: float = peak(gust, by) * _run_in(by.every, gust, by)
			var turn: float = TAU * chance(gust, 2)
			sums.append(sums[gust * SUMS] + whole)
			sums.append(sums[gust * SUMS + 1] + whole * cos(turn))
			sums.append(sums[gust * SUMS + 2] + whole * sin(turn))
		_sums[by] = sums
	var beside: float = TAU * _across(place, by) / by.streak_width
	var waves: float = sin(beside) * sums[number * SUMS + 1] + cos(beside) * sums[number * SUMS + 2]
	return sums[number * SUMS] * (1.0 - by.ragged * 0.5) - by.ragged * 0.5 * waves
