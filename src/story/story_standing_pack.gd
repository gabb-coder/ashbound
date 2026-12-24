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
## animal at the most, so that no frame has to make three.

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


## From now on they stand there, or are put there when somebody comes.
func start() -> void:
	_is_on = true
	_look_in = 0.0


## None is put there any more. Those who are there stay until everyone is far.
func stop() -> void:
	_is_on = false


## Everyone has fallen: those beaten so far may stand there again, healed.
func bring_back() -> void:
	for number: int in numbers:
		_forgiven[number] = true


func _physics_process(delta: float) -> void:
	if not NetRole.is_host(self) or animals == null or animals.packs == null:
		return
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


## The first that is missing, and may be put there now.
func _put_there(eyes: PackedVector3Array) -> void:
	var dens: Array[Node3D] = animals.packs.get_dens()
	for index: int in mini(numbers.size(), dens.size()):
		var number: int = numbers[index]
		if animals.get_animal(number) != null or not _may_stand(number):
			continue
		var spot: Vector3 = animals.packs.baker.closest_point(
			WorldOrigin.to_world(dens[index].global_position)
		)
		if spot.is_finite() and _is_time_for(spot, dens[index], eyes):
			_forgiven.erase(number)
			_stand(number, index, spot, dens[index].global_rotation.y)
			return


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


func _stand(number: int, den_index: int, spot: Vector3, facing: float) -> void:
	# The host may have nobody near enough for the ground there to be made yet;
	# once the animal is there it is kept under it (GroundUsers).
	if ChunkManager.active != null:
		ChunkManager.active.require(spot)
	var monster: Monster = animals.packs.spawn_here(den_index, spot, facing, number)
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
