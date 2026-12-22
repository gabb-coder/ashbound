class_name HitscanResult
extends RefCounted
## Outcome of one hitscan shot, in local (scene) space.

var origin: Vector3
var direction: Vector3
var did_hit: bool = false
## Where the shot stopped: the hit point, or the end of its range on a miss.
var end_position: Vector3
var normal: Vector3 = Vector3.ZERO
## The body or hitbox area that was struck, or whatever stands for ground that
## is not loaded (FarGround.collider); null on a miss.
var collider: Object = null
