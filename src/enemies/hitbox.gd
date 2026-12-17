class_name Hitbox
extends Area3D
## A zone of a Damageable that rounds can strike. Position the node at
## the centre of its shape.

@export var damageable: Damageable
@export var zone: StringName = &"body"
## Scales weapon damage for hits on this zone.
@export var damage_multiplier: float = 1.0
## Rough radius in metres. The host uses it to judge whether a claimed shot
## could have struck this hitbox.
@export var radius: float = 0.4
## What this zone is made of: what a round striking it throws off.
@export var surface: SurfaceMaterial


func _ready() -> void:
	collision_mask = 0
	monitoring = false
	set_enabled(true)
	damageable.add_hitbox(self)
	damageable.died.connect(set_enabled.bind(false))
	damageable.revived.connect(set_enabled.bind(true))


## Disabled hitboxes let shots pass through.
func set_enabled(enabled: bool) -> void:
	collision_layer = PhysicsLayers.HITBOX if enabled else 0
