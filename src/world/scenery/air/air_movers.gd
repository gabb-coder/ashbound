class_name AirMovers
extends Node3D
## What the wind moves in one place of the open land (PlaceView), which hands
## over its pieces while it is seen in full. Those that move themselves are
## left out of the place's joined mesh and drawn here; others get something
## loose to carry. Nothing moves until Air says that somebody is near.

const GROUP: StringName = &"air_movers"
const SETTINGS: AirSettings = preload("res://src/world/scenery/air/default_air.tres")
## Upright enough to hang or turn: a wheel that lies in the grass does not.
const UPRIGHT: float = 0.9

var settings: AirSettings = SETTINGS

var _movers: Array[AirMover] = []


func _init() -> void:
	add_to_group(GROUP)
	set_process(false)


## Those of `pieces`, which stand in this node's frame, that are to be drawn
## here and not by the place.
func among(pieces: Array[SceneryPiece]) -> Array[SceneryPiece]:
	var canonical: Transform3D = _canonical()
	var taken: Array[SceneryPiece] = []
	for piece: SceneryPiece in pieces:
		var rule: AirRule = rule_for(piece, canonical, settings)
		if rule != null and rule.takes_piece():
			taken.append(piece)
	return taken


## Makes what moves among `pieces`, in a place seen in full from up to
## `reach` m.
func take(pieces: Array[SceneryPiece], reach: float) -> void:
	let_go()
	var canonical: Transform3D = _canonical()
	var made: Dictionary[AirRule, int] = {}
	for piece: SceneryPiece in pieces:
		var rule: AirRule = rule_for(piece, canonical, settings)
		if rule == null:
			continue
		# What moves by itself is left out of the place, however many there are.
		if not rule.takes_piece() and made.get(rule, 0) >= rule.most:
			continue
		made[rule] = made.get(rule, 0) + 1
		_add(piece, rule, canonical, reach)


func let_go() -> void:
	set_process(false)
	for mover: AirMover in _movers:
		mover.free()
	_movers.clear()


func movers() -> Array[AirMover]:
	return _movers


func _process(_delta: float) -> void:
	var now: float = NetManager.session_time()
	var camera: Camera3D = get_viewport().get_camera_3d()
	for mover: AirMover in _movers:
		mover.pose_at(now)
		if not mover.is_heard(now, settings.longest_frame) or camera == null:
			continue
		var away: float = mover.global_position.distance_to(camera.global_position)
		if away <= settings.heard_to and AirVoices.may_sound(now, settings.least_gap):
			mover.make_sound(now)


func _add(piece: SceneryPiece, rule: AirRule, canonical: Transform3D, reach: float) -> void:
	var mover: AirMover = AirMaking.mover(piece, rule)
	add_child(mover)
	var at: Transform3D = AirMaking.frame(piece, rule)
	var where: Vector3 = canonical * at.origin
	mover.set_up(rule.tune, settings.gusts, at, hash(where.round()))
	mover.place = Vector2(where.x, where.z)
	mover.name = "%s in the wind" % piece.module
	AirMaking.dress(mover, piece, rule)
	mover.end_at(reach + settings.outlasts)
	mover.pose_at(NetManager.session_time())
	_movers.append(mover)


func _canonical() -> Transform3D:
	return Transform3D(global_basis, WorldOrigin.to_world(global_position))


## What the wind does with `piece` in a place that stands at `canonical`, or
## null for nothing.
static func rule_for(
	piece: SceneryPiece, canonical: Transform3D, by: AirSettings
) -> AirRule:
	for rule: AirRule in by.rules:
		if rule.module != piece.module:
			continue
		var at: Transform3D = canonical * piece.at
		if at.basis.y.normalized().y < UPRIGHT or by.is_quiet(Vector2(at.origin.x, at.origin.z)):
			return null
		return rule
	return null
