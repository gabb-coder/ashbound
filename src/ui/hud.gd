extends CanvasLayer
## Heads-up display for the local player: crosshair, hit confirmation and
## ammo count.

const AMMO_FORMAT: String = "%d / %d"
const RELOADING_SUFFIX: String = "  reloading"
const HEAD_ZONE: StringName = &"head"

@export var crosshair_color: Color = Color.WHITE
@export var hit_color: Color = Color(1.0, 0.85, 0.2)
@export var head_hit_color: Color = Color(1.0, 0.25, 0.2)
## How long the crosshair shows a confirmed hit.
@export var hitmarker_seconds: float = 0.12
@export var hitmarker_scale: float = 2.5

var _ammo_text: String = ""
var _is_reloading: bool = false

@onready var _ammo_label: Label = $AmmoLabel
@onready var _crosshair: ColorRect = $Crosshair
@onready var _hitmarker_timer: Timer = $HitmarkerTimer


func _ready() -> void:
	EventBus.local_ammo_changed.connect(_on_local_ammo_changed)
	EventBus.local_reload_changed.connect(_on_local_reload_changed)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	_hitmarker_timer.timeout.connect(_clear_hitmarker)
	_clear_hitmarker()
	_refresh_ammo()


func is_showing_hitmarker() -> bool:
	return not _hitmarker_timer.is_stopped()


func _on_local_ammo_changed(in_magazine: int, in_reserve: int) -> void:
	_ammo_text = AMMO_FORMAT % [in_magazine, in_reserve]
	_refresh_ammo()


func _on_local_reload_changed(is_reloading: bool) -> void:
	_is_reloading = is_reloading
	_refresh_ammo()


## Hits by other players are not shown; this is confirmation of your own.
func _on_damage_dealt(
	_target_id: int, _amount: float, hit_zone: StringName, attacker_peer_id: int
) -> void:
	if attacker_peer_id != NetManager.local_peer_id():
		return
	_crosshair.color = head_hit_color if hit_zone == HEAD_ZONE else hit_color
	_crosshair.scale = Vector2.ONE * hitmarker_scale
	_hitmarker_timer.start(hitmarker_seconds)


func _clear_hitmarker() -> void:
	_crosshair.color = crosshair_color
	_crosshair.scale = Vector2.ONE


func _refresh_ammo() -> void:
	_ammo_label.text = _ammo_text + (RELOADING_SUFFIX if _is_reloading else "")
