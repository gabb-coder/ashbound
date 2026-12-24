class_name TinRings
extends Node
## Host: notes in the story that somebody has rung the farm's tin, once. A
## player's round on tin makes `impact_tin`; the loose sheet's own bang is
## another sound and does not count, nor does tin elsewhere.

const TIN: StringName = &"tin"
const SILENT: StringName = &"silent"
const RUNG: StringName = &"rung"

@export var ring: SoundSet
## How far from this farm's middle its tin may stand, m.
@export var within: float = 45.0
## The farm's middle.
@export var farm: Node3D


func _ready() -> void:
	EventBus.noise_made.connect(_on_noise_made)


func _on_noise_made(sound: SoundSet, at: Vector3, _loudness: float, _maker: int) -> void:
	if sound.id != ring.id or not is_inside_tree() or not Story.is_active() or not Story.is_host():
		return
	if Story.state.flag(TIN) != SILENT:
		return
	if at.distance_to(WorldOrigin.to_world(farm.global_position)) <= within:
		Story.change({TIN: RUNG})
