class_name VeiledEye
extends RefCounted
## Sees to it that nothing of the world is drawn while the player cannot see
## it (ChunkManager.is_covered). The engine draws a frame in full whenever
## something is handed to the graphics card, and a new place is some hundreds
## of such frames: on a slow card nearly all of the wait went into pictures
## behind the darkness.
##
## Once all is there the world is drawn for some frames more before anyone is
## shown it: the sky's light has to follow, and what is drawn for the first
## time may take the card a moment.

var _settings: SceneryViewSettings
var _frames_left: int = 0


func _init(settings: SceneryViewSettings) -> void:
	_settings = settings


## For every frame. `is_covered`: the player sees nothing of the world;
## `is_needed`: something has to be drawn all the same; `is_all_there`: nothing
## is still to be made.
func follow(viewport: Viewport, is_covered: bool, is_needed: bool, is_all_there: bool) -> void:
	if not is_covered:
		_frames_left = 0
	elif not is_all_there:
		_frames_left = _settings.settle_frames
	elif _frames_left > 0:
		_frames_left -= 1
	viewport.disable_3d = is_covered and not is_all_there and not is_needed


## Whether the world has been drawn for as long as it takes to look right.
func has_settled() -> bool:
	return _frames_left == 0
