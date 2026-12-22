class_name HudLinkNotice
extends Control
## Tells a client that nothing is coming from the host, so that a world that
## stands still is not taken for a bug. It goes once the host is heard again.

@export var fade_seconds: float = 0.25

var _fade: Tween


func _ready() -> void:
	EventBus.host_silent_changed.connect(_show_notice)
	EventBus.session_ended.connect(_show_notice.bind(false).unbind(1))
	modulate.a = 0.0
	hide()


func _show_notice(shown: bool) -> void:
	if _fade != null:
		_fade.kill()
	if not shown and not visible:
		return
	show()
	_fade = create_tween()
	_fade.tween_property(self, ^"modulate:a", 1.0 if shown else 0.0, fade_seconds)
	if not shown:
		_fade.tween_callback(hide)
