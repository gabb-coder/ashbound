class_name HostLeftCard
extends Control
## Told to a player whose host has left the story, as the yard is made again
## for them to go on alone: a short dark moment, and a word above the
## crosshair that stays a little longer.

signal over

## How long it stays quite dark, and how long the dark then takes to lift, s.
@export var dark_seconds: float = 1.0
@export var lift_seconds: float = 1.4
@export var fade_in_seconds: float = 0.4
@export var hold_seconds: float = 6.0
@export var fade_out_seconds: float = 0.6

var _age: float = 0.0

@onready var _dark: ColorRect = %Dark
@onready var _notice: Control = %Notice


func _ready() -> void:
	hide()


func _process(delta: float) -> void:
	if visible:
		_show_at(_age + delta)


func play() -> void:
	show()
	_show_at(0.0)


## Whether there is still too much of the dark to see anything through it.
func is_dark() -> bool:
	return visible and _age < dark_seconds + lift_seconds


func _show_at(age: float) -> void:
	_age = age
	_dark.color.a = 1.0 - smoothstep(0.0, lift_seconds, age - dark_seconds)
	_notice.modulate.a = CardFade.level(age, fade_in_seconds, hold_seconds, fade_out_seconds)
	if CardFade.is_over(age, fade_in_seconds, hold_seconds, fade_out_seconds):
		hide()
		over.emit()
