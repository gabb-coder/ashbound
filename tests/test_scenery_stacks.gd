extends SceneryCase
## What lies on others in a place (the upper beds of a tor, a gable, a rick's
## frame) goes up and down with what bears it on any slope its rule allows, and
## with nothing that merely stands near.

const SLOPE_SEED: int = 1
## Of each kind and state so many places are looked at, out of the first so
## many.
const PLACES_EACH: int = 3
const NUMBERS: int = 120
## Shares of the steepest ground a kind may be given.
const SHARES: Array[float] = [0.5, 1.0]
const WAYS: int = 8
## Closer than this two pieces touch, m; and on a slope they may be this much
## further apart.
const TOUCH: float = 0.03
const LOOSENED: float = 0.05
## What hangs in a tree hangs on its branches, which are not solid and reach
## this far out from what is, m.
const BRANCHES: float = 0.4
const ROUNDS_TO: float = 0.001


## Ground that rises evenly one way.
class Slope:
	extends TerrainGenerator
	var rise: Vector2 = Vector2.ZERO

	func _init() -> void:
		super(TERRAIN, SLOPE_SEED)

	func ground_height(x: float, z: float) -> float:
		return rise.x * x + rise.y * z

	func height_at(x: float, z: float) -> float:
		return ground_height(x, z)


## One place on level ground.
class Stack:
	extends RefCounted
	var name: String
	var kind: StringName
	var state: KitPlace.State
	var pieces: Array[SceneryPiece]
	## For each raised piece those it touches that stand or begin lower.
	var bearers: Dictionary[int, PackedInt32Array] = {}

	## How much higher or lower each piece is on `ground`, m, and the pieces
	## there in `there`.
	func settle(ground: Slope, there: Array[SceneryPiece]) -> PackedFloat32Array:
		for piece: SceneryPiece in pieces:
			there.append(piece.moved(Transform3D.IDENTITY))
		SceneryFooting.settle(there, Transform3D.IDENTITY, ground)
		var moved: PackedFloat32Array = PackedFloat32Array()
		for index: int in pieces.size():
			moved.append(there[index].at.origin.y - pieces[index].at.origin.y)
		return moved


static var _stacks: Array[Stack] = []


func before_all() -> void:
	if _stacks.is_empty():
		for kind: StringName in SceneryRecipes.kinds():
			_gather(kind)


func _gather(kind: StringName) -> void:
	var found: Dictionary[KitPlace.State, int] = {}
	for number: int in NUMBERS:
		var place: KitPlace = SceneryRecipes.begin(kind, number, number % 2 == 1)
		while place.build_more():
			pass
		if found.get(place.state, 0) >= PLACES_EACH:
			continue
		var stack: Stack = Stack.new()
		stack.name = "%s %d %s" % [kind, number, KitPlace.State.find_key(place.state)]
		stack.kind = kind
		stack.state = place.state
		stack.pieces = SceneryRecipes.finish(place)
		for index: int in stack.pieces.size():
			if _is_raised(stack.pieces[index]):
				stack.bearers[index] = _bearers(stack.pieces, index)
		if stack.bearers.is_empty():
			return
		found[place.state] = found.get(place.state, 0) + 1
		_stacks.append(stack)


func _is_raised(piece: SceneryPiece) -> bool:
	return piece.building < 0 and piece.at.origin.y > SceneryFooting.LIES_ON_OTHERS


## What a piece rests on or hangs from: what touches what is solid of it, or
## where nothing does, what is close to the box round all that is drawn of it (a
## hung block has its rope).
func _bearers(pieces: Array[SceneryPiece], index: int) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for by_drawing: bool in [false, true]:
		var own: Array[ScenerySolid] = _boxes(pieces[index])
		if by_drawing:
			own = [_box_round(pieces[index])]
		for other: int in pieces.size():
			var one: SceneryPiece = pieces[other]
			var near: float = BRANCHES if by_drawing and one.module == &"snag" else TOUCH
			if (
				one.building < 0 and not SceneryFoot.is_lying(one)
				and one.at.origin.y < pieces[index].at.origin.y - ROUNDS_TO
				and _gap(own, _boxes(one)) <= near
			):
				found.append(other)
		if not found.is_empty():
			break
	return found


func _boxes(piece: SceneryPiece) -> Array[ScenerySolid]:
	var solids: Array[ScenerySolid] = SceneryKit.solids(piece)
	return solids if not solids.is_empty() else ([_box_round(piece)] as Array[ScenerySolid])


## The box round all that is drawn of a piece.
func _box_round(piece: SceneryPiece) -> ScenerySolid:
	var points: PackedVector3Array = PackedVector3Array()
	var arrays: Dictionary[StringName, Array] = SceneryKit.arrays(piece)
	for material: StringName in arrays:
		points.append_array(arrays[material][Mesh.ARRAY_VERTEX])
	var bounds: AABB = AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points:
		bounds = bounds.expand(point)
	return ScenerySolid.make(
		piece.at.translated_local(bounds.get_center()), bounds.size * 0.5, KitWork.STONE
	)


## How far apart two lots of boxes are at the closest, m; less than nothing
## where they reach into each other.
func _gap(some: Array[ScenerySolid], others: Array[ScenerySolid]) -> float:
	var least: float = INF
	for one: ScenerySolid in some:
		for other: ScenerySolid in others:
			least = minf(least, _apart(one, other))
	return least


func _apart(one: ScenerySolid, other: ScenerySolid) -> float:
	var axes: Array[Vector3] = []
	for a: int in 3:
		axes.append_array([one.at.basis[a], other.at.basis[a]])
		for b: int in 3:
			var across: Vector3 = one.at.basis[a].cross(other.at.basis[b])
			if across.length_squared() > ROUNDS_TO:
				axes.append(across.normalized())
	var between: Vector3 = other.at.origin - one.at.origin
	var most: float = -INF
	for axis: Vector3 in axes:
		var reach: float = 0.0
		for a: int in 3:
			reach += absf(one.at.basis[a].dot(axis)) * one.half[a]
			reach += absf(other.at.basis[a].dot(axis)) * other.half[a]
		most = maxf(most, absf(between.dot(axis)) - reach)
	return most


## How steep the ground under a place of `kind` may be, as rise over run.
func _steepest(kind: StringName) -> float:
	for rule: SceneryKindRule in rules.kinds:
		if rule.kind == kind:
			var relief: float = rule.most_relief
			if relief <= 0.0:
				relief = (
					rules.poor_relief if rule.wish == SceneryKindRule.Wish.FLAT else rules.any_relief
				)
			return relief / (2.0 * SceneryRecipes.radius(kind))
	return SceneryOutbuilding.relief_for(kind, rules) / (2.0 * SceneryRecipes.radius(kind))


## Every way the ground may slope under a place of `kind`.
func _slopes(kind: StringName) -> Array[Slope]:
	var slopes: Array[Slope] = []
	for share: float in SHARES:
		for way: int in WAYS:
			var slope: Slope = Slope.new()
			slope.rise = Vector2.from_angle(TAU * way / WAYS) * _steepest(kind) * share
			slopes.append(slope)
	return slopes


func test_what_lies_on_others_goes_with_them() -> void:
	var count: int = 0
	var wrong: Dictionary[String, float] = {}
	var tors: Dictionary[KitPlace.State, bool] = {}
	for stack: Stack in _stacks:
		if stack.kind == &"tor":
			tors[stack.state] = true
		for slope: Slope in _slopes(stack.kind):
			var there: Array[SceneryPiece] = []
			var moved: PackedFloat32Array = stack.settle(slope, there)
			for index: int in stack.bearers:
				for bearer: int in stack.bearers[index]:
					count += 1
					var off: float = absf(moved[index] - moved[bearer])
					if off > ROUNDS_TO:
						var what: String = "%s: %s at %.2f on %s" % [
							stack.name, stack.pieces[index].module, stack.pieces[index].at.origin.y,
							stack.pieces[bearer].module,
						]
						wrong[what] = maxf(wrong.get(what, 0.0), off)
	gut.p("%d places, %d times one on another, apart: %s; on nothing: %s" % [
		_stacks.size(), count, wrong, _unborne()
	])
	assert_eq(tors.size(), KitPlace.State.size(), "a tor in every state")
	assert_gt(count, 5000)
	assert_eq(wrong.size(), 0, "came apart")


## Modules that touch nothing lower: they lie on the ground, but tipped.
func _unborne() -> Array[StringName]:
	var found: Array[StringName] = []
	for stack: Stack in _stacks:
		for index: int in stack.bearers:
			var module: StringName = stack.pieces[index].module
			if stack.bearers[index].is_empty() and not found.has(module):
				found.append(module)
	return found


func test_what_touches_on_level_ground_touches_on_a_slope() -> void:
	var count: int = 0
	var wrong: Dictionary[String, float] = {}
	for stack: Stack in _stacks:
		var pairs: Array[Vector2i] = _touching(stack.pieces)
		for slope: Slope in _slopes(stack.kind):
			var there: Array[SceneryPiece] = []
			stack.settle(slope, there)
			for pair: Vector2i in pairs:
				count += 1
				var gap: float = _gap(_boxes(there[pair.x]), _boxes(there[pair.y]))
				if gap > TOUCH + LOOSENED:
					var what: String = "%s: %s and %s" % [
						stack.name, there[pair.x].module, there[pair.y].module
					]
					wrong[what] = maxf(wrong.get(what, 0.0), gap)
	gut.p("%d times two that touch, apart: %s" % [count, wrong])
	assert_gt(count, 5000)
	assert_eq(wrong.size(), 0, "no longer touch")


## Those upright pieces that touch each other, by their numbers.
func _touching(pieces: Array[SceneryPiece]) -> Array[Vector2i]:
	var pairs: Array[Vector2i] = []
	for index: int in pieces.size():
		for other: int in index:
			if (
				not SceneryFoot.is_lying(pieces[index]) and not SceneryFoot.is_lying(pieces[other])
				and _gap(_boxes(pieces[index]), _boxes(pieces[other])) <= TOUCH
			):
				pairs.append(Vector2i(index, other))
	return pairs


## Without the trees round it that bear nothing of it a place stands as it does
## with them.
func test_a_tree_that_stands_near_bears_nothing() -> void:
	var trees: int = 0
	for stack: Stack in _stacks:
		var bare: Stack = Stack.new()
		var numbers: PackedInt32Array = PackedInt32Array()
		for index: int in stack.pieces.size():
			var bears: bool = stack.bearers.values().any(
				func(some: PackedInt32Array) -> bool: return some.has(index)
			)
			if stack.pieces[index].module == &"snag" and not bears:
				trees += 1
				continue
			numbers.append(index)
			bare.pieces.append(stack.pieces[index])
		if numbers.size() == stack.pieces.size():
			continue
		for slope: Slope in _slopes(stack.kind):
			var with_trees: PackedFloat32Array = stack.settle(slope, [])
			var without: PackedFloat32Array = bare.settle(slope, [])
			for index: int in numbers.size():
				if absf(with_trees[numbers[index]] - without[index]) > ROUNDS_TO:
					fail_test("%s: a tree moves %s" % [stack.name, bare.pieces[index].module])
					return
	assert_gt(trees, 5)
