class_name Damageable
extends Node
## Health for anything shots can hurt. Add as a child of the thing's root
## Node3D and point its Hitbox areas at this node.
##
## This node only holds state. The host changes it through Combat, which also
## replicates the result, so the same code runs on every peer.

signal health_changed(health: float, max_health: float)
signal died
signal revived
## Its health was learned, not seen to change: a peer that joined late being
## brought up to date. Comes just before the health_changed that goes with
## it, and in place of died or revived.
signal caught_up
## A hit landed, on every peer. `direction` is the way the round was going.
signal hit_taken(amount: float, hit_zone: StringName, direction: Vector3)

@export var max_health: float = 100.0
## Network id, identical on every peer. Spawners set it explicitly; when left
## at zero it is derived from the node's scene path, which works for targets
## placed in a scene that every peer loads.
@export var target_id: int = 0
## Whether Combat sends this target's health to a peer that joins late. Off
## for targets whose spawn record already carries their health.
@export var catch_up_on_join: bool = true
## What the HUD calls this target, as it is shown: the kill feed names the
## victim with it.
@export var display_name: String = "TARGET"

var health: float = 0.0
## Host, while the hit it is taking is announced (hit_taken): when that
## round met the pose it was judged against, session s (a claim's rewound
## moment, HitValidator.Judgement.met_at); NAN otherwise.
var hit_met_at: float = NAN

var _hitboxes: Array[Hitbox] = []


func _enter_tree() -> void:
	if target_id == 0:
		target_id = maxi(hash(String(get_path())), 1)
	Combat.register_target(self)


func _exit_tree() -> void:
	Combat.unregister_target(self)


func _ready() -> void:
	health = max_health


func is_alive() -> bool:
	return health > 0.0


func set_health(value: float) -> void:
	var was_alive: bool = is_alive()
	health = clampf(value, 0.0, max_health)
	health_changed.emit(health, max_health)
	if was_alive and not is_alive():
		died.emit()
	elif not was_alive and is_alive():
		revived.emit()


## Takes on health that changed while this peer was not there to see it.
## Nothing dies or revives again for the newcomer's benefit.
func catch_up(value: float) -> void:
	health = clampf(value, 0.0, max_health)
	caught_up.emit()
	health_changed.emit(health, max_health)


## Announces a hit the host has confirmed, then applies the health it left.
func take_hit(
	amount: float, hit_zone: StringName, direction: Vector3, health_after: float
) -> void:
	hit_taken.emit(amount, hit_zone, direction)
	set_health(health_after)


## Adds `hitbox` and gives it the next channel: its index in add order, and
## so its slot in this target's PositionHistory.
func add_hitbox(hitbox: Hitbox) -> void:
	hitbox.channel = _hitboxes.size()
	_hitboxes.append(hitbox)


func get_hitboxes(zone: StringName) -> Array[Hitbox]:
	return _hitboxes.filter(func(hitbox: Hitbox) -> bool: return hitbox.zone == zone)


## Whether hits on `zone` count as critical: some hitbox of that zone does
## more than a round's base damage. The HUD marks such hits apart.
func is_critical_zone(zone: StringName) -> bool:
	return get_hitboxes(zone).any(
		func(hitbox: Hitbox) -> bool: return hitbox.damage_multiplier > 1.0
	)


## Every hitbox in add order, which is channel order.
func get_all_hitboxes() -> Array[Hitbox]:
	return _hitboxes.duplicate()


## Canonical position of the parent Node3D, the same on every peer.
func get_world_position() -> Vector3:
	var body: Node3D = get_parent() as Node3D
	return WorldOrigin.to_world(body.global_position) if body != null else Vector3.ZERO
