class_name HamletHouse
extends RefCounted
## One house put together out of bays, so many long and always two deep: a row
## of numbers, and pieces() that makes a place's pieces of them. A house has
## one end where most of it still stands, with the hearth and the chimney, and
## falls away from there. `hand` 1: that end is toward -x, and -1: toward +x.
## Its front is +z.
##
## A house that is open has two ways out at least WAY_OUT wide, whatever has
## happened to it; one that is shut is one block.

enum State { SHUT, OPEN, RUIN, CORNER }

const BAY: float = KitHamletBay.BAY
const STOREY: float = KitHamletBay.STOREY
const THICK: float = KitHamletBay.THICK
## Half of how deep every house is, and the middle of its long walls, m.
const HALF_DEEP: float = BAY + THICK
const WALL: float = HALF_DEEP - THICK * 0.5
const WAY_OUT: float = 2.0
## How far the slates reach past the wall at the eaves and over the gables, m.
const EAVE: float = 0.25
const VERGE: float = 0.1
## How far a chimney goes down into the gable it stands on, m.
const INTO_GABLE: float = 0.75
## A bay on the upper floor has a window as often as this, and one below.
## These bays of the back of a home have no window below: things stand there.
const BLIND: Array[int] = [0, 2]
const LIT: Vector2 = Vector2(0.72, 0.55)

var bays: int = 3
var storeys: int = 2
var state: State = State.SHUT
var hand: int = 1
## How high the roof climbs over the eaves, m.
var rise: float = 3.0
var has_flags: bool = false
var has_steps: bool = false
var has_chimney: bool = true
var has_porch: bool = false
## Whether anybody ever lived in it: a barn has neither hearth nor floor.
var is_home: bool = true
## Whether it was left so long ago that no side of its roof is whole.
var is_old: bool = false
var stone: int = 0
var burn: float = 0.1

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _all: Array[SceneryPiece] = []
var _stones: HamletStones


func _init(from_seed: int) -> void:
	rng.seed = from_seed


func half_long() -> float:
	return bays * BAY * 0.5


## All of it, its middle at the origin. A piece of the house itself has 0 for
## its building; what stands in it stands on its own ground.
func pieces() -> Array[SceneryPiece]:
	_all = []
	_stones = HamletStones.new(self)
	if state == State.SHUT:
		_shut()
	else:
		_open()
	_stones.fallen()
	# It holds the house and the house holds it.
	_stones = null
	return _all


func _shut() -> void:
	var high: float = storeys * STOREY
	put(
		&"house_shut", Vector3.ZERO, 0.0, Vector3(half_long() * 2.0, high, HALF_DEEP * 2.0), luck()
	)
	for x: float in [-1.0, 1.0]:
		_gable(x, 1.0)
		for z: float in [-1.0, 1.0]:
			_stones.corner(x, z)
	_roof(0.0, half_long() * 2.0, 1.0, false)
	_roof(0.0, half_long() * 2.0, -1.0, false)
	put(
		&"roof_ridge", Vector3(0.0, high + rise + 0.07, 0.0), 0.0,
		Vector3(half_long() * 2.0 + VERGE * 2.0, 0.2, 0.4)
	)
	if has_porch:
		put(&"house_porch", Vector3(0.0, 0.0, HALF_DEEP + 0.75))


func _open() -> void:
	# So many bays of the front and of the back still stand to the eaves.
	var keep: Vector2i = Vector2i(bays, bays)
	if state == State.OPEN and bays > 3:
		keep = Vector2i.ONE * (bays - rng.randi_range(0, 1))
	elif state == State.RUIN:
		keep = Vector2i(rng.randi_range(1, 2), rng.randi_range(1, bays - 1))
	elif state == State.CORNER:
		keep = Vector2i(rng.randi_range(0, 1), rng.randi_range(1, 2))
	var is_closed: bool = keep.x == bays and keep.y == bays
	# The two ways out: one in front, one at the back or through the far end.
	# Never in the last bay of a wall, where the end wall takes a part of it.
	var front: int = [1, bays - 2][rng.randi() % 2] if state == State.OPEN else mini(1, bays - 1)
	var back: int = [1, maxi(bays - 2, 1) if bays != 4 else 1][rng.randi() % 2] if is_closed else -1
	_long_wall(1.0, keep.x, front)
	_long_wall(-1.0, keep.y, back)
	if keep.x == 0:
		_fill_corner(storeys - 1)
	_near_end()
	_far_end(is_closed)
	if state == State.OPEN:
		var long: float = keep.x * BAY + (0.0 if not is_closed else VERGE)
		_roof(-half_long() + long * 0.5, long, 1.0, true)
		if rng.randf() < 0.75:
			_roof(-half_long() + long * 0.5, long, -1.0, rng.randf() < 0.7 or is_old)
	if is_home:
		HamletRooms.furnish(self, mini(keep.x, keep.y))


## The front (`side` 1) or the back: `keep` bays to the eaves, then one storey
## less with each; `gap`: the bay that is a way out, or -1.
func _long_wall(side: float, keep: int, gap: int) -> void:
	var door: int = rng.randi_range(0, bays - 1) if side > 0.0 and is_home else -1
	for index: int in bays:
		var left: int = storeys if index < keep else maxi(storeys - 1 - (index - keep), 0)
		var at: Vector3 = Vector3((index + 0.5) * BAY - half_long(), 0.0, side * WALL)
		if index == gap and left == 0:
			_rubble(at)
			continue
		var yaw: float = 0.0 if side > 0.0 else 180.0
		if left == 0:
			if state != State.CORNER or rng.randf() < 0.6:
				_bay(&"bay_low", at, yaw, 0.0)
			continue
		var below: StringName = &"bay_window" if rng.randf() < LIT.y else &"bay"
		if index == gap:
			below = &"bay_cart"
		elif index == door:
			below = &"bay_door"
		elif is_home and side < 0.0 and index in BLIND:
			# From the stair or the dresser one would climb into a window.
			below = &"bay"
		_bay(below, at, yaw, 0.0)
		_stones.leave_room(index, side, 0, below)
		for storey: int in range(1, left):
			var above: StringName = &"bay_window_up" if rng.randf() < LIT.x else &"bay_up"
			_bay(above, at, yaw, storey)
			_stones.leave_room(index, side, storey, above)
		if index >= keep:
			_bay(&"bay_torn_up", at, yaw, left)


## The end that still stands, with its gable.
func _near_end() -> void:
	for z: float in [-1.0, 1.0]:
		for storey: int in storeys:
			var module: StringName = &"bay" if storey == 0 else &"bay_up"
			if rng.randf() < 0.3 and (storey > 0 or not is_home):
				module = &"bay_window" if storey == 0 else &"bay_window_up"
			_bay(module, Vector3(THICK * 0.5 - half_long(), 0.0, z * BAY * 0.5), -90.0, storey)
		_stones.corner(-1.0, z)
	var left: float = 1.0
	if state == State.RUIN:
		left = [1.0, 1.0, 0.6][rng.randi() % 3]
	_gable(-1.0, left)


## The dressed stones of a corner are only a skin: where the front has come down
## to the last bay, `from` storeys up, there is a stump of its wall behind them.
func _fill_corner(from: int) -> void:
	for storey: int in range(from, storeys):
		put(
			&"bay" if storey == 0 else &"bay_up",
			Vector3(THICK * 0.5 - half_long(), storey * STOREY, WALL), 0.0,
			Vector3(THICK, STOREY, THICK)
		)


## The other end: as good as the near one, or half fallen with a way out.
func _far_end(is_closed: bool) -> void:
	var x: float = half_long() - THICK * 0.5
	if is_closed:
		for z: float in [-1.0, 1.0]:
			for storey: int in storeys:
				var is_lit: bool = rng.randf() < 0.35 and (z > 0.0 or not is_home)
				var module: StringName = &"bay_window" if is_lit else &"bay"
				if storey > 0:
					module = &"bay_window_up" if is_lit else &"bay_up"
				_bay(module, Vector3(x, 0.0, z * BAY * 0.5), 90.0, storey)
			_stones.corner(1.0, z)
		_gable(1.0, [1.0, 1.0, 0.6, 0.3][rng.randi() % 4])
		return
	# The way out lies toward the back, as the one in front is by the corner.
	_rubble(Vector3(x, 0.0, -BAY * 0.5))
	if state == State.OPEN or rng.randf() < 0.4:
		_bay(&"bay", Vector3(x, 0.0, BAY * 0.5), 90.0, 0.0)
		_bay(&"bay_torn_up", Vector3(x, 0.0, BAY * 0.5), 90.0, 1.0)
	else:
		_bay(&"bay_low", Vector3(x, 0.0, BAY * 0.5), 90.0, 0.0)


func _roof(x: float, long: float, side: float, is_torn: bool) -> void:
	var module: StringName = &"flagged" if has_flags else &"slated"
	var steep: float = rise / HALF_DEEP
	var run: float = HALF_DEEP + EAVE
	var number: int = luck() % 4
	if is_torn:
		module = &"flagged_torn" if has_flags else &"slated_torn"
		# It has slid off at the end that has fallen.
		number += 0 if side * hand > 0.0 else KitWork.SHAPES / 2
	put(
		module, Vector3(x, storeys * STOREY - EAVE * steep, side * run * 0.5),
		0.0 if side > 0.0 else 180.0,
		Vector3(long + (0.0 if is_torn else VERGE * 2.0), run * steep, run), number
	)


## What is left of a gable, and of the chimney on it if all of it is.
func _gable(side: float, left: float) -> void:
	var x: float = side * (half_long() - THICK * 0.5)
	var top: float = storeys * STOREY
	var module: StringName = &"gable"
	if has_steps:
		module = &"gable_stepped"
	elif left < 1.0:
		module = &"gable_cut" if left > 0.5 else &"gable_low"
	var high: float = rise + (0.75 if has_steps else 0.0)
	put(
		module, Vector3(x, top, 0.0), 90.0 * side, Vector3(HALF_DEEP * 2.0, high, THICK), luck()
	)
	if has_chimney and left == 1.0 and (side < 0.0 or bays > 3):
		put(
			&"chimney_short", Vector3(x, top + rise - INTO_GABLE, 0.0), 90.0 * side, Vector3.ONE,
			luck()
		)


## A bay `storey` floors up. The stones of the photo run on from the one
## before it.
func _bay(module: StringName, at: Vector3, yaw: float, storey: float) -> void:
	var number: int = luck()
	var size: Vector3 = Vector3(BAY, STOREY, THICK)
	if module == &"bay_low" or module == &"bay_torn_up":
		# The lower end is the one further from where the house still stands.
		size.y = 0.9 if module == &"bay_low" else 1.6
		var is_seen_right: bool = (yaw == 0.0) == (hand > 0)
		number = number % 4 + (0 if is_seen_right else KitWork.SHAPES / 2)
	elif absf(yaw) != 90.0:
		var index: int = floori((at.x * hand + half_long()) / BAY)
		number = KitHamletWalls.phase_of(index if yaw == 0.0 else bays - 1 - index, number)
	put(module, Vector3(at.x, storey * STOREY, at.z), yaw, size, number)


## Where a wall has come down one walks over what is left of it.
func _rubble(at: Vector3) -> void:
	put(
		&"rubble", at, rng.randf_range(-20.0, 20.0) + (90.0 if absf(at.z) < WALL - 0.1 else 0.0),
		Vector3(2.4, 0.28, 1.8), luck(), false
	)


func luck() -> int:
	return rng.randi() % KitWork.SHAPES


## Puts a module down as if the end that stands were toward -x, and turns it
## round if it is not.
func put(
	module: StringName, at: Vector3, yaw: float = 0.0, size: Vector3 = Vector3.ONE,
	number: int = 0, is_house: bool = true
) -> void:
	var there: Vector3 = Vector3(at.x * hand, at.y, at.z)
	var turned: float = yaw
	if hand < 0 and absf(fposmod(yaw, 180.0) - 90.0) < 45.0 and module != &"quoins":
		turned = -yaw
	var piece: SceneryPiece = SceneryPiece.make(
		module, Transform3D(Basis(Vector3.UP, deg_to_rad(turned)), there), size,
		stone * KitWork.SHAPES + number, burn, 1.0
	)
	piece.building = 0 if is_house else -1
	_all.append(piece)
