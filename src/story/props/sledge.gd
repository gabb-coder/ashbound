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
	AmmoStore.open(_ammo_hold, AMMO, feel.ammo_seconds, ammo_sound)


## Where lid number `index` stands.
func get_rack(index: int) -> Node3D:
	return _racks.get_child(index) as Node3D


## Where lid number `index` lies on the ground beside it, once brought back.
func get_spot(index: int) -> Node3D:
	return _spots.get_child(index) as Node3D
