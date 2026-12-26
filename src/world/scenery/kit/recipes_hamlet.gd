class_name RecipesHamlet
extends RefCounted
## Where people lived until they left: a house by itself, a farmstead, a
## hamlet along its lane, and what stood apart from them or over them: a
## windmill, an engine house, a granary, a hall. No two houses are alike: how
## long and high each is, how steep its roof, what it is roofed with, which
## way it has fallen and how far. Old ruins, all of them, and hardly burnt.

const BURNS: Vector2 = Vector2(0.0, 0.28)
## Of ten houses so many are shut, open under half a roof, roofless, or only a
## corner. No hamlet has two of one kind side by side.
const STATES: Array[HamletHouse.State] = [
	HamletHouse.State.OPEN, HamletHouse.State.OPEN, HamletHouse.State.OPEN,
	HamletHouse.State.SHUT, HamletHouse.State.SHUT, HamletHouse.State.SHUT,
	HamletHouse.State.OPEN, HamletHouse.State.RUIN, HamletHouse.State.CORNER,
	HamletHouse.State.RUIN,
]
## From one house of a row to the next so many of them are passed over.
const NEXT_STATE: int = 3
## What those that would be shut have come to where nobody has lived for a
## lifetime, in turn: walls without a roof, a gable with its stair.
const LONG_LEFT: Array[HamletHouse.State] = [
	HamletHouse.State.RUIN, HamletHouse.State.CORNER, HamletHouse.State.RUIN,
]
## How steep roofs are: how far they climb, m.
const RISES: Vector2 = Vector2(2.7, 3.7)
## The slots of a hamlet's houses along its lane, and how far from its middle
## line their middles are, m.
const SLOTS: Array[float] = [-17.4, -5.6, 6.0, 17.6]
const OFF_LANE: Vector2 = Vector2(7.2, 8.4)
const CROOKED: float = 5.0


static func build(place: KitPlace, kind: StringName) -> void:
	place.keeps_its_sides = true
	place.burn = place.rng.randf_range(BURNS.x, BURNS.y)
	match kind:
		&"house": _house(place)
		&"farmstead": _farmstead(place)
		&"hamlet": _hamlet(place)
		&"mill": _mill(place)
		&"engine_house": _engine_house(place)
		&"granary": _granary(place)
		&"hall": _hall(place)
		_: _outbuilding(place, kind)


## A house like no other; `number` picks how much of it still stands.
static func home(place: KitPlace, number: int) -> HamletHouse:
	var house: HamletHouse = HamletHouse.new(place.rng.randi())
	house.stone = place.stone()
	if place.rng.randf() < 0.2:
		house.stone = place.rng.randi() % KitWork.STONE_TINTS.size()
	house.burn = place.burn
	house.state = STATES[posmod(number, STATES.size())]
	house.is_old = place.is_old
	if place.is_old and house.state == HamletHouse.State.SHUT:
		house.state = LONG_LEFT[posmod(number, STATES.size()) % LONG_LEFT.size()]
	house.bays = [3, 4, 3, 5][place.rng.randi() % 4]
	house.storeys = 1 if place.rng.randf() < 0.3 else 2
	house.hand = 1 if place.rng.randf() < 0.5 else -1
	house.rise = place.rng.randf_range(RISES.x, RISES.y)
	house.has_flags = place.rng.randf() < 0.35
	house.has_porch = place.rng.randf() < 0.4
	return house


static func _stand(place: KitPlace, house: HamletHouse, x: float, z: float, yaw: float) -> void:
	place.stand(house.pieces(), x, z, yaw)


## By itself, its garden wall round what was the front.
static func _house(place: KitPlace) -> void:
	var house: HamletHouse = home(place, place.rng.randi())
	house.bays = maxi(house.bays, 3 + place.rng.randi() % 2)
	# Somebody a quarter of a mile away sees it, one storey high or two.
	var is_low: bool = place.rng.randf() < 0.2 and house.state <= HamletHouse.State.OPEN
	house.storeys = 1 if is_low else 2
	house.rise = RISES.y if is_low else house.rise
	var z: float = -2.2
	_stand(place, house, 0.0, z, 0.0)
	var side: float = house.half_long() + 0.4
	var front: float = 7.2
	place.field_wall(Vector2(-side, z + 3.2), Vector2(-side, front))
	place.field_wall(Vector2(-side, front), Vector2(-1.6, front))
	place.field_wall(Vector2(1.6, front), Vector2(minf(side, 6.4), front))
	place.put(&"gate_stone", -1.4, front)
	place.put(&"gate_stone", 1.4, front)
	_thing(place, place.rng.randi(), side - 1.6, 3.4)
	place.put(&"butt", -side + 1.0, z + HamletHouse.HALF_DEEP + 0.8)
	HamletGardens.tree(place, side + 1.2 if place.rng.randf() < 0.5 else -side - 1.2, z - 1.8)


## Two bays out in a field: what is left of a cottage, or a byre.
static func _outbuilding(place: KitPlace, kind: StringName) -> void:
	var house: HamletHouse = home(place, 0)
	house.bays = 2
	house.has_porch = false
	house.storeys = 1
	match kind:
		&"lone_gable":
			house.state = HamletHouse.State.CORNER
			house.storeys = 2
		&"house_corner":
			house.state = HamletHouse.State.RUIN
			house.bays = 3
			house.storeys = 2
		&"shut_byre":
			house.state = HamletHouse.State.SHUT
			house.has_chimney = false
		_:
			house.is_home = false
			house.bays = 3
	_stand(place, house, 0.0, 0.0, 0.0)


## One of the things that stand about in front of houses.
static func _thing(place: KitPlace, number: int, x: float, z: float) -> void:
	var yaw: float = place.rng.randf_range(-15.0, 15.0)
	match posmod(number, 5):
		0: place.put(&"cart_small", x, z, yaw + 90.0)
		1: place.put(&"trough", x, z, yaw)
		2: place.put(&"bench", x, z, yaw)
		3: place.put(&"cart_small_broken", x, z, yaw + 60.0)
		4:
			place.put(&"barrel", x, z, yaw)
			place.put(&"crate", x + 1.9, z + 0.3, yaw)


## A house and a long byre at right angles to it, a yard between them.
static func _farmstead(place: KitPlace) -> void:
	var house: HamletHouse = home(place, place.rng.randi())
	house.storeys = 2
	house.bays = mini(house.bays, 4)
	_stand(place, house, -4.6, -8.6, place.rng.randf_range(-3.0, 3.0))
	place.later(_byre)


static func _byre(place: KitPlace) -> void:
	var byre: HamletHouse = home(place, 0 if place.rng.randf() < 0.7 else 2)
	byre.storeys = 1
	byre.bays = 5
	byre.is_home = false
	byre.has_chimney = false
	byre.rise = place.rng.randf_range(2.5, 3.0)
	_stand(place, byre, 9.4, 2.2, -90.0)
	place.field_wall(Vector2(-10.4, -4.6), Vector2(-10.4, 8.8))
	place.field_wall(Vector2(-10.4, 8.8), Vector2(-2.4, 8.8))
	place.put(&"gate_stone", -2.0, 8.8)
	place.put(&"gate_stone", 1.6, 8.8)
	place.put(&"gate_down", -0.2, 10.4, 12.0)
	place.put(&"well_house", -5.6, 2.4, 20.0)
	_thing(place, place.rng.randi() % 2 * 3, 1.2, -0.6)
	_thing(place, 1, -7.6, -3.4)
	HamletGardens.tree(place, -12.0, -5.8)
	HamletGardens.plot(place, -6.4, 12.0)


## Six to eight houses on both sides of a lane, a well, garden walls behind
## them, and in one of the slots something taller.
static func _hamlet(place: KitPlace) -> void:
	var first: int = place.rng.randi()
	var tall: int = place.rng.randi() % (SLOTS.size() * 2)
	var bare: int = posmod(tall + 3 + place.rng.randi() % 3, SLOTS.size() * 2)
	for slot: int in SLOTS.size() * 2:
		if slot == bare:
			continue
		if slot == tall:
			place.later(_tall_one.bind(slot, first))
		else:
			place.later(_neighbour.bind(slot, first))
	place.later(_lane.bind(bare))
	for side: float in [-1.0, 1.0]:
		place.later(HamletGardens.behind.bind(side))


static func _neighbour(place: KitPlace, slot: int, first: int) -> void:
	var house: HamletHouse = home(place, first + slot * NEXT_STATE)
	house.bays = 3 if absf(SLOTS[slot % SLOTS.size()]) > 10.0 else mini(house.bays, 4)
	_in_slot(place, house, slot)


static func _in_slot(place: KitPlace, house: HamletHouse, slot: int) -> void:
	var side: float = 1.0 if slot < SLOTS.size() else -1.0
	var x: float = SLOTS[slot % SLOTS.size()] + place.rng.randf_range(-0.5, 0.5)
	var z: float = place.rng.randf_range(OFF_LANE.x, OFF_LANE.y)
	var yaw: float = place.rng.randf_range(-CROOKED, CROOKED)
	# Its front is to the lane.
	_stand(place, house, x, -side * z, yaw + (0.0 if side > 0.0 else 180.0))


## What the hamlet is known by from afar.
static func _tall_one(place: KitPlace, slot: int, first: int) -> void:
	var side: float = 1.0 if slot < SLOTS.size() else -1.0
	var x: float = SLOTS[slot % SLOTS.size()]
	match posmod(first, 4):
		0: HamletTall.tower(place, x, -side * 8.2, 0.0 if side > 0.0 else 180.0)
		1: _in_slot(place, HamletTall.engine_house(place), slot)
		2: HamletTall.loft(place, x, -side * 7.6, 0.0 if side > 0.0 else 180.0)
		3: _in_slot(place, HamletTall.hall(place), slot)


static func _lane(place: KitPlace, bare: int) -> void:
	place.put(&"well_house", 0.4, place.rng.randf_range(-1.0, 1.0), 20.0)
	var side: float = 1.0 if bare < SLOTS.size() else -1.0
	var x: float = SLOTS[bare % SLOTS.size()]
	# Where a house is missing there was a garden.
	place.field_wall(Vector2(x - 4.4, -side * 5.0), Vector2(x - 1.4, -side * 5.0))
	place.field_wall(Vector2(x + 1.6, -side * 5.0), Vector2(x + 4.4, -side * 5.0))
	place.field_wall(Vector2(x - 4.0, -side * 12.4), Vector2(x + 4.0, -side * 12.4))
	place.put(&"hay_rack", x, -side * 9.4, place.rng.randf_range(0.0, 90.0))
	for index: int in 4:
		_thing(
			place, place.rng.randi() + index, [-11.6, -12.0, 11.8, 12.2][index],
			[-2.4, 2.2, -2.2, 2.6][index]
		)


## The windmill, and the miller's cottage in its lee.
static func _mill(place: KitPlace) -> void:
	HamletTall.tower(place, 4.6, -2.4, place.rng.randf_range(-30.0, 30.0))
	var house: HamletHouse = home(place, place.rng.randi())
	house.bays = 3
	house.storeys = 1
	_stand(place, house, -7.0, 2.4, place.rng.randf_range(60.0, 100.0))
	place.put(&"cart_small_broken", 5.6, 6.0, place.rng.randf_range(0.0, 90.0))
	place.put(&"trough", 10.6, 2.4, 80.0)
	place.field_wall(Vector2(-3.0, 9.8), Vector2(5.0, 10.6))
	place.put(&"sacks_burst", 1.2, 3.0, 20.0)


## Three storeys for an engine that was taken away: only its walls, and the
## beam it moved.
static func _engine_house(place: KitPlace) -> void:
	_stand(place, HamletTall.engine_house(place), 0.0, -3.0, 0.0)
	place.put(&"beam", 1.0, 4.6, 24.0, Vector3(6.0, 0.55, 0.5))
	place.put(&"barrel_down", -4.6, 4.4, 30.0)
	place.put(&"rubble_heap", 7.4, 2.6, 40.0)
	place.put(&"rubble", -7.2, -3.0, 80.0)
	place.field_wall(Vector2(-8.6, 8.0), Vector2(-1.0, 9.0))


## Up on its stones, and what stood ready to be loaded.
static func _granary(place: KitPlace) -> void:
	HamletTall.loft(place, -3.4, -1.6, 0.0)
	place.put(&"crate", -2.0, 2.6, 10.0)
	place.put(&"barrel", 2.6, 2.4, 0.0)
	place.put(&"sacks_burst", -4.8, 2.6, 30.0)
	place.put(&"cart_big", 5.0, -2.4, place.rng.randf_range(60.0, 120.0))
	place.field_wall(Vector2(-7.6, 6.0), Vector2(1.0, 6.4))


## Where the whole country met: long and high, its gables in steps.
static func _hall(place: KitPlace) -> void:
	_stand(place, HamletTall.hall(place), 0.0, -2.4, 0.0)
	place.put(&"bench", -3.0, 3.4, 4.0)
	place.put(&"bench", 3.6, 3.8, -30.0)
	place.field_wall(Vector2(-9.0, 7.4), Vector2(-1.8, 8.0))
	place.field_wall(Vector2(1.8, 8.0), Vector2(8.6, 7.4))
	place.put(&"gate_stone", -1.4, 8.0)
	place.put(&"gate_stone", 1.4, 8.0)
