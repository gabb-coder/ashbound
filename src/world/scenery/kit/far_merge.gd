class_name FarMerge
extends RefCounted
## Has shapes that stand close together become one, those first that add least to
## what is seen, until they are as few triangles as they may be (FarOutline). A
## little at a time.

## So many shapes are held against each other in one step, and so many lists of
## neighbours looked through.
const LOOKS_A_STEP: int = 72
const LISTS_A_STEP: int = 120
## Asking whether two are near at all is so much less work than holding them
## against each other.
const NEARS_A_LOOK: int = 8

var _settings: FarOutlineSettings
## null for one that another has taken in.
var _forms: Array[FarForm]
## For each of them those near it, by their numbers, and what each would cost.
## Numbers, since shapes that knew each other would never be let go of.
var _near: Array[Dictionary] = []
var _by_side: PackedInt32Array = PackedInt32Array()
var _triangles: int = 0
## No one of them may add more than this to be seen, m2.
var _most_cost: float = 0.0
var _next: int = 0
var _round: int = 0
var _is_sorted: bool = false


func _init(forms: Array[FarForm], settings: FarOutlineSettings) -> void:
	_forms = forms
	_settings = settings
	for form: FarForm in forms:
		_triangles += form.triangles()
		_most_cost += form.covers * settings.adds
		_near.append({})


## Does one small piece of the work. Returns whether they are at most `most`
## triangles, or none is left that may take another in.
func step(most: int) -> bool:
	if not _is_sorted:
		_sort()
		return false
	if _by_side.size() > 0:
		_find_near()
		return false
	var left: int = LISTS_A_STEP
	while left > 0 and _triangles > most and _round < _settings.rounds.size():
		var looks: int = _look_round(_next)
		left -= 1 + looks
		if looks > 0:
			continue
		_next += 1
		if _next == _forms.size():
			_next = 0
			_round += 1
	return _triangles <= most or _round >= _settings.rounds.size()


## Those that are left.
func forms() -> Array[FarForm]:
	return _forms.filter(func(form: FarForm) -> bool: return form != null)


func _sort() -> void:
	_by_side = in_order(PackedFloat32Array(
		_forms.map(func(form: FarForm) -> float: return form.bounds.position.x)
	))
	_is_sorted = true


## The places of `numbers`, that of the least one first.
static func in_order(numbers: PackedFloat32Array) -> PackedInt32Array:
	var pairs: PackedVector2Array = PackedVector2Array()
	for index: int in numbers.size():
		pairs.append(Vector2(numbers[index], index))
	pairs.sort()
	var order: PackedInt32Array = PackedInt32Array()
	for pair: Vector2 in pairs:
		order.append(int(pair.y))
	return order


## Goes through them from one side to the other.
func _find_near() -> void:
	var left: int = LOOKS_A_STEP * NEARS_A_LOOK
	while left > 0 and _next < _by_side.size():
		var one: int = _by_side[_next]
		var about: AABB = _forms[one].bounds.grow(_settings.near)
		for at: int in range(_next + 1, _by_side.size()):
			var other: int = _by_side[at]
			var there: AABB = _forms[other].bounds
			if there.position.x > about.end.x:
				break
			left -= 1
			if about.intersects(there):
				left -= NEARS_A_LOOK
				_hold(one, other)
		_next += 1
	if _next == _by_side.size():
		_by_side.clear()
		_next = 0


func _hold(one: int, other: int) -> void:
	var cost: float = _forms[one].cost_of(_forms[other], _settings)
	if cost < INF:
		_near[one][other] = cost
		_near[other][one] = cost


## Has `one` take in the cheapest, if it is cheap enough for this round. Returns
## how much work that was: none if it took nothing in.
func _look_round(one: int) -> int:
	var least: float = INF
	var which: int = -1
	for other: int in _near[one]:
		if _near[one][other] < least:
			least = _near[one][other]
			which = other
	if which < 0 or least > minf(_settings.rounds[_round], _most_cost):
		return 0
	return 1 + _take(one, which)


func _take(one: int, other: int) -> int:
	_triangles -= _forms[other].triangles()
	_forms[one].take(_forms[other])
	var about: Dictionary = _near[one]
	about.merge(_near[other])
	about.erase(one)
	about.erase(other)
	for index: int in _near[other]:
		_near[index].erase(other)
	_forms[other] = null
	_near[other] = {}
	_near[one] = {}
	for index: int in about:
		_near[index].erase(one)
		_hold(one, index)
	return about.size()
