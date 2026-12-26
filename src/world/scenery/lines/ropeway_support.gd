class_name RopewaySupport
extends RefCounted
## One support: where it stands and what it is. Its two ropes lie at -z and at
## +z of its own frame.

var module: StringName
var frame: Transform3D
var high: float
var variety: int


func head(side: int) -> Vector3:
	return frame * Vector3(0.0, high, (side * 2 - 1) * KitLinesTowers.ARM)


func ground() -> Vector2:
	return Vector2(frame.origin.x, frame.origin.z)
