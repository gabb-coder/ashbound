class_name PackSlots
extends RefCounted
## The places round one quarry that the members hunting it go to, and which
## member has which. The slots sit at the archetype's slot_angles from where
## the quarry faces, slot_radius out; while at most base_slot_count members
## hunt it only that many of the angles are used, and a bigger hunt uses
## them all. No two members ever have the same slot: one with none free
## gets none (-1).
##
## They are laid out from the newest view any hunter has given of the
## quarry, and handed out greedily: the member nearest the quarry first,
## each to its cheapest free slot, the cost being the way there across the
## ground, plus front_cross_penalty when that way crosses the quarry's front
## (crosses_front). A member that joins is given the cheapest slot still
## free; the slots are laid out afresh and handed out again only when the
## quarry has moved more than reslot_move or turned more than reslot_turn
## since, at most every reslot_interval, or when the hunt grows past (or
## shrinks to) base_slot_count. Pure: canonical metres, yaws in radians,
## session seconds.

var archetype: MonsterArchetype
var settings: PackCoordinatorSettings

## The whole pack's members, shared with the coordinator.
var _members: Dictionary[int, PackMember]
## Who hunts this quarry, in the order they joined.
var _hunters: Array[int] = []
## Member id to slot index.
var _slots: Dictionary[int, int] = {}
## The newest view of the quarry: where it was, which way it faced, when.
var _seen_position: Vector3 = Vector3.INF
var _seen_facing: float = NAN
var _seen_time: float = -INF
## The quarry the slots were last laid out round, when, and how many.
var _laid_position: Vector3 = Vector3.INF
var _laid_facing: float = 0.0
var _laid_at: float = -INF
var _laid_count: int = 0


func _init(
	pack_archetype: MonsterArchetype, pack_settings: PackCoordinatorSettings,
	members: Dictionary[int, PackMember],
) -> void:
	archetype = pack_archetype
	settings = pack_settings
	_members = members


## The point of slot `index` round a quarry at `quarry_position` (canonical)
## facing `quarry_facing` (yaw): slot_radius away at slot_angles[index]
## (positive to the quarry's left). Before a brain walks to it, it projects
## it onto the ground and, where a ray from the quarry's chest is blocked,
## pulls it in towards the quarry (never inside min_slot_radius).
static func slot_point(
	pack_archetype: MonsterArchetype, quarry_position: Vector3, quarry_facing: float, index: int
) -> Vector3:
	var angle: float = deg_to_rad(pack_archetype.slot_angles[index])
	var out: Vector3 = MonsterMotor.forward_of(quarry_facing + angle)
	return quarry_position + out * pack_archetype.slot_radius


## Which way a member's `view` of its quarry has it facing (yaw): its drawn
## yaw while seen, else the heading of its last seen velocity, else
## `fallback`.
static func facing_of(view: Dictionary, fallback: float) -> float:
	var yaw: float = view.get(PackCoordinator.YAW, NAN)
	if is_finite(yaw):
		return yaw
	var velocity: Vector3 = view.get(PackCoordinator.VELOCITY, Vector3.ZERO)
	velocity.y = 0.0
	if velocity.is_finite() and not velocity.is_zero_approx():
		return MonsterMotor.yaw_of(velocity)
	return fallback


## Whether the straight way from `from` to `to` (canonical) crosses the line
## a quarry at `quarry_position` facing `quarry_facing` looks along, at most
## `radius` ahead of it: across its aim, close. Across the ground only.
static func crosses_front(
	from: Vector3, to: Vector3, quarry_position: Vector3, quarry_facing: float, radius: float
) -> bool:
	var forward: Vector3 = MonsterMotor.forward_of(quarry_facing)
	var side: Vector3 = Vector3(-forward.z, 0.0, forward.x)
	var start: Vector3 = from - quarry_position
	var finish: Vector3 = to - quarry_position
	var start_side: float = start.dot(side)
	var finish_side: float = finish.dot(side)
	if start_side * finish_side > 0.0:
		return false
	if is_zero_approx(start_side) and is_zero_approx(finish_side):
		# Along the line itself: it crosses the front only by passing the quarry.
		var behind: bool = minf(start.dot(forward), finish.dot(forward)) < 0.0
		return behind and maxf(start.dot(forward), finish.dot(forward)) >= 0.0
	var ahead: float = start.lerp(finish, start_side / (start_side - finish_side)).dot(forward)
	return ahead >= 0.0 and ahead <= radius


func add(id: int) -> void:
	if not _hunters.has(id):
		_hunters.append(id)


func remove(id: int) -> void:
	_hunters.erase(id)
	_slots.erase(id)


func is_empty() -> bool:
	return _hunters.is_empty()


## The slot for hunter `id` given its `view` of the quarry at `now`; -1 when
## nobody has yet seen where the quarry is, or no slot is free.
func slot_for(id: int, view: Dictionary, now: float) -> int:
	_see(view, id)
	if not _seen_position.is_finite():
		return -1
	var count: int = _slot_count()
	if _due(count, now):
		_lay_out(count, now)
	elif not _slots.has(id):
		_hand_out(count)
	return _slots.get(id, -1)


## Hunter `id`'s slot point by its own `view` (see slot_point); INF when it
## has no slot.
func point_for(id: int, view: Dictionary) -> Vector3:
	var index: int = _slots.get(id, -1)
	if index < 0:
		return Vector3.INF
	var quarry: Vector3 = view.get(PackCoordinator.POSITION, Vector3.INF)
	if not quarry.is_finite():
		quarry = _seen_position
	return slot_point(archetype, quarry, facing_of(view, _laid_facing), index)


## Keeps `view` if it is the newest yet. A quarry whose heading nobody has
## seen is taken to face the hunter asking.
func _see(view: Dictionary, id: int) -> void:
	var position: Vector3 = view.get(PackCoordinator.POSITION, Vector3.INF)
	var time: float = view.get(PackCoordinator.TIME, -INF)
	if not position.is_finite() or time < _seen_time:
		return
	_seen_position = position
	_seen_time = time
	_seen_facing = facing_of(view, _seen_facing)
	if not is_finite(_seen_facing):
		_seen_facing = MonsterMotor.yaw_of(_members[id].position - position)


func _slot_count() -> int:
	var all: int = archetype.slot_angles.size()
	var base: int = mini(settings.base_slot_count, all)
	return all if _hunters.size() > base else base


func _due(count: int, now: float) -> bool:
	if not _laid_position.is_finite() or count != _laid_count:
		return true
	if now - _laid_at < archetype.reslot_interval:
		return false
	var moved: Vector3 = _seen_position - _laid_position
	moved.y = 0.0
	var turned: float = absf(angle_difference(_laid_facing, _seen_facing))
	return moved.length() > archetype.reslot_move or turned > deg_to_rad(archetype.reslot_turn)


func _lay_out(count: int, now: float) -> void:
	_laid_position = _seen_position
	_laid_facing = _seen_facing
	_laid_at = now
	_laid_count = count
	_slots.clear()
	_hand_out(count)


## Gives every hunter without a slot the cheapest one free, nearest the
## quarry first.
func _hand_out(count: int) -> void:
	var free: Array[int] = []
	for index: int in count:
		if not _slots.values().has(index):
			free.append(index)
	var waiting: Array[int] = []
	for id: int in _hunters:
		if not _slots.has(id) and _members[id].position.is_finite():
			waiting.append(id)
	waiting.sort_custom(_nearer)
	for id: int in waiting:
		if free.is_empty():
			return
		var best: int = free[0]
		var best_cost: float = INF
		for index: int in free:
			var cost: float = _cost(_members[id].position, index)
			if cost < best_cost:
				best = index
				best_cost = cost
		_slots[id] = best
		free.erase(best)


func _cost(from: Vector3, index: int) -> float:
	var point: Vector3 = slot_point(archetype, _laid_position, _laid_facing, index)
	var way: Vector3 = point - from
	way.y = 0.0
	var crossing: bool = crosses_front(
		from, point, _laid_position, _laid_facing, settings.front_cross_radius
	)
	return way.length() + (archetype.front_cross_penalty if crossing else 0.0)


func _nearer(a: int, b: int) -> bool:
	var to_a: float = _flat_distance(_members[a].position, _laid_position)
	var to_b: float = _flat_distance(_members[b].position, _laid_position)
	return to_a < to_b or (is_equal_approx(to_a, to_b) and a < b)


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
