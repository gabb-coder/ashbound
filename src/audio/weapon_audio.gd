class_name WeaponAudio
extends Node
## What a weapon sounds like in use: its shots, the click of an empty one,
## and each stage of a reload. Add as a child of a Weapon. It works the same
## for a weapon this peer holds and one another peer's player holds, since
## it only listens to what the weapon shows.

var _weapon: Weapon
var _sounds: WeaponSounds
## Seconds into the reload being shown.
var _reload_elapsed: float = 0.0
## The next reload cue to sound.
var _next_cue: int = 0


func _ready() -> void:
	_weapon = get_parent() as Weapon
	_sounds = _weapon.data.sounds if _weapon.data != null else null
	set_physics_process(false)
	if _sounds == null:
		Sounds.make(null, Vector3.ZERO, 1.0, 0, "the weapon %s" % _weapon.data.id)
		return
	_weapon.shot_shown.connect(_on_shot_shown)
	_weapon.dry_fired.connect(_on_dry_fired)
	_weapon.reload_shown.connect(_on_reload_shown)


## Counts through the reload and sounds each cue as its moment passes.
func _physics_process(delta: float) -> void:
	_reload_elapsed += delta
	var done: float = _reload_elapsed / _weapon.data.reload_seconds
	var cues: Array[ReloadCue] = _sounds.reload_cues
	while _next_cue < cues.size() and cues[_next_cue].at <= done:
		_make(cues[_next_cue].sound, "a reload cue of %s" % _weapon.data.id)
		_next_cue += 1
	if _next_cue >= cues.size():
		set_physics_process(false)


func _on_shot_shown(_shot: Shot) -> void:
	_make(_sounds.fire, "a shot from %s" % _weapon.data.id)


func _on_dry_fired() -> void:
	_make(_sounds.dry_fire, "%s empty" % _weapon.data.id)


## A reload that is cut short takes its remaining cues with it.
func _on_reload_shown(is_reloading: bool) -> void:
	_reload_elapsed = 0.0
	_next_cue = 0
	set_physics_process(is_reloading)


func _make(sound: SoundSet, what: String) -> void:
	var at: Vector3 = WorldOrigin.to_world(_weapon.global_position)
	Sounds.make(sound, at, 1.0, _weapon.get_multiplayer_authority(), what)
