class_name StoryStandingPack
extends Node
## Animals that live at a place away from the yard, on the host: each stands
## at its own spot (its den in `packs`) while anyone is about, and is only a
## number the rest of the time. One that was killed never stands there again;
## one that was beaten not until bring_back(). They are StoryPacks' animals
## from then on: beaten, killed and quiet work as for any other.
##
## They stand from start() to stop(). There is one StoryPacks for each such
## place, with `packs` its MonsterPacks. How many players are left, what they
## see and where the ground is come from the scene; each look puts out one
## animal at the most, so that no frame has to make three, and only once the
## ground there has been made in good time (ChunkManager.ask_for).
##
## start_over() is for when nobody can see the world, or it has only just been
## made: then they are at their spots whoever is near or looks that way.

const GROUP: StringName = &"story_standing_packs"

## Who stands here, by number (FetcherRoster), each at the den of `animals`'s
## container with the same place in the list.
@export var numbers: PackedInt32Array = PackedInt32Array()
@export var settings: StandingPackSettings = StandingPackSettings.new()
## The place's own, whose `packs` is the place's MonsterPacks.
@export var animals: StoryPacks

var _is_on: bool = false
var _look_in: float = 0.0
## The beaten ones that may stand here again.
var _forgiven: Dictionary[int, bool] = {}
## Those start_over() has yet to put at their spots.
var _due: Dictionary[int, bool] = {}


func _init() -> void:
	add_to_group(GROUP)


## From now on they stand there, or are put there when somebody comes.
func start() -> void:
	_is_on = true
	_look_in = 0.0


## None is put there any more. Those who are there stay until everyone is far.
func stop() -> void:
	_is_on = false
	_due.clear()


## Everyone has fallen: those beaten so far may stand there again, healed.
func bring_back() -> void:
	for number: int in numbers:
		_forgiven[number] = true


## Everyone starts again, before they see anything: a fresh scene, or the
## moment the first gets up after all fell. Whoever is alive here is taken
## away, and all but the killed are put at their spots, healed, one a tick
## from when the place's map is ready. Only from start() to stop().
func start_over() -> void:
	if not _is_on or not _is_in_charge():
		return
	bring_back()
	for number: int in numbers:
		var monster: Monster = animals.get_animal(number)
		if monster != null and not monster.damageable.is_alive():
			continue
		if monster != null:
			animals.release(number)
		if _may_stand(number):
			_due[number] = true


## Whether start_over() has yet to put somebody at their spot.
func is_starting_over() -> bool:
	return not _due.is_empty()


func _is_in_charge() -> bool:
	return NetRole.is_host(self) and animals != null and animals.packs != null


func _physics_process(delta: float) -> void:
	if not _is_in_charge():
		return
	if not _due.is_empty() and animals.packs.baker.is_ready():
		_put_next_due()
	_look_in -= delta
	if _look_in > 0.0:
		return
	_look_in = settings.look_seconds
	var eyes: PackedVector3Array = PackCueWatch.new(animals.settings, animals.packs).living_eyes()
	if eyes.is_empty():
		return
	_put_away(eyes)
	if _is_on and animals.packs.baker.is_ready():
		_put_there(eyes)


func _put_next_due() -> void:
	var number: int = _due.keys()[0]
	_due.erase(number)
	var spot: Vector3 = _spot_of(number)
	if animals.get_animal(number) == null and spot.is_finite():
		if ChunkManager.active != null:
			ChunkManager.active.require(spot)
		_stand(number, spot)


## The first that is missing, and may be put there now.
func _put_there(eyes: PackedVector3Array) -> void:
	for number: int in numbers:
		if animals.get_animal(number) != null or _due.has(number) or not _may_stand(number):
			continue
		var spot: Vector3 = _spot_of(number)
		if not spot.is_finite() or not _is_time_for(spot, _den_of(number), eyes):
			continue
		# The host may have nobody near enough for the ground there to be made
		# yet; once the animal is there it is kept under it (GroundUsers).
		if ChunkManager.active == null or ChunkManager.active.ask_for(spot):
			_stand(number, spot)
			return


func _den_of(number: int) -> Node3D:
	var dens: Array[Node3D] = animals.packs.get_dens()
	var index: int = numbers.find(number)
	return dens[index] if index < dens.size() else null


## Where animal `number` stands, canonical; INF for nowhere.
func _spot_of(number: int) -> Vector3:
	var den: Node3D = _den_of(number)
	if den == null:
		return Vector3.INF
	return animals.packs.baker.closest_point(WorldOrigin.to_world(den.global_position))


func _may_stand(number: int) -> bool:
	var status: StringName = animals.status_of.call(number)
	if status == StoryPacks.KILLED:
		return false
	return status != StoryPacks.HOME or _forgiven.has(number)


func _is_time_for(spot: Vector3, den: Node3D, eyes: PackedVector3Array) -> bool:
	var nearest: float = _nearest(spot, eyes)
	if nearest > settings.come_within or nearest < settings.clear_of_players:
		return false
	var near: PackedVector3Array = PackedVector3Array()
	for eye: Vector3 in eyes:
		if eye.distance_to(spot) < settings.seen_within:
			near.append(eye)
	var ahead: Vector3 = spot + MonsterMotor.forward_of(den.global_rotation.y)
	var watch: PackCueWatch = PackCueWatch.new(animals.settings, animals.packs)
	return not watch.is_place_seen(spot, ahead, near)


func _stand(number: int, spot: Vector3) -> void:
	_forgiven.erase(number)
	var facing: float = _den_of(number).global_rotation.y
	var monster: Monster = animals.packs.spawn_here(numbers.find(number), spot, facing, number)
	if monster != null:
		animals.adopt(number, monster, true)


## Those nobody is near any more. One that is beaten StoryPacks takes away.
func _put_away(eyes: PackedVector3Array) -> void:
	for number: int in numbers:
		var monster: Monster = animals.get_animal(number)
		if monster == null or monster.has_given_up() or animals.is_busy(number):
			continue
		var home: Vector3 = MonsterBrain.of(monster).home
		var nearest: float = _nearest(monster.get_world_position(), eyes)
		if home.is_finite():
			nearest = minf(nearest, _nearest(home, eyes))
		if nearest > settings.leave_beyond:
			animals.release(number)


static func _nearest(at: Vector3, eyes: PackedVector3Array) -> float:
	var nearest: float = INF
	for eye: Vector3 in eyes:
		nearest = minf(nearest, Vector2(eye.x - at.x, eye.z - at.z).length())
	return nearest
