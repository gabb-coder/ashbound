extends RefCounted
## For story_walkthrough.gd and story_smoke.gd: how a player goes about what
## Chapter 1 asks, one tick at a time, with the keys and the mouse of
## story_walkthrough_player.gd: getting a lid to a vent and packing it, and
## stopping to shoot whatever is after them until it turns for home.

const LIDS: Array[StringName] = [&"lid.a", &"lid.b", &"lid.c"]
const VENTS: Dictionary[StringName, StringName] = {
	&"lid_two": &"vent.two", &"lid_five": &"vent.five", &"lid_six": &"vent.six",
}
## It shoots at animals this near, m, at this height of them, m.
const FIGHT_RANGE: float = 45.0
const CHEST: float = 0.7
## Fewer rounds than this and it goes for more, between fights.
const FEW_ROUNDS: int = 45

var level: StoryLevel

var _walker: RefCounted


func _init(walker: RefCounted) -> void:
	_walker = walker


## One tick of getting a lid to `vent`.
func set_lid(vent: StringName) -> void:
	if Story.carried_by(NetManager.local_player_id()) != &"":
		hold("set." + vent)
	elif _walker.ammunition() < FEW_ROUNDS:
		hold("ammo")
	else:
		hold("take." + free_lid())


## One tick of holding `id`, or of getting to it.
func hold(id: String) -> void:
	var thing: Holdable = level.get_holdable(StringName(id))
	if thing != null and _walker.go_to_reach(thing):
		_walker.hold(thing)


## The first lid that is on no vent and in nobody's hands.
func free_lid() -> StringName:
	for lid: StringName in LIDS:
		var carry: StoryCarry = Story.get_carry(lid)
		var is_carried: bool = carry != null and carry.peer_id != 0
		if not is_carried and not VENTS.values().any(_is_on.bind(lid)):
			return lid
	return &""


## Shoots at the nearest animal it sees that is after someone, or for which
## `is_target` (a Monster) -> bool says so. False for none. With a lid in its
## hands it puts that down first.
func fight(is_target: Callable = _is_awake) -> bool:
	var space: PhysicsDirectSpaceState3D = _walker.get_player().get_world_3d().direct_space_state
	var eyes: Vector3 = _walker.eyes()
	var nearest: float = FIGHT_RANGE
	var target: Vector3 = Vector3.INF
	for monster: Monster in Combat.enemies.get_monsters():
		if not monster.damageable.is_alive() or monster.has_given_up():
			continue
		if not is_target.call(monster):
			continue
		var chest: Vector3 = monster.get_world_position() + Vector3.UP * CHEST
		if eyes.distance_to(chest) >= nearest:
			continue
		if not WorldRay.is_blocked(space, WorldOrigin.to_local(eyes), WorldOrigin.to_local(chest)):
			nearest = eyes.distance_to(chest)
			target = chest
	if not target.is_finite():
		return false
	_walker.stop_holding()
	if Story.carried_by(NetManager.local_player_id()) != &"":
		_walker.put_down()
	_walker.shoot(target)
	return true


static func _is_awake(monster: Monster) -> bool:
	return monster.state != MonsterStateId.Id.ROAM


## `vent` comes first, for Array.any().
func _is_on(vent: StringName, lid: StringName) -> bool:
	var is_covered: bool = Story.state.flag(vent) != StoryState.LID_OPEN
	return is_covered and Story.state.flag(StringName(vent + ".lid")) == lid
