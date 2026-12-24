class_name SupplyBox
extends Node3D
## A box dropped to the crew on the ledge above Cold Acre: ammunition, as on
## the sledge, and dressings for whoever is hurt.

const AMMO: StringName = &"ammo.supply"
const DRESS: StringName = &"dress.supply"

@export var ammo_seconds: float = 2.0
@export var dress_seconds: float = 3.0
## A strip of bandage is torn off and wound on in this time, s; then another.
@export var strip_seconds: float = 1.5
## Health a dressing gives back, hp, up to full.
@export var dressing_heals: float = 60.0
@export var ammo_sound: SoundSet
@export var dress_sound: SoundSet

@onready var _ammo_hold: Holdable = $AmmoHold
@onready var _dress_hold: Holdable = $DressHold


func _ready() -> void:
	AmmoStore.open(_ammo_hold, AMMO, ammo_seconds, ammo_sound)
	_dress_hold.id = DRESS
	_dress_hold.prompt = "Dress your wounds"
	_dress_hold.seconds = dress_seconds
	_dress_hold.is_open_to = _is_hurt
	_dress_hold.completed.connect(_on_dressed)
	HoldSound.put_on(_dress_hold, dress_sound, "dressing a wound", strip_seconds)


func _is_hurt(peer_id: int) -> bool:
	var health: PlayerHealth = Combat.player_health
	return (
		health.get_condition(peer_id) == PlayerCondition.Kind.ALIVE
		and health.get_health(peer_id) < health.settings.max_health
	)


func _on_dressed(peer_ids: PackedInt32Array) -> void:
	if Story.is_host():
		for peer_id: int in peer_ids:
			PlayerCare.heal(peer_id, dressing_heals)
