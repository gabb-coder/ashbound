class_name LinePrint
extends RefCounted
## A line coming out of the printer, letter by letter. Pure: how far it has
## got depends only on the time since it began.

var text: String = ""
var letters_per_second: float = 0.0
## The printer ticks once for so many letters.
var letters_per_tick: int = 1


func _init(line_text: String, speed: float, tick_letters: int) -> void:
	text = line_text
	letters_per_second = speed
	letters_per_tick = maxi(tick_letters, 1)


## Letters out `age` seconds after it began.
func letters_at(age: float) -> int:
	return clampi(floori(age * letters_per_second), 0, text.length())


func is_done_at(age: float) -> bool:
	return letters_at(age) == text.length()


## Whether the printer ticks as it goes from `before` letters out to `now`:
## once however far that is, and not where it only moved over a gap.
func ticks_between(before: int, now: int) -> bool:
	if ceili(float(now) / letters_per_tick) <= ceili(float(before) / letters_per_tick):
		return false
	return not text.substr(before, now - before).strip_edges().is_empty()
