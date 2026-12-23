class_name Sledge
extends CSGCombiner3D
## The sledge the crew hauled its gear out on: three lids standing on edge
## in a rack, clay, and a crate of ammunition anyone may fill up from. Solid,
## and part of the ground animals find their way over.

const PLACE_ID: StringName = &"sledge"
const AMMO: StringName = &"ammo"

@export var feel: StoryFeel
@export var ammo_sound: SoundSet

## What the story and the compass call it.
var place_id: StringName = PLACE_ID

@onready var _racks: Node3D = $Racks
@onready var _spots: Node3D = $Spots
@onready var _ammo_hold: Holdable = $AmmoHold


func _ready() -> void:
	add_to_group(StoryLevel.PLACE_GROUP)
	_ammo_hold.id = AMMO
	_ammo_hold.prompt = "Take ammunition"
	_ammo_hold.seconds = feel.ammo_seconds
	_ammo_hold.is_open_to = func(peer_id: int) -> bool: return Story.carried_by(peer_id) == &""
	_ammo_hold.completed.connect(_on_ammo_taken)


## Where lid number `index` stands.
func get_rack(index: int) -> Node3D:
	return _racks.get_child(index) as Node3D


## Where lid number `index` lies on the ground beside it, once brought back.
func get_spot(index: int) -> Node3D:
	return _spots.get_child(index) as Node3D


## Every peer is told, and each fills up its own player's weapon.
func _on_ammo_taken(peer_ids: PackedInt32Array) -> void:
	Sounds.make(
		ammo_sound, WorldOrigin.to_world(_ammo_hold.global_position), 1.0, 0, "taking ammunition"
	)
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		var player: Player = node as Player
		if player == null or not player.is_local():
			continue
		if peer_ids.has(player.get_multiplayer_authority()) and player.has_method(&"refill_weapon"):
			player.call(&"refill_weapon")
