class_name PhysicsLayers
extends RefCounted
## Bit values for the 3D physics layers named in project.godot. Use these for
## collision_layer / collision_mask instead of raw numbers.

const WORLD: int = 1 << 0
const PLAYER_BODY: int = 1 << 1
const ENEMY_BODY: int = 1 << 2
const HITBOX: int = 1 << 3
const INTERACTABLE: int = 1 << 4
const PROJECTILE: int = 1 << 5

## What a hitscan shot can strike: level geometry and hitboxes.
const HITSCAN_MASK: int = WORLD | HITBOX
