class_name TargetDummy
extends StaticBody3D
## Practice target. Takes damage through its hitboxes, rocks with each hit,
## drops when its health runs out, and stands back up after a delay. It hums
## while it stands, and is heard rocking, dropping and starting up again.
##
## The story's StandingMan drives one through what is public here. Left
## alone, it is the practice target of free roam.

## Every practice target is in this group, on every peer.
const GROUP: StringName = &"target_dummies"

@export var respawn_seconds: float = 3.0
## Whether it is gone from sight while it is down. Otherwise it stays, dark,
## for whoever turned this off to lay down (DroneFigure.lean).
@export var hides_when_down: bool = true:
	set(value):
		hides_when_down = value
		if is_node_ready():
			_set_standing(_damageable.is_alive())
## Whether it stands back up at all. Allowed to while it is down, it does so
## after respawn_seconds.
var may_rise: bool = true:
	set(value):
		if value == may_rise:
			return
		may_rise = value
		if not is_node_ready():
			return
		if not may_rise:
			_respawn_timer.stop()
		elif not _damageable.is_alive():
			_respawn_timer.start(respawn_seconds)

@export_group("Sound")
## Its motors catching it as a hit rocks it.
@export var rock_sound: SoundSet
## Loudness of that (0 to 1) for a hit that does not stagger it; a stagger is
## at full loudness.
@export_range(0.0, 1.0) var flinch_loudness: float = 0.5
@export var down_sound: SoundSet
@export var up_sound: SoundSet

## Health last shown, to tell a hit from a heal.
var _shown_health: float = 0.0

@onready var _damageable: Damageable = $Damageable
@onready var _visual: DroneFigure = $Visual
@onready var _health_label: Label3D = $HealthLabel
@onready var _respawn_timer: Timer = $RespawnTimer
@onready var _hum: LoopingSound = $Hum


func _ready() -> void:
	_damageable.health_changed.connect(_on_health_changed)
	_damageable.hit_taken.connect(_on_hit_taken)
	_damageable.died.connect(_on_died)
	_damageable.revived.connect(_on_revived)
	_damageable.caught_up.connect(_on_caught_up)
	_respawn_timer.timeout.connect(_on_respawn_timer_timeout)
	EventBus.arcade_feedback_changed.connect(_show_health_number.unbind(1))
	add_to_group(GROUP)
	_on_health_changed(_damageable.health, _damageable.max_health)
	_set_standing(_damageable.is_alive())


func get_damageable() -> Damageable:
	return _damageable


func get_figure() -> DroneFigure:
	return _visual


func get_hum() -> LoopingSound:
	return _hum


## Has it stand back up `seconds` from now, if it is down and may rise. Only
## the host's word on that counts, as ever.
func rise_after(seconds: float) -> void:
	if may_rise and not _damageable.is_alive():
		_respawn_timer.start(seconds)


func _on_health_changed(health: float, max_health: float) -> void:
	if health < _shown_health:
		_visual.flash_hit()
	_shown_health = health
	_health_label.text = str(ceili(health))
	_visual.set_health_ratio(health / max_health)


func _on_hit_taken(amount: float, zone: StringName, direction: Vector3) -> void:
	_visual.react_to_hit(amount, zone, direction)
	_make(rock_sound, 1.0 if _visual.is_staggered() else flinch_loudness, "rocking")


func _on_died() -> void:
	_set_standing(false)
	if may_rise:
		_respawn_timer.start(respawn_seconds)
	_make(down_sound, 1.0, "dropping")


func _on_revived() -> void:
	_set_standing(true)
	_respawn_timer.stop()
	_make(up_sound, 1.0, "starting up")


## Found as it already was by a peer that joined late: shown standing or
## down, with no flash and no sound of something that happened earlier.
func _on_caught_up() -> void:
	_shown_health = _damageable.health
	_set_standing(_damageable.is_alive())


## Every peer runs the timer, but only the host acts on it.
func _on_respawn_timer_timeout() -> void:
	Combat.restore_target(_damageable.target_id)


func _set_standing(standing: bool) -> void:
	_visual.visible = standing or not hides_when_down
	if standing or not hides_when_down:
		_visual.set_lit(standing)
	_hum.set_running(standing)
	_show_health_number()
	collision_layer = PhysicsLayers.ENEMY_BODY if standing else 0


## The number over the target is arcade feedback: shown only when the player
## has asked for it, and only while the target stands.
func _show_health_number() -> void:
	_health_label.visible = GameState.arcade_feedback and _damageable.is_alive()


func _make(sound: SoundSet, loudness: float, what: String) -> void:
	Sounds.make(sound, _damageable.get_world_position(), loudness, 0, "a drone " + what)
