class_name SceneryCell
extends RefCounted
## All the scenery of one chunk that is solid or that somebody has to know of:
## worked out by SceneryPlan, the same on every peer. Not changed once it is
## done. What is only drawn (SceneryPlan.scatter) is not in it.

var coord: Vector2i = Vector2i.ZERO
## Places whose middle is in this chunk; all of each is.
var sites: Array[ScenerySite] = []
## What stands here besides, canonical: things put down by hand.
var pieces: Array[SceneryPiece] = []
## What the ropeways and tramways that come through have here, canonical.
var lines: Array[SceneryPiece] = []
## What the scatter has here that is solid: for each figure of ScatterKit its
## instances, ScatterKit.FLOATS_EACH floats each.
var scatter: Dictionary[StringName, PackedFloat32Array] = {}
## Every solid box of the chunk, canonical, the scatter's with the rest: the
## frame of each, half its size (m) and what it is made of.
var boxes: Array[Transform3D] = []
var halves: PackedVector3Array = PackedVector3Array()
var surfaces: Array[SurfaceMaterial] = []


func is_empty() -> bool:
	return (
		boxes.is_empty() and sites.is_empty() and pieces.is_empty() and scatter.is_empty()
		and lines.is_empty()
	)


## Adds one box, given canonical.
func add_solid(solid: ScenerySolid) -> void:
	boxes.append(solid.at)
	halves.append(solid.half)
	surfaces.append(solid.surface)


## The work of making all the boxes solid, one body for each surface, for a
## parent that stands at `middle` (canonical) and is not turned.
func plan_bodies(middle: Vector3) -> SceneryBodies:
	var solids: Array[ScenerySolid] = []
	for index: int in boxes.size():
		solids.append(ScenerySolid.make(boxes[index], halves[index], surfaces[index]))
	return SceneryBodies.new(solids, Transform3D(Basis.IDENTITY, -middle))


## Everything solid in it as whole numbers, millimetres and names of surfaces,
## for SceneryPlan.digest().
func tell() -> PackedInt64Array:
	var told: PackedInt64Array = PackedInt64Array()
	for index: int in boxes.size():
		var frame: Transform3D = boxes[index]
		var half: Vector3 = halves[index]
		for part: Vector3 in [frame.origin, half, frame.basis * half]:
			for axis: int in 3:
				told.append(roundi(part[axis] * 1000.0))
		told.append(surfaces[index].id.hash())
	return told
