class_name YardReach
extends RefCounted
## Looks for spots in the yard where a player can be and no animal can get at
## him: on top of something he can climb, step by step, or on the ground where
## the way in is too narrow for them. It looks at what the yard is built of and
## at the level's own blocks alike, since one leads onto the other. Works from
## the boxes and the player's own numbers; it is a little more able than a
## player with a keyboard is.

const PLAYER: PlayerMovementSettings = preload("res://src/player/default_movement_settings.tres")
const BODY_RADIUS: float = 0.4
## A jump pressed again in the air climbs from as high as the first one took
## him: so much above what he stands on he gets over an edge, m.
static var CLIMB: float = (
	PLAYER.jump_height + PLAYER.vault_max_height + VaultProbe.HEIGHT_MARGIN
)
## How far from the middle of his body an edge may be, m.
static var ARM: float = BODY_RADIUS + PLAYER.vault_reach
## How far in from the ends of a top it is looked at, and how far apart, m.
const SAMPLE: float = 0.5
## An animal's feet get this near to where he stands, across the ground, and
## he stands no higher above them than YardCase.OUT_OF_REACH, or he is safe
## from it: the rake's reach and his own radius, m.
const BITE: float = 2.0
## How high over its feet an animal's jaws are, and where on him they look, m.
const JAWS: float = 1.1
const ON_HIM: float = 0.5
## Nobody leaps this far across the ground, m, whatever he falls.
const FURTHEST_LEAP: float = 12.0
## Nothing of the yard is looked at further from a box than this, m.
const ROUND_SOLIDS: float = 2.5

## One box somebody could stand on.
class Top:
	var name: String
	var spots: PackedVector3Array = PackedVector3Array()
	var middle: Vector3 = Vector3.ZERO
	## The run-up it gives, m.
	var length: float = 0.0
	var by: String = ""

var _case: YardCase
var _solids: Array[ScenerySolid]
## The level's own blocks: their collision is a skin, and empty inside.
var _blocks: Array[CSGBox3D] = []
var _room: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D


func _init(case: YardCase) -> void:
	_case = case
	_solids = case.solids()
	_space = case.level.get_world_3d().direct_space_state
	for node: Node in case.level.find_children("*", "CSGBox3D", true, false):
		if (node as CSGBox3D).name != &"Ground":
			_blocks.append(node)
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = BODY_RADIUS
	body.height = PLAYER.stand_height
	_room.shape = body
	_room.collision_mask = PhysicsLayers.WORLD


## What the level's own blocks are called.
func block_names() -> PackedStringArray:
	var called: PackedStringArray = PackedStringArray()
	for block: CSGBox3D in _blocks:
		called.append(block.name)
	return called


## Each box that can be climbed onto with a spot where nothing reaches him.
func safe_perches() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for top: Top in reachable_tops():
		for spot: Vector3 in top.spots:
			if is_walked(spot) and not is_threatened(spot):
				found.append("%s, by way of %s: safe at %s" % [top.name, top.by, spot])
				break
	return found


## Every top somebody can get onto from the ground, one after another.
func reachable_tops() -> Array[Top]:
	var left: Array[Top] = []
	for solid: ScenerySolid in _solids:
		left.append(_top_of(solid, "the box %s at %s" % [solid.half * 2.0, solid.at.origin]))
	for block: CSGBox3D in _blocks:
		left.append(_top_of(_as_solid(block), block.name))
	left = left.filter(func(top: Top) -> bool: return not top.spots.is_empty())
	var reached: Array[Top] = []
	for top: Top in left.duplicate():
		if _lowest(top) <= CLIMB:
			top.by = "the ground"
			reached.append(top)
			left.erase(top)
	var next: int = 0
	while next < reached.size():
		for top: Top in left.duplicate():
			if _leads_to(reached[next], top):
				top.by = reached[next].name
				reached.append(top)
				left.erase(top)
		next += 1
	return reached


## Spots on the ground near the solids where a player fits and no animal can
## get at him, on a grid of `step` m.
func safe_ground(step: float) -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	var asked: Dictionary[Vector2i, bool] = {}
	for solid: ScenerySolid in _solids:
		if YardCase.span(solid).x > PLAYER.stand_height:
			continue
		var bounds: Rect2 = Rect2(solid.at.origin.x, solid.at.origin.z, 0.0, 0.0)
		for corner: Vector2 in YardCase.outline(solid):
			bounds = bounds.expand(corner)
		bounds = bounds.grow(ROUND_SOLIDS)
		for x: int in range(floori(bounds.position.x / step), ceili(bounds.end.x / step) + 1):
			for z: int in range(floori(bounds.position.y / step), ceili(bounds.end.y / step) + 1):
				asked[Vector2i(x, z)] = true
	for cell: Vector2i in asked:
		var spot: Vector3 = Vector3(cell.x * step, 0.0, cell.y * step)
		if is_walked(spot):
			if _has_room(spot) and not is_threatened(spot):
				found.append(spot)
	return found


## Whether `spot` (canonical) is within the ground the animals walk: what
## stands further out than that they do not come to at all, stones or none.
static func is_walked(spot: Vector3) -> bool:
	var at: Vector3 = Vector3(spot.x, 2.0, spot.z)
	return YardCase.SETTINGS.default_bounds.grow(-2.0).has_point(at)


## Whether an animal can stand where it bites a player whose feet are at
## `spot` (canonical).
func is_threatened(spot: Vector3) -> bool:
	if _is_bitten_from(_case.baker.closest_point(spot), spot):
		return true
	for reach: float in [BITE * 0.5, BITE * 0.9]:
		for turn: int in 8:
			var out: Vector3 = Vector3(reach, 0.0, 0.0).rotated(Vector3.UP, turn * TAU / 8.0)
			if _is_bitten_from(_case.baker.closest_point(spot + out), spot):
				return true
	return false


func _is_bitten_from(paws: Vector3, spot: Vector3) -> bool:
	if Vector2(paws.x - spot.x, paws.z - spot.z).length() > BITE:
		return false
	if spot.y - paws.y > YardCase.OUT_OF_REACH:
		return false
	return not WorldRay.is_blocked(_space, paws + Vector3.UP * JAWS, spot + Vector3.UP * maxf(
		ON_HIM, JAWS - spot.y
	))


func _has_room(feet: Vector3) -> bool:
	for block: CSGBox3D in _blocks:
		if _is_in(block, feet + Vector3.UP * ON_HIM):
			return false
	_room.transform = Transform3D(
		Basis.IDENTITY, feet + Vector3.UP * (PLAYER.stand_height * 0.5 + PLAYER.vault_clearance)
	)
	return _space.intersect_shape(_room, 1).is_empty()


## Whether a body whose upright goes through `point` is in `block`, or half in
## it: the skin of a block is not met by who stands astride it.
func _is_in(block: CSGBox3D, point: Vector3) -> bool:
	var half: Vector3 = block.size * 0.5
	var at: Vector3 = block.global_transform.affine_inverse() * point
	return at.distance_to(at.clamp(-half, half)) < BODY_RADIUS * 0.9


## The upper face of `solid` with the spots on it where a body fits; none when
## it is too steep to stand on.
func _top_of(solid: ScenerySolid, called: String) -> Top:
	var top: Top = Top.new()
	top.name = called
	for axis: int in 3:
		var up: Vector3 = solid.at.basis[axis] * signf(solid.at.basis[axis].y)
		if up.y < PLAYER.get_min_floor_normal_y():
			continue
		var a: Vector3 = solid.at.basis[(axis + 1) % 3]
		var b: Vector3 = solid.at.basis[(axis + 2) % 3]
		var middle: Vector3 = solid.at.origin + up * solid.half[axis]
		var across: Vector2 = Vector2(solid.half[(axis + 1) % 3], solid.half[(axis + 2) % 3])
		top.middle = middle
		top.length = across.length() * 2.0
		for i: int in _steps(across.x):
			for j: int in _steps(across.y):
				var spot: Vector3 = (
					middle + a * _along(i, across.x) + b * _along(j, across.y)
				)
				if _has_room(spot):
					top.spots.append(spot)
	return top


## Of `block` only where it stands counts here, not what it is made of.
static func _as_solid(block: CSGBox3D) -> ScenerySolid:
	var placed: Transform3D = block.global_transform
	placed.origin = WorldOrigin.to_world(placed.origin)
	return ScenerySolid.make(placed, block.size * 0.5, null)


static func _steps(half: float) -> int:
	return ceili(2.0 * half / SAMPLE) + 1


static func _along(index: int, half: float) -> float:
	return lerpf(-half, half, float(index) / (_steps(half) - 1))


static func _lowest(top: Top) -> float:
	var lowest: float = INF
	for spot: Vector3 in top.spots:
		lowest = minf(lowest, spot.y)
	return lowest


static func _leads_to(from: Top, to: Top) -> bool:
	var apart: float = Vector2(to.middle.x - from.middle.x, to.middle.z - from.middle.z).length()
	if apart - (from.length + to.length) * 0.5 > FURTHEST_LEAP:
		return false
	for a: Vector3 in from.spots:
		for b: Vector3 in to.spots:
			if Vector2(b.x - a.x, b.z - a.z).length() <= _leap(b.y - a.y, from.length):
				return true
	return false


## How far off an edge may be that is `rise` m higher, after a run-up of
## `run` m: he keeps his speed while he goes up and until he is so low that he
## no longer gets over it. Negative for never.
static func _leap(rise: float, run: float) -> float:
	var fall: float = CLIMB - rise
	if fall < 0.0:
		return -1.0
	var quick: float = minf(PLAYER.walk_speed, sqrt(2.0 * PLAYER.acceleration * run))
	quick = minf(PLAYER.sprint_speed, sqrt(quick * quick + 2.0 * PLAYER.sprint_acceleration * run))
	var up: float = PLAYER.get_jump_speed() / PLAYER.gravity
	return ARM + quick * (up + sqrt(2.0 * fall / PLAYER.gravity))
