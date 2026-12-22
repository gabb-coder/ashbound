class_name MonsterPaws
extends RefCounted
## Where a monster's four paws are. Each is put down where it lands and
## stays there until it lifts. While the body goes anywhere, turning on the
## spot included, MonsterGait says when each lifts; once it stands, those in
## the air or left too far out come back under it, two at a time. A leap
## carries all four, a rake one, and a skid drags them along the ground.
## Before an attack's commit they come to rest, and none moves after it.
##
## Paws are kept in canonical space, so they stay put when the local origin
## moves. Each landing looks at the ground once, for its height and for what
## it is made of.

## `leg` (a MonsterGait.Leg) came down at `at` (canonical) on `surface`, null
## over nothing.
signal landed(leg: int, at: Vector3, surface: SurfaceMaterial)
## The body came down from a leap.
signal alighted

enum Doing { PLANTED, SWINGING, SETTLING, CARRIED }
## How far above and below the root a paw looks for the ground, m.
const GROUND_REACH: float = 0.6
## Paws a standing body moves at once: it stands on the others.
const SETTLING_AT_ONCE: int = 2

## What the body is doing this frame, given to move(): where it is, how it
## goes (m/s), how fast it turns (rad/s, positive to the left).
var root: Transform3D = Transform3D.IDENTITY
var velocity: Vector3 = Vector3.ZERO
var turning: float = 0.0
var expression: MonsterExpression
var space: PhysicsDirectSpaceState3D

var _settings: MonsterFigureSettings
var _gait: MonsterGait
## Where each paw stands under a body at rest, root space.
var _homes: Array[Vector3] = []
## Each paw now, and where it last lifted from, canonical.
var _at: Array[Vector3] = []
var _from: Array[Vector3] = []
var _doing: Array[Doing] = []
## How far through its lift each is: from the gait phase it lifted at while
## swinging, seconds while settling, a share of the way home while carried.
var _progress: Array[float] = []
var _lift: Array[float] = []


func _init(settings: MonsterFigureSettings, gait: MonsterGait, homes: Array[Vector3]) -> void:
	_settings = settings
	_gait = gait
	_homes = homes
	for leg: int in MonsterGait.LEGS:
		_at.append(Vector3.INF)
		_from.append(Vector3.ZERO)
		_doing.append(Doing.PLANTED)
		_progress.append(0.0)
		_lift.append(0.0)


## Stands every paw under the body where it now is: a body just placed, or
## one that was moved rather than walked.
func reset() -> void:
	for leg: int in MonsterGait.LEGS:
		_at[leg] = WorldOrigin.to_world(root * _homes[leg])
		_ground(leg)
		_doing[leg] = Doing.PLANTED


## Where `leg`'s paw is, canonical.
func position_of(leg: int) -> Vector3:
	return _at[leg]


## Where `leg`'s paw stands under a body at rest, root space.
func home_of(leg: int) -> Vector3:
	return _homes[leg]


func is_down(leg: int) -> bool:
	return _doing[leg] == Doing.PLANTED


## Ground a body going at `speed` and turning at `turn` covers with its
## paws, m/s.
func pace(speed: float, turn: float) -> float:
	return speed + absf(turn) * _settings.turn_step_radius


## Moves `leg`'s paw on by `delta` s. Returns how high in its swing it is,
## 0 to 1.
func move(leg: int, delta: float) -> float:
	if not _at[leg].is_finite():
		reset()
	var aloft: float = expression.leap
	if leg == MonsterGait.Leg.FORE_LEFT:
		aloft = maxf(aloft, expression.rake_lift)
	if aloft > 0.0:
		_carry(leg, aloft)
		return 0.0
	if _doing[leg] == Doing.CARRIED:
		_land(leg)
		# The last leg of the four speaks for the leap.
		if leg == MonsterGait.LEGS - 1:
			alighted.emit()
	if expression.skid > 0.0:
		_slide(leg)
		return 0.0
	var walking: bool = (
		pace(velocity.length(), turning) >= _settings.standing_speed and not _must_plant()
	)
	# Setting off from a stand can leave a paw behind before its turn comes:
	# it takes a step of its own.
	var left_behind: bool = _doing[leg] == Doing.PLANTED and _stray(leg) > _settings.overreach
	if walking and _doing[leg] != Doing.SETTLING and not left_behind:
		return _step(leg)
	return _settle(leg, delta)


## A moving body's paw.
func _step(leg: int) -> float:
	if _gait.is_down(leg):
		if _doing[leg] != Doing.PLANTED:
			_land(leg)
		return 0.0
	var now: float = _gait.leg_phase(leg)
	if _doing[leg] != Doing.SWINGING:
		_doing[leg] = Doing.SWINGING
		_from[leg] = _at[leg]
		_progress[leg] = now
	var left: float = maxf(1.0 - _progress[leg], 0.001)
	var share: float = clampf((now - _progress[leg]) / left, 0.0, 1.0)
	var height: float = lerpf(
		_settings.swing_height_walk, _settings.swing_height_gallop,
		clampf(_gait.level * 0.5, 0.0, 1.0)
	)
	return _swing(leg, _landing(leg), share, height)


## A standing body's paw.
func _settle(leg: int, delta: float) -> float:
	var home: Vector3 = WorldOrigin.to_world(root * _homes[leg])
	if _doing[leg] != Doing.SETTLING:
		if _doing[leg] == Doing.PLANTED:
			var near: bool = _stray(leg) < _settings.settle_stray
			var busy: int = MonsterGait.LEGS - _doing.count(Doing.PLANTED)
			if near or busy >= SETTLING_AT_ONCE or _must_plant():
				return 0.0
		# One caught in the air only comes down.
		var grounded: bool = _doing[leg] == Doing.PLANTED
		_lift[leg] = _settings.swing_height_walk if grounded else 0.0
		_doing[leg] = Doing.SETTLING
		_from[leg] = _at[leg]
		_progress[leg] = 0.0
	_progress[leg] += delta
	var share: float = clampf(_progress[leg] / maxf(_settings.settle_seconds, 0.001), 0.0, 1.0)
	var swing: float = _swing(leg, home, share, _lift[leg])
	if share >= 1.0:
		_land(leg)
		return 0.0
	return swing


## Off the ground with the body, drawn in under it as it leaves.
func _carry(leg: int, aloft: float) -> void:
	if _doing[leg] != Doing.CARRIED:
		_doing[leg] = Doing.CARRIED
		_from[leg] = _at[leg]
		_progress[leg] = 0.0
	_progress[leg] = maxf(_progress[leg], minf(aloft * 2.0, 1.0))
	_at[leg] = _from[leg].lerp(WorldOrigin.to_world(root * _homes[leg]), _progress[leg])


## Dragged along the ground under a braking body, the forepaws braced ahead.
func _slide(leg: int) -> void:
	var brace: float = 0.0
	if MonsterBones.is_fore(leg):
		brace = _settings.skid_reach * 4.0 * expression.skid * (1.0 - expression.skid)
	_at[leg] = WorldOrigin.to_world(root * (_homes[leg] + Vector3.FORWARD * brace))
	_doing[leg] = Doing.PLANTED


func _swing(leg: int, to: Vector3, share: float, height: float) -> float:
	var up: float = sin(PI * share)
	_at[leg] = _from[leg].lerp(to, smoothstep(0.0, 1.0, share)) + Vector3.UP * height * up
	return up


## How far `leg`'s paw is from under its corner of the body, m, across the
## ground.
func _stray(leg: int) -> float:
	var off: Vector3 = WorldOrigin.to_local(_at[leg]) - root * _homes[leg]
	return Vector2(off.x, off.z).length()


## Whether a paw lifted now would still be in the air at the commit.
func _must_plant() -> bool:
	return expression.still_in < _settings.settle_seconds * 1.3


func _land(leg: int) -> void:
	_doing[leg] = Doing.PLANTED
	landed.emit(leg, _at[leg], _ground(leg))


## Where a swinging paw is heading, canonical: under the body, and half a
## stance ahead the way that corner of the body is going, so the paw passes
## under it half-way through its time on the ground.
func _landing(leg: int) -> Vector3:
	var out: Vector3 = root.basis * _homes[leg]
	var going: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var with_turn: Vector3 = going + Vector3.UP.cross(out) * turning
	var stance: float = _settings.stride_at(_gait.level) * _gait.duty()
	var seconds: float = stance / maxf(pace(going.length(), turning), _settings.standing_speed)
	return WorldOrigin.to_world(root.origin + out + with_turn * seconds * 0.5)


## Puts `leg`'s paw on the ground below or above it. Returns what that is.
func _ground(leg: int) -> SurfaceMaterial:
	if space == null:
		return null
	var at: Vector3 = WorldOrigin.to_local(_at[leg])
	var top: Vector3 = Vector3(at.x, root.origin.y + GROUND_REACH, at.z)
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
		top, top + Vector3.DOWN * GROUND_REACH * 2.0, PhysicsLayers.WORLD
	))
	if hit.is_empty():
		return null
	_at[leg] = WorldOrigin.to_world(hit["position"] as Vector3)
	return SurfaceMaterial.of(hit["collider"])
