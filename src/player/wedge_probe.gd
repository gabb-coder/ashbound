class_name WedgeProbe
extends RefCounted
## Asks the world about a body that WedgeHold has seen stay where it is:
## whether solids carry it, whether it could move off by itself, and where
## there is room for it if not.
##
## The last two matter because the engine can hold a body fast. Where a
## capsule meets the upright edges of two leaning boxes at once it is pushed
## in between them instead of out, and then no velocity moves it.

## How far the body is let down to see whether it would go, m, and the share
## of that it may go and still count as carried.
const LET_DOWN: float = 0.1
const MOST_DROP: float = 0.3
## Faces it may slip along on the way.
const MOST_FACES: int = 4
## How far the body is tried in each direction, m, and the share of that it
## has to get for the way to be open.
const TRY: float = 0.1
const LEAST_GOT: float = 0.6
const WAYS: int = 8
## How much more room than its own size a place needs, m.
const CLEARANCE: float = 0.005
## Places are looked for in rings this far apart, m, in twice WAYS directions,
## and higher and higher up by this much, m.
const LOOK_STEP: float = 0.08
const RISE_STEP: float = 0.15
## A metre up is as bad as this many to the side, and a metre toward where the
## body wants to go better by this many.
const RISE_COST: float = 3.0
const WISH_WORTH: float = 0.5
## The first look is this far over the feet, m, so that ground they stand on is
## not in the way.
const OFF_GROUND: float = 0.03


## Whether `body` would stay where it is if nobody moved it. One that is only
## pressed against a wall, or into a corner, would not.
static func is_carried(body: CharacterBody3D) -> bool:
	var from: Transform3D = body.global_transform
	var top: float = from.origin.y
	var left: Vector3 = Vector3.DOWN * LET_DOWN
	var met: KinematicCollision3D = KinematicCollision3D.new()
	for _face: int in MOST_FACES:
		if not body.test_move(from, left, met):
			from.origin += left
			break
		from.origin += met.get_travel()
		left = met.get_remainder().slide(met.get_normal())
	return top - from.origin.y < LET_DOWN * MOST_DROP


## Whether `body`, which has just `wanted` to go up, leaves faces that only
## between them make a floor. The engine takes it to be on that floor still.
static func jumps_out(
	body: CharacterBody3D, wanted: Vector3, settings: PlayerMovementSettings
) -> bool:
	if wanted.y <= 0.0:
		return false
	for index: int in body.get_slide_collision_count():
		if body.get_slide_collision(index).get_normal().y >= settings.get_min_floor_normal_y():
			return false
	return true


## Whether `body` can move in no direction, not even up. The way back from
## `wish`, the way it tries to go, is looked at first: from a plain wall that
## one is open.
static func is_fast(body: CharacterBody3D, wish: Vector3) -> bool:
	var back: Vector3 = Vector3(-wish.x, 0.0, -wish.z).normalized()
	if back.is_zero_approx():
		back = Vector3.BACK
	var met: KinematicCollision3D = KinematicCollision3D.new()
	var tried: Array[Vector3] = [Vector3.UP]
	for way: int in WAYS:
		var level: Vector3 = back.rotated(Vector3.UP, TAU * way / WAYS)
		tried.append_array([level, (level + Vector3.UP).normalized()])
	for way: Vector3 in tried:
		if not body.test_move(body.global_transform, way * TRY, met):
			return false
		if met.get_travel().dot(way) >= TRY * LEAST_GOT:
			return false
	return true


## The way, m, from where `body` is to the nearest place with room for its
## `capsule`; zero if there is none in reach. Of two as near, the one that lies
## where it wants to go (`wish`, a unit vector or zero) is taken. The way goes
## no further to the side than the capsule is wide, and so never through a
## wall; up it goes by no more than `most_rise`, and only for want of a better.
static func find_way_out(
	body: CharacterBody3D, capsule: CapsuleShape3D, wish: Vector3, most_rise: float
) -> Vector3:
	var grown: CapsuleShape3D = CapsuleShape3D.new()
	grown.radius = capsule.radius + CLEARANCE
	grown.height = capsule.height + 2.0 * CLEARANCE
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = grown
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	var middle: Vector3 = body.global_position + Vector3.UP * capsule.height / 2.0
	for way: Vector3 in ways_out(capsule.radius, wish, most_rise):
		query.transform = Transform3D(Basis.IDENTITY, middle + way)
		if space.intersect_shape(query, 1).is_empty():
			return way
	return Vector3.ZERO


## Every way that is looked at, the best first.
static func ways_out(reach: float, wish: Vector3, most_rise: float) -> Array[Vector3]:
	# What each costs comes first, so that they sort by it.
	var costed: Array[Vector4] = []
	for up: int in floori(most_rise / RISE_STEP) + 1:
		var rise: float = maxf(up * RISE_STEP, OFF_GROUND)
		costed.append(Vector4(rise * RISE_COST, 0.0, rise, 0.0))
		for ring: int in range(1, floori(reach / LOOK_STEP) + 1):
			for turn: int in WAYS * 2:
				var out: Vector2 = Vector2.DOWN.rotated(PI * turn / WAYS) * ring * LOOK_STEP
				var gain: float = out.dot(Vector2(wish.x, wish.z)) * WISH_WORTH
				costed.append(
					Vector4(out.length() + rise * RISE_COST - gain, out.x, rise, out.y)
				)
	costed.sort()
	var ways: Array[Vector3] = []
	for way: Vector4 in costed:
		ways.append(Vector3(way.y, way.z, way.w))
	return ways
