class_name Sight
extends RefCounted
## A monster's eyes: the scene queries behind its Perception. It finds the
## players it may see, checks each against its view and the world, and tells
## its PerceptionMemory what it saw. What a sighting is worth is Awareness's
## to say.
##
## It looks from the centre of the Head hitbox, along where the body faces
## turned by the head's yaw, at every node in the players group whose
## condition is not DEAD (a dead player is forgotten). A player is checked by
## range, then by the view cone (Awareness.in_view), then by one WORLD ray to
## its chest (its feet plus the chest height for its stance) and, only if
## that is blocked, a second to its eyes: at most two rays a player. With
## anyone in the open, one more a look finds whether its head is through a wall
## it holds its nose to; then it sees nobody. The
## players, as they are this physics frame, are gathered once for every
## monster's sight (SightRoster).

## The group every player body is in (Player adds itself).
const PLAYERS_GROUP: StringName = Player.GROUP

## Rays it has cast so far, for tests and the cost probe.
var rays_cast: int = 0
## Looks it has taken so far.
var looks: int = 0

var _monster: Monster
var _settings: PerceptionSettings
var _memory: PerceptionMemory
## Returns the PlayerHealth whose word decides who is dead.
var _health: Callable
## Feet further than this from the eye (sight_range plus the highest chest)
## are out of sight's range, m.
var _out_of_range: float = INF
## Whether its head is on its own side of every wall, and whether that has
## been asked this look.
var _is_head_free: bool = true
var _is_head_known: bool = false


func _init(
	monster: Monster, settings: PerceptionSettings, memory: PerceptionMemory, health: Callable
) -> void:
	_monster = monster
	_settings = settings
	_memory = memory
	_health = health
	var chest: float = maxf(settings.chest_height_stand, settings.chest_height_crouch)
	_out_of_range = settings.sight_range + maxf(chest, settings.chest_height_downed)


## Where its eye is, in local space: the Head hitbox's centre.
func eye_position() -> Vector3:
	return _monster.hitboxes.get_hitbox(MonsterPose.HEAD).global_position


## Where its head looks, a unit vector: along the ground plane, tilted as
## its body is by the ground it stands on.
func look_direction() -> Vector3:
	var facing: float = _monster.global_rotation.y
	if _monster.tilt == Basis.IDENTITY:
		return MonsterMotor.forward_of(facing + _monster.head_yaw)
	return Basis(Vector3.UP, facing) * _monster.tilt * MonsterMotor.forward_of(_monster.head_yaw)


## Looks at every player at `now`, `elapsed` s after its last look: each one
## in view and in the open gains awareness at its sight rate for that long;
## every remembered player it did not see goes unseen.
func look(now: float, elapsed: float) -> void:
	looks += 1
	var eye: Vector3 = eye_position()
	var forward: Vector3 = look_direction()
	var seen: Array[int] = []
	_is_head_known = false
	_gather()
	var feet: PackedVector3Array = SightRoster.feet
	var states: Array[MovementState] = SightRoster.states
	for index: int in feet.size():
		# Feet this far off put the chest out of range, whatever the stance.
		if feet[index].distance_to(eye) > _out_of_range:
			continue
		var state: MovementState = states[index]
		var chest: Vector3 = feet[index] + Vector3.UP * Awareness.chest_height(state.stance, _settings)
		var to_chest: Vector3 = chest - eye
		var distance: float = to_chest.length()
		var angle: float = rad_to_deg(forward.angle_to(to_chest)) if distance > 0.0 else 0.0
		if not Awareness.in_view(distance, angle, _settings) or not _can_see(eye, chest, index):
			continue
		var speed: float = state.get_horizontal_speed()
		var rate: float = Awareness.sight_rate(distance, angle, state.stance, speed, _settings)
		_saw(index, rate * elapsed, now)
		seen.append(SightRoster.peers[index])
	_memory.missed_all_but(seen, elapsed, now)


## A hit came from along `bearing` (a unit vector from the monster): every
## player it can see within hit_bearing_cone of it and within sight_range
## gains hit_awareness at `now`, wherever the head looks.
func look_along(bearing: Vector3, now: float) -> void:
	var eye: Vector3 = eye_position()
	_is_head_known = false
	_gather()
	for index: int in SightRoster.feet.size():
		var stance: PlayerStance.Kind = SightRoster.states[index].stance
		var chest: Vector3 = (
			SightRoster.feet[index] + Vector3.UP * Awareness.chest_height(stance, _settings)
		)
		var distance: float = eye.distance_to(chest)
		var off_bearing: float = rad_to_deg(bearing.angle_to(chest - eye))
		if distance > _settings.sight_range or off_bearing > _settings.hit_bearing_cone:
			continue
		if _can_see(eye, chest, index):
			_saw(index, _settings.hit_awareness, now)


## Gathers every player body it may see this frame: in the players group and
## not dead (SightRoster). A dead one is forgotten.
func _gather() -> void:
	SightRoster.gather(_monster.get_tree(), _health.call())
	for peer: int in SightRoster.dead:
		_memory.forget(peer)


## It saw gathered player `index`, gaining `gain` awareness at `now`.
func _saw(index: int, gain: float, now: float) -> void:
	_memory.saw(
		SightRoster.peers[index], SightRoster.world_feet[index],
		SightRoster.states[index].velocity, SightRoster.yaws[index],
		SightRoster.conditions[index], gain, now, SightRoster.protections[index]
	)


## Whether nothing of the world stands between `eye` and gathered player
## `index`'s chest, or failing that its eyes (local space).
func _can_see(eye: Vector3, chest: Vector3, index: int) -> bool:
	if _clear(eye, chest):
		return _has_free_head(eye)
	var player: Player = SightRoster.players[index]
	var sees_eyes: bool = is_instance_valid(player) and _clear(eye, player.get_eye_position())
	return sees_eyes and _has_free_head(eye)


## Whether nothing solid parts its head, at `eye`, from its body.
func _has_free_head(eye: Vector3) -> bool:
	if not _is_head_known:
		_is_head_known = true
		var trunk: Vector3 = _monster.global_position + Vector3.UP * _monster.archetype.trunk_height
		_is_head_free = _clear(trunk, eye)
	return _is_head_free


func _clear(from: Vector3, to: Vector3) -> bool:
	rays_cast += 1
	return not WorldRay.is_blocked(_monster.get_world_3d().direct_space_state, from, to)
