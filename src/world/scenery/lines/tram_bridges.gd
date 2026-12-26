class_name TramBridges
extends RefCounted
## The viaducts and low bridges of one tramway: finds where it needs them and
## builds them bay by bay, with an arch or two gone.

## Shorter ways have no room for a bridge, m.
const BRIDGED_LEAST: float = 40.0
const BAYS_PER_STEP: int = 4
## A wagon or a water stand keeps so far from a bridge, m.
const OFF_BRIDGE: float = 9.0
## How far to the side of the line the heaps lie in the gap after a pier that
## has lost its arch, and in the gap before one, m: where a single arch is gone
## those are the same gap, and what fell spreads out to both sides.
const FALLS_ASIDE: Array[Array] = [[0.4], [-3.1, 3.4]]

var all: Array[SceneryViaduct] = []
var burn: float

var _next: int = 0
## What each bay of the bridge in hand is, whether it is turned round, and how
## high.
var _bays: Array[StringName] = []
var _turned: PackedByteArray = PackedByteArray()
var _highs: PackedFloat32Array = PackedFloat32Array()


func _init(how_burnt: float) -> void:
	burn = how_burnt


## Whether the line is up on one of them at `at`.
func carry(at: Vector2) -> bool:
	for bridge: SceneryViaduct in all:
		if bridge.holds(at):
			return true
	return false


## Whether `at` is well away from all of them.
func are_off(at: Vector2) -> bool:
	for bridge: SceneryViaduct in all:
		var share: float = (at - bridge.start).dot(bridge.along)
		if share > -OFF_BRIDGE and share < bridge.count * SceneryViaduct.BAY + OFF_BRIDGE:
			return false
	return true


## Looks for a hollow and for dips on the way from `a` to `b`, if that runs
## along x or z.
func find_on(line: SceneryLine, a: Vector2, b: Vector2) -> void:
	var way: Vector2 = b - a
	if absf(way.x) > 0.01 and absf(way.y) > 0.01:
		return
	var along: Vector2 = way.sign()
	var rim: float = SceneryTramway.ROUNDED_MOST * 0.2
	if way.length() < rim * 2.0 + BRIDGED_LEAST:
		return
	# On the grid of 8 m, whichever way it runs.
	var from: Vector2 = a + along * rim
	var first: float = ceilf(from.dot(along) / SceneryViaduct.BAY) * SceneryViaduct.BAY
	from += along * (first - from.dot(along))
	var bays: int = floori((b - along * rim - from).dot(along) / SceneryViaduct.BAY)
	var heights: PackedFloat32Array = PackedFloat32Array()
	for index: int in bays + 1:
		heights.append(line.land.height(from + along * SceneryViaduct.BAY * index))
	var great: SceneryViaduct = SceneryViaduct.find(
		from, along, heights, line.rules.viaduct_least, line.rules.viaduct_most,
		line.rules.viaduct_bays
	)
	if great != null and _is_free(line, great):
		great.is_arched = true
		all.append(great)
	var small: SceneryViaduct = SceneryViaduct.find(
		from, along, heights, line.rules.bridge_least, line.rules.bridge_most, line.rules.bridge_bays
	)
	if small != null and _is_free(line, small):
		all.append(small)


func _is_free(line: SceneryLine, bridge: SceneryViaduct) -> bool:
	for other: SceneryViaduct in all:
		var apart: float = (bridge.start - other.start).dot(other.along) / SceneryViaduct.BAY
		if apart < other.count + 3 and apart > -bridge.count - 3:
			return false
	for index: int in bridge.count:
		var at: Vector2 = bridge.start + bridge.along * SceneryViaduct.BAY * (index + 0.5)
		var top: float = bridge.deck_at(index) + 1.0 - line.land.height(at)
		if not line.land.allows(at, 4.4, top, LineLand.SOLID):
			return false
	return true


## Does a few bays. Returns whether those were the last.
func build(line: SceneryLine) -> bool:
	var before: int = 0
	for bridge: SceneryViaduct in all:
		if _next < before + bridge.count:
			if _next == before:
				_plan_breaks(line, bridge)
			var first: int = _next - before
			for index: int in range(first, mini(first + BAYS_PER_STEP, bridge.count)):
				_put_bay(line, bridge, index)
				_next += 1
			return false
		before += bridge.count
	return true


func _plan_breaks(line: SceneryLine, bridge: SceneryViaduct) -> void:
	_bays.clear()
	_highs.clear()
	_turned.resize(bridge.count)
	_turned.fill(0)
	for index: int in bridge.count:
		var at: Vector2 = bridge.start + bridge.along * SceneryViaduct.BAY * (index + 0.5)
		var high: float = maxf(bridge.deck_at(index + 0.5) - line.land.height(at), 0.5)
		_highs.append(ceilf(high / SceneryViaduct.HEIGHT_STEP) * SceneryViaduct.HEIGHT_STEP)
		if bridge.is_arched:
			var is_high: bool = high >= SceneryViaduct.ARCH_LEAST
			_bays.append(&"viaduct_bay" if is_high else &"viaduct_wall")
		else:
			_bays.append(&"plate_bay" if high > 1.6 else &"viaduct_wall")
	if not bridge.is_arched:
		return
	for index: int in bridge.count:
		if _bays[index] != &"viaduct_bay":
			continue
		var has_before: bool = index > 0 and _bays[index - 1] != &"viaduct_wall"
		var has_after: bool = index + 1 < bridge.count and _bays[index + 1] == &"viaduct_bay"
		if not has_before and not has_after:
			_bays[index] = &"viaduct_wall"
		elif not has_before or not has_after:
			_bays[index] = &"viaduct_abutment"
			_turned[index] = 0 if has_after else 1
	_break(line, bridge)


## One or two arches side by side have fallen, somewhere off the middle.
func _break(line: SceneryLine, bridge: SceneryViaduct) -> void:
	var gone: int = line.draw.randi_range(1, line.rules.fallen_arches)
	var share: float = line.draw.randf_range(0.25, 0.75)
	var inner: PackedInt32Array = PackedInt32Array()
	for index: int in range(1, bridge.count - 1):
		if _bays[index] == &"viaduct_bay" and _bays[index + 1] == &"viaduct_bay":
			inner.append(index)
	if inner.size() < gone + 1:
		return
	var first: int = inner[clampi(floori(share * inner.size()), 0, inner.size() - gone)]
	if _bays[first + gone] != &"viaduct_bay":
		return
	_bays[first] = &"viaduct_end"
	_bays[first + gone] = &"viaduct_end"
	_turned[first + gone] = 1
	for index: int in range(first + 1, first + gone):
		_bays[index] = &"viaduct_stump"


func _put_bay(line: SceneryLine, bridge: SceneryViaduct, index: int) -> void:
	var at: Vector2 = bridge.start + bridge.along * SceneryViaduct.BAY * (index + 0.5)
	var deck: float = bridge.deck_at(index + 0.5)
	var way: Vector2 = bridge.along * (-1.0 if _turned[index] == 1 else 1.0)
	var module: StringName = _bays[index]
	var usual: Vector3 = SceneryKit.usual_size(module)
	var high: float = _highs[index]
	var variety: int = line.draw.randi() % 3
	var lost: float = line.draw.randf_range(0.35, 0.75)
	if module == &"viaduct_stump":
		high = maxf(roundf(high * lost), 3.0)
		deck = line.land.height(at) + high
	line.put(
		module, Transform3D(SceneryLine.facing(way), Vector3(at.x, deck - high, at.y)),
		Vector3(usual.x, high, usual.z), variety, burn * 0.5
	)
	for part: float in [-3.0, 0.0, 3.0]:
		line.take(at + bridge.along * part, 2.6)
	if module == &"viaduct_end":
		line.put(
			&"rail_hanging", Transform3D(
				SceneryLine.facing(way), Vector3(at.x + way.x * 0.5, deck, at.y + way.y * 0.5)
			), Vector3.ONE, variety, burn
		)
		var gap: Vector2 = at + way * SceneryViaduct.BAY * 0.5
		for aside: float in FALLS_ASIDE[_turned[index]]:
			_put_fall(line, gap + bridge.along.orthogonal() * aside, bridge.along)
	elif module == &"viaduct_stump" and _bays[index + 1] == &"viaduct_stump":
		_put_fall(line, at + bridge.along * SceneryViaduct.BAY * 0.5, bridge.along)
	if module == &"viaduct_stump":
		return
	for part: float in [-0.25, 0.25]:
		if line.draw.randf() < 0.14 or (module == &"viaduct_end" and part * way.dot(bridge.along) > 0.0):
			continue
		var foot: Vector2 = at + bridge.along * SceneryViaduct.BAY * part
		line.put(
			&"tram_deck", Transform3D(SceneryLine.facing(bridge.along), Vector3(foot.x, deck, foot.y)),
			Vector3.ONE, variety, burn
		)


func _put_fall(line: SceneryLine, at: Vector2, along: Vector2) -> void:
	var place: Vector2 = line.land.nearest(at, SceneryViaduct.FALL_REACH)
	# Between two piers, never through one.
	if line.land.allows(place, SceneryViaduct.FALL_REACH, 1.0, LineLand.SOLID):
		line.put(
			&"viaduct_fall", Transform3D(SceneryLine.facing(along), line.land.foot(place)), Vector3.ONE,
			line.draw.randi() % 2, burn * 0.4, SceneryViaduct.FALL_REACH
		)
