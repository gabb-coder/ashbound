class_name SupplyBox
extends Node3D
## A box dropped to the crew on the ledge above Cold Acre: ammunition, as on
## the sledge, and dressings for whoever is hurt.

const AMMO: StringName = &"ammo.supply"
const DRESS: StringName = &"dress.supply"

@export var ammo_seconds: float = 2.0
@export var dress_seconds: float = 3.0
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


func _is_hurt(peer_id: int) -> bool:
	var health: PlayerHealth = Combat.player_health
	return (
		health.get_condition(peer_id) == PlayerCondition.Kind.ALIVE
		and health.get_health(peer_id) < health.settings.max_health
	)


## Every peer hears it; the host heals.
func _on_dressed(peer_ids: PackedInt32Array) -> void:
	Sounds.make(
		dress_sound, WorldOrigin.to_world(_dress_hold.global_position), 1.0, 0, "dressing a wound"
	)
	if Story.is_host():
		for peer_id: int in peer_ids:
			PlayerCare.heal(peer_id, dressing_heals)
