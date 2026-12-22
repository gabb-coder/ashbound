class_name TargetFixtures
extends RefCounted
## Shootable targets for tests, built in code so a test chooses each zone's
## damage multiplier and the target's name. Nothing is drawn and no hitbox
## has a shape: they are for what Damageable and the HUD make of a hit.


## A target called `display_name` with one hitbox per entry of `zones`, a
## zone and its damage multiplier, in that order. It registers with Combat
## once it is added to the tree; its Damageable is the child "Damageable".
static func target(
	zones: Dictionary[StringName, float], display_name: String = "TARGET"
) -> Node3D:
	var root: Node3D = Node3D.new()
	var damageable: Damageable = Damageable.new()
	damageable.name = &"Damageable"
	damageable.display_name = display_name
	root.add_child(damageable)
	for zone: StringName in zones:
		add_hitbox(root, zone, zones[zone])
	return root


## Gives `root`, a target made by target(), another hitbox on `zone`.
static func add_hitbox(root: Node3D, zone: StringName, multiplier: float) -> Hitbox:
	var hitbox: Hitbox = Hitbox.new()
	hitbox.damageable = damageable_of(root)
	hitbox.zone = zone
	hitbox.damage_multiplier = multiplier
	root.add_child(hitbox)
	return hitbox


static func damageable_of(root: Node3D) -> Damageable:
	return root.get_node(^"Damageable")
