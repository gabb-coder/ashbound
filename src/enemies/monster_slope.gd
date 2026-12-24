class_name MonsterSlope
extends RefCounted
## How a four-legged body lies along the ground it stands on: its spine
## follows the hill from its haunches to its chest, and it leans part of the
## way over on a hill that falls away to its side.
##
## It is worked out from where the body stands and which way it faces, and
## from the height of the land there (TerrainGenerator), and from nothing
## else. So every peer that has the animal at the same place leans it the
## same way, whether or not it has that ground loaded, and the hitboxes the
## host rewinds are those its shooter saw. The land is exactly level under
## the arena, where nothing leans; a body standing on something well above
## the land (a floor, a wall) stands level too.

var _pose: MonsterPoseSettings
## What lay() tilts, and how each stands on level ground, in the root's space.
var _parts: Array[Node3D] = []
var _upright: Array[Transform3D] = []
var _laid: Basis = Basis.IDENTITY
## The last place worked out, and what it gave: how far the ground rises
## ahead, and to the right, as an angle in radians.
var _of: TerrainGenerator
var _at: Vector3 = Vector3.INF
var _yaw: float = 0.0
var _lean: Vector2 = Vector2.ZERO


## `parts` are the root's children that lay() is to tilt.
func _init(pose: MonsterPoseSettings, parts: Array[Node3D] = []) -> void:
	_pose = pose
	_parts = parts
	for part: Node3D in parts:
		_upright.append(part.transform)


## Lays the parts along the ground under a body at `root` (canonical) facing
## `yaw`; returns the turn that does it, as basis_at() has it.
func lay(root: Vector3, yaw: float) -> Basis:
	var lies: Basis = basis_at(root, yaw)
	if lies != _laid:
		_laid = lies
		for index: int in _parts.size():
			_parts[index].transform = Transform3D(lies, Vector3.ZERO) * _upright[index]
	return lies


## The turn that lays a body at `root` (canonical) facing `yaw` along the
## ground, in the root's own space. It leans `side_share` (0 to 1) of the way
## over to the side; left out, slope_side_share.
func basis_at(root: Vector3, yaw: float, side_share: float = -1.0) -> Basis:
	var lean: Vector2 = _lean_at(root, yaw)
	if lean == Vector2.ZERO:
		return Basis.IDENTITY
	var share: float = side_share if side_share >= 0.0 else _pose.slope_side_share
	return Basis(Vector3.BACK, lean.y * share) * Basis(Vector3.RIGHT, lean.x)


func _lean_at(root: Vector3, yaw: float) -> Vector2:
	var land: TerrainGenerator = null
	if ChunkManager.active != null:
		land = ChunkManager.active.generator
	if land == _of and root == _at and yaw == _yaw:
		return _lean
	_of = land
	_at = root
	_yaw = yaw
	_lean = Vector2.ZERO
	if land == null or not root.is_finite():
		return _lean
	if land.settings.pad.has_point(Vector2(root.x, root.z)):
		return _lean
	var above: float = root.y - land.height_at(root.x, root.z)
	var share: float = 1.0 - smoothstep(_pose.slope_leaves_from, _pose.slope_leaves_by, above)
	if share <= 0.0:
		return _lean
	var ahead: Vector3 = MonsterMotor.forward_of(yaw)
	var right: Vector3 = Vector3(-ahead.z, 0.0, ahead.x)
	var most: float = deg_to_rad(_pose.slope_most)
	_lean = share * Vector2(
		clampf(_rise(land, root, ahead, _pose.slope_fore, _pose.slope_hind), -most, most),
		clampf(_rise(land, root, right, _pose.slope_side, _pose.slope_side), -most, most)
	)
	return _lean


## How steeply the land climbs along `way` between `behind` m behind `root`
## and `ahead` m ahead of it, radians.
static func _rise(
	land: TerrainGenerator, root: Vector3, way: Vector3, ahead: float, behind: float
) -> float:
	var from: Vector3 = root - way * behind
	var to: Vector3 = root + way * ahead
	return atan2(land.height_at(to.x, to.z) - land.height_at(from.x, from.z), ahead + behind)
