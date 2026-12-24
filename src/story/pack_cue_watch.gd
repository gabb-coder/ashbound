class_name PackCueWatch
extends RefCounted
## Who is in the yard, and what they can see of it: the scene behind where
## StoryPacks has animals come in and when it takes them away. Points are
## canonical.

var _settings: PackCueSettings
var _packs: MonsterPacks


func _init(settings: PackCueSettings, packs: MonsterPacks) -> void:
	_settings = settings
	_packs = packs


## Every player's body here, or only those of the `living` (anyone not DEAD).
func players(living: bool) -> Array[Player]:
	var found: Array[Player] = []
	for node: Node in _packs.get_tree().get_nodes_in_group(Player.GROUP):
		var player: Player = node as Player
		if player == null or not player.is_inside_tree():
			continue
		var condition: PlayerCondition.Kind = Combat.player_health.get_condition(
			player.get_multiplayer_authority()
		)
		if not living or condition != PlayerCondition.Kind.DEAD:
			found.append(player)
	return found


## Where an animal of den `den_index` that heard something at `ring` comes
## in, out of the sight of everyone, the dead too; not finite for nowhere.
func place_for(den_index: int, ring: Vector3) -> Vector3:
	var dens: Array[Node3D] = _packs.get_dens()
	var den: Vector3 = ring
	if den_index >= 0 and den_index < dens.size():
		den = WorldOrigin.to_world(dens[den_index].global_position)
	var taken: PackedVector3Array = PackedVector3Array()
	for other: Monster in _packs.enemy_sync().get_monsters():
		taken.append(other.get_world_position())
	return _placer().find(ring, den, taken, _eyes(players(false)))


## Whether a living player sees `monster`, or is near enough to hear it.
func is_minded(monster: Monster) -> bool:
	var at: Vector3 = monster.get_world_position()
	var living: Array[Player] = players(true)
	for player: Player in living:
		var from: Vector3 = WorldOrigin.to_world(player.global_position)
		if from.distance_to(at) < _settings.leave_alone_radius:
			return true
	var ahead: Vector3 = at + MonsterMotor.forward_of(monster.motor.facing)
	return _placer().is_seen(at, ahead, _eyes(living))


## Whether any of `eyes` sees an animal at `place` that faces `towards`.
func is_place_seen(place: Vector3, towards: Vector3, eyes: PackedVector3Array) -> bool:
	return _placer().is_seen(place, towards, eyes)


## Where each living player sees from.
func living_eyes() -> PackedVector3Array:
	return _eyes(players(true))


func _placer() -> PackCuePlace:
	var space: PhysicsDirectSpaceState3D = _packs.get_world_3d().direct_space_state
	var blocked: Callable = func(from: Vector3, to: Vector3) -> bool:
		return WorldRay.is_blocked(space, WorldOrigin.to_local(from), WorldOrigin.to_local(to))
	return PackCuePlace.new(_settings, _packs.baker.closest_point, _packs.baker.find_path, blocked)


static func _eyes(of: Array[Player]) -> PackedVector3Array:
	var eyes: PackedVector3Array = PackedVector3Array()
	for player: Player in of:
		eyes.append(WorldOrigin.to_world(player.get_eye_position()))
	return eyes
