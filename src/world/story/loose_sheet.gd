class_name LooseSheet
extends Node3D
## The sheet on the barn's roof that has lost its lower nails. The wind gets
## under it, lifts it, and lets it fall: it bangs by itself while the crew
## looks at the yard and nobody has rung tin (cue `sheet`), and in gusts once
## the wind gets up (cue `wind`). RoofBang says when, on every peer alike.
##
## This node is its hinge: the sheet lies along +Z, down the slope, and lifts
## about X.

const CALM_CUE: StringName = &"sheet"
const STORM_CUE: StringName = &"wind"
const CALM_STEP: StringName = &"tile_yard"

@export var settings: RoofBangSettings
## Its bang in the wind; while the crew looks on, settings.calm_sound.
@export var bang_sound: SoundSet
## Turned by this node.
@export var sheet: Node3D

## Until when bangs have been heard here, s on the session clock, and the
## moment they were counted from.
var _heard_until: float = -INF
var _counted_from: float = INF


func _process(_delta: float) -> void:
	if not Story.is_active():
		return
	var is_storm: bool = _has_fired(STORM_CUE)
	var started_at: float = _started_at(is_storm)
	var now: float = NetManager.session_time()
	sheet.rotation.x = -angle_at(now, started_at, is_storm, settings)
	if started_at != _counted_from:
		# A guest is told a little later than it began.
		_counted_from = started_at
		_heard_until = -INF
	if is_finite(started_at) and _heard_until < now:
		# After a wait (a peer just come, a hidden window) the past is past.
		var from: float = maxf(_heard_until, now - settings.fresh_seconds)
		for bang: Vector2 in RoofBang.between(from, now, started_at, is_storm, settings):
			var sound: SoundSet = bang_sound if is_storm else settings.calm_sound
			Sounds.make(sound, _sound_position(), bang.y, 0, "the barn's loose sheet")
		_heard_until = now


## How far it is lifted, radians, at `now`.
static func angle_at(
	now: float, started_at: float, is_storm: bool, by: RoofBangSettings
) -> float:
	var ahead: float = by.lift_seconds + by.slam_seconds
	var angle: float = 0.0
	for bang: Vector2 in RoofBang.between(now - by.quiver_seconds, now + ahead, started_at, is_storm, by):
		var age: float = now - bang.x
		if age < 0.0:
			var lifted: float = smoothstep(0.0, 1.0, clampf((age + ahead) / by.lift_seconds, 0.0, 1.0))
			# It falls ever faster.
			var fallen: float = clampf((age + by.slam_seconds) / by.slam_seconds, 0.0, 1.0)
			angle = maxf(angle, by.lift_degrees * bang.y * lifted * (1.0 - fallen * fallen))
		else:
			var left: float = exp(-by.quiver_dying * age)
			angle = maxf(
				angle, by.quiver_degrees * bang.y * left * absf(sin(PI * by.quiver_rate * age))
			)
	return deg_to_rad(angle)


## INF while it has no reason to bang, or this peer's clock is not set.
func _started_at(is_storm: bool) -> float:
	if not (Story.is_host() or NetManager.clock.is_synced()):
		return INF
	if is_storm:
		return Story.state.get_value(StoryCue.moment_key(STORM_CUE), INF)
	var is_wanted: bool = (
		_has_fired(CALM_CUE) and Story.state.flag(StoryState.STEP) == CALM_STEP
		and Story.state.flag(TinRings.TIN) != TinRings.RUNG
	)
	return Story.state.get_value(StoryCue.moment_key(CALM_CUE), INF) if is_wanted else INF


func _has_fired(cue: StringName) -> bool:
	return Story.state.flag(StoryCue.flag_key(cue)) == StoryCue.FIRED


func _sound_position() -> Vector3:
	return WorldOrigin.to_world(global_position)
