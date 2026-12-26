class_name SceneryBodies
extends RefCounted
## Makes boxes solid: one still body for each surface, which carries that
## surface's tag. The boxes are shapes of the body itself and not nodes under
## it, since whatever moves the world to a new origin goes through every node.
##
## Making the shapes is nearly all of the work, and entering the tree next to
## none. So they can be made some at a time outside it (step), and a wood or a
## village still becomes solid all at once.

var _solids: Array[ScenerySolid]
var _frame: Transform3D
var _next: int = 0
var _by_surface: Dictionary[SurfaceMaterial, StaticBody3D] = {}


## Bodies for `solids`, which are given in a frame that stands at `frame` in
## the bodies' parent.
static func make(
	solids: Array[ScenerySolid], frame: Transform3D = Transform3D.IDENTITY
) -> Array[StaticBody3D]:
	var bodies: SceneryBodies = SceneryBodies.new(solids, frame)
	bodies.step(solids.size())
	return bodies.take()


## The work of make(), for step().
func _init(solids: Array[ScenerySolid], frame: Transform3D) -> void:
	_solids = solids
	_frame = frame


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Nobody came for them: the chunk they are for is not wanted any more.
		for body: StaticBody3D in _by_surface.values():
			body.free()


## Makes up to `most` more boxes solid. Returns whether those were the last.
func step(most: int) -> bool:
	var end: int = mini(_next + most, _solids.size())
	while _next < end:
		_add(_solids[_next])
		_next += 1
	return is_done()


func is_done() -> bool:
	return _next >= _solids.size()


## The bodies, for the caller to put into the tree or free. Whole once
## is_done().
func take() -> Array[StaticBody3D]:
	var bodies: Array[StaticBody3D] = _by_surface.values()
	_by_surface = {}
	return bodies


func _add(solid: ScenerySolid) -> void:
	var body: StaticBody3D = _by_surface.get(solid.surface)
	if body == null:
		body = _new_body(solid.surface)
		_by_surface[solid.surface] = body
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = solid.half * 2.0
	var holder: int = body.create_shape_owner(body)
	body.shape_owner_set_transform(holder, _frame * solid.at)
	body.shape_owner_add_shape(holder, shape)


static func _new_body(surface: SurfaceMaterial) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Solid_%s" % surface.id
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	body.set_meta(SurfaceMaterial.META_KEY, surface)
	return body
