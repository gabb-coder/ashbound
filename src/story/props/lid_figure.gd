class_name LidFigure
extends Node3D
## A lid as it is drawn: four hinged leaves (LidMesh). Open, it lies flat
## round its origin; folded, its leaves are stacked over their own middle,
## which is the origin too. Cosmetic only.

const T: float = LidMesh.LEAF_THICKNESS
## The hinge line of each fold lies in the middle of an open lid. Folded,
## the stack is moved from beside it to over the origin.
const STACK_MIDDLE: Vector3 = Vector3(LidMesh.HALF_WIDTH, 0.0, -LidMesh.HALF_WIDTH) * 0.5
## Up to here into a fold it is lifted; then it falls.
const LIFTED: float = 0.62

var _front: Node3D
var _left_of_front: Node3D
var _left_of_back: Node3D
var _leaves: Node3D


func _init() -> void:
	_leaves = Node3D.new()
	add_child(_leaves)
	_add_leaf(_leaves, Vector2i(1, -1), Vector3.ZERO)
	_left_of_back = _add_hinge(_leaves, T)
	_add_leaf(_left_of_back, Vector2i(-1, -1), Vector3.DOWN * T)
	_front = _add_hinge(_leaves, 2.0 * T)
	_add_leaf(_front, Vector2i(1, 1), Vector3.DOWN * 2.0 * T)
	_left_of_front = _add_hinge(_front, -T)
	_add_leaf(_left_of_front, Vector2i(-1, 1), Vector3.DOWN * T)
	fold(0.0, 0.0)


## How far it is open: `first` for the two leaves that go over towards its
## front, `second` for the half that then goes over to its left. Each 0
## folded, 1 flat, at a constant rate: how it speeds up is worked out here.
func fold(first: float, second: float) -> void:
	_front.rotation.x = -PI * (1.0 - _turned(first))
	var left: float = -PI * (1.0 - _turned(second))
	_left_of_back.rotation.z = left
	_left_of_front.rotation.z = left
	# It is dragged to the middle of the vent as it opens.
	var open: float = (smoothstep(0.0, 1.0, first) + smoothstep(0.0, 1.0, second)) * 0.5
	_leaves.position = -STACK_MIDDLE * (1.0 - open)


## The light sources whose cull mask leaves this out do not light it.
func set_visual_layers(layers: int) -> void:
	for mesh: Node in find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).layers = layers


## The share of its turn a leaf has made at `share` of its time: hauled up
## past upright, and then let fall.
static func _turned(share: float) -> float:
	if share <= LIFTED:
		return 0.55 * smoothstep(0.0, 1.0, clampf(share / LIFTED, 0.0, 1.0) * 0.5) * 2.0
	var falling: float = clampf((share - LIFTED) / (1.0 - LIFTED), 0.0, 1.0)
	return lerpf(0.55, 1.0, falling * falling)


func _add_hinge(parent: Node3D, height: float) -> Node3D:
	var hinge: Node3D = Node3D.new()
	hinge.position.y = height
	parent.add_child(hinge)
	return hinge


func _add_leaf(parent: Node3D, quarter: Vector2i, at: Vector3) -> void:
	var leaf: MeshInstance3D = MeshInstance3D.new()
	leaf.mesh = LidMesh.leaf(quarter)
	leaf.position = at
	parent.add_child(leaf)
