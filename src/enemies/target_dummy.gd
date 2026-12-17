extends StaticBody3D
## Practice target. Takes damage through its hitboxes, rocks with each hit,
## drops when its health runs out, and stands back up after a delay.

@export var respawn_seconds: float = 3.0

## Health last shown, to tell a hit from a heal.
var _shown_health: float = 0.0

@onready var _damageable: Damageable = $Damageable
@onready var _visual: DroneFigure = $Visual
@onready var _health_label: Label3D = $HealthLabel
@onready var _respawn_timer: Timer = $RespawnTimer


func _ready() -> void:
	_damageable.health_changed.connect(_on_health_changed)
	_damageable.hit_taken.connect(_visual.react_to_hit)
	_damageable.died.connect(_on_died)
	_damageable.revived.connect(_on_revived)
	_respawn_timer.timeout.connect(_on_respawn_timer_timeout)
	EventBus.arcade_feedback_changed.connect(_show_health_number.unbind(1))
	_on_health_changed(_damageable.health, _damageable.max_health)
	_show_health_number()


func _on_health_changed(health: float, max_health: float) -> void:
	if health < _shown_health:
		_visual.flash_hit()
	_shown_health = health
	_health_label.text = str(ceili(health))
	_visual.set_health_ratio(health / max_health)


func _on_died() -> void:
	_set_standing(false)
	_respawn_timer.start(respawn_seconds)


func _on_revived() -> void:
	_set_standing(true)
	_respawn_timer.stop()


## Every peer runs the timer, but only the host acts on it.
func _on_respawn_timer_timeout() -> void:
	Combat.restore_target(_damageable.target_id)


func _set_standing(standing: bool) -> void:
	_visual.visible = standing
	_show_health_number()
	collision_layer = PhysicsLayers.ENEMY_BODY if standing else 0


## The number over the target is arcade feedback: shown only when the player
## has asked for it, and only while the target stands.
func _show_health_number() -> void:
	_health_label.visible = GameState.arcade_feedback and _damageable.is_alive()
