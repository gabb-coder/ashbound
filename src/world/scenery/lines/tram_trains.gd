class_name TramTrains
extends RefCounted
## The wagons on one tramway: single and in rows, on the rails or off them.

const WAGONS: Array[StringName] = [&"wagon_flat", &"wagon_skip", &"wagon_box"]
const WAGON_APART: float = 0.36
## One that has gone further from the rails than this share lies on its side,
## so deep in the ash that no more of it than TOP m stands out: whoever gets on
## to it is still within an animal's reach.
const TOPPLES: float = 0.4
const TOP: float = 0.95
## How far such a one has rolled, radians, and the ground it lies on at most.
const ROLLED: Vector2 = Vector2(1.5, 1.66)
const ROLLS_ON: float = 0.24

var burn: float

var _count: int = 0
var _next: int = 0


func _init(how_burnt: float) -> void:
	burn = how_burnt


## One row of wagons for each step.
func put(line: SceneryTramway) -> bool:
	if _next == 0:
		_count = line.draw.randi_range(line.rules.trains_least, line.rules.trains_most)
	var first: int = floori((_next + line.draw.randf()) / _count * line.track.size())
	var count: int = 1 + floori(line.draw.randf() * line.draw.randf() * line.rules.wagons_most)
	var is_off: bool = line.draw.randf() < line.rules.derailed_share
	var kind: int = line.draw.randi()
	_next += 1
	# Its place in metres along the way, from the first wagon's end.
	var at: float = first * SceneryTramway.TRACK
	for wagon: int in count:
		var module: StringName = WAGONS[posmod(kind + (line.draw.randi() % 5) / 3, WAGONS.size())]
		var variety: int = line.draw.randi() % 4
		var long: float = SceneryKit.usual_size(module).x
		var gone: float = line.draw.randf()
		var side: float = -1.0 if line.draw.randf() < 0.5 else 1.0
		_put_wagon(line, module, at + long * 0.5, variety, gone * side if is_off else 0.0)
		at += long + WAGON_APART + (gone * 1.4 if is_off else 0.0)
	return _next >= _count


## `off`: 0 stands on the rails; else it has left them, to that side.
func _put_wagon(
	line: SceneryTramway, module: StringName, along: float, variety: int, off: float
) -> void:
	var index: int = floori(along / SceneryTramway.TRACK)
	if index >= line.track.size() or line.laid[index] == 0 or line.track[index].is_empty():
		return
	var way: Vector2 = line.path[index + 1] - line.path[index]
	var at: Vector2 = line.path[index] + way * (along / SceneryTramway.TRACK - index)
	var size: Vector3 = SceneryKit.usual_size(module)
	var reach: float = Vector2(size.x, size.z).length() * 0.5 + 0.15
	var slope: float = line.land.rise(at, 1.4).length()
	if absf(off) > TOPPLES:
		if slope <= ROLLS_ON:
			_lay_over(line, module, at, way.normalized(), off)
		return
	if off != 0.0:
		at += way.normalized().orthogonal() * signf(off) * (0.5 + absf(off) * 1.4)
	if (
		slope > line.rules.wagon_slope or not line.bridges.are_off(at)
		or not line.land.holds(at, reach) or not line.land.allows(at, reach, size.y, LineLand.SOLID)
	):
		return
	var turned: Vector2 = way.normalized()
	if off == 0.0:
		var frame: Transform3D = line.frame_on(
			line.land.foot(line.path[index]), line.land.foot(line.path[index + 1]), at
		)
		line.put(module, frame, Vector3.ONE, variety, burn * 0.7, reach)
		return
	# Off the rails its wheels have sunk in, and it leans away from them.
	turned = (turned + turned.orthogonal() * off * 0.8).normalized()
	var lean: Basis = Basis(Vector3.RIGHT, -0.16 * signf(off))
	line.put(
		module, Transform3D(SceneryLine.facing(turned) * lean, line.land.foot(at) + Vector3.DOWN * 0.2),
		Vector3.ONE, variety, burn, reach
	)


## A wagon on its side beside the rails at `from`, empty, its wheels to them.
func _lay_over(
	line: SceneryTramway, module: StringName, from: Vector2, way: Vector2, off: float
) -> void:
	var size: Vector3 = SceneryKit.usual_size(module)
	var share: float = (absf(off) - TOPPLES) / (1.0 - TOPPLES)
	var turned: Vector2 = way.rotated((share - 0.5) * 0.7)
	var aside: Vector2 = turned.orthogonal() * signf(off)
	var middle: Vector2 = from + aside * (1.5 + share * 0.8 + size.y * 0.5)
	var reach: float = Vector2(size.x, size.y).length() * 0.5 + 0.3
	middle = line.land.nearest(middle, reach)
	if not line.bridges.are_off(middle) or not line.land.allows(middle, reach, TOP, LineLand.SOLID):
		return
	var roll: Basis = Basis(Vector3.RIGHT, -signf(off) * lerpf(ROLLED.x, ROLLED.y, share))
	var foot: Vector3 = line.land.foot(middle - aside * size.y * 0.5)
	foot.y = line.land.height(middle) + TOP - size.z * 0.5
	# Its load is elsewhere.
	line.put(
		module, Transform3D(SceneryLine.facing(turned) * roll, foot), Vector3.ONE, 0, burn, reach
	)
