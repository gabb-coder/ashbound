class_name NoteTagFigure
extends Node3D
## The note as it hangs round a Standing Man's neck, on twine, over his core so
## that its light falls up it; and the brass tag on its wire, with nothing on
## it. The man looks along -Z.

## Paper, across and down, m, where its middle is, and how far its lower edge
## has curled out.
const PAPER: Vector2 = Vector2(0.4, 0.3)
const MIDDLE: Vector3 = Vector3(0.0, 1.265, -0.335)
const CURL: float = 0.035
const TWINE: Color = Color(0.45, 0.37, 0.25)
const WIRE: Color = Color(0.2, 0.17, 0.15)
## The tag is this wide, m, on this much wire.
const TAG_RADIUS: float = 0.034
const WIRE_LENGTH: float = 0.09

@export var paper: Material
@export var cloth: Material
@export var brass: Material
## Where the tag swings from.
@export var tag: Node3D
## Not drawn further than this, m.
@export var seen_to: float = 90.0


func _ready() -> void:
	var sheet: FarmMesh = FarmMesh.new(83)
	var rows: Array[PackedVector3Array] = []
	for down: int in 7:
		var row: PackedVector3Array = PackedVector3Array()
		for column: int in 9:
			row.append(_paper_at(column / 8.0, down / 6.0))
		rows.append(row)
	sheet.skin(rows)
	sheet.place(self, "Paper", paper).visibility_range_end = seen_to
	var twine: FarmMesh = FarmMesh.new(84)
	twine.ash = 0.0
	twine.tint = TWINE
	for side: float in [0.0, 1.0]:
		var hole: Vector3 = _paper_at(lerpf(0.025, 0.975, side), 0.03) + Vector3(0.0, 0.0, -0.004)
		var out: float = 1.0 - side * 2.0
		var way: Array[Vector3] = [hole, Vector3(0.15 * out, 1.44, -0.15), Vector3(0.13 * out, 1.45, 0.06), Vector3(0.0, 1.44, 0.15)]
		for index: int in way.size() - 1:
			twine.board(way[index], way[index + 1], 0.006, 0.006, Vector3(0.3, 0.2, 1.0))
		# The knot, and its loose end.
		twine.box(hole, Vector3(0.009, 0.009, 0.007))
		twine.board(hole, hole + Vector3(0.014 * out, 0.012, -0.004), 0.004, 0.004, Vector3.RIGHT)
	twine.place(self, "Twine", cloth).visibility_range_end = seen_to
	_hang_tag()


## A point of the paper: `across` from its left as one reads it, `down` from
## its top, both 0 to 1. It lies round his chest and curls away below.
func _paper_at(across: float, down: float) -> Vector3:
	var x: float = (0.5 - across) * PAPER.x
	var bend: float = x * x * 0.9
	var wave: float = 0.004 * sin(across * 9.0 + down * 4.0)
	var curl: float = CURL * smoothstep(0.55, 1.0, down) * (0.5 + 0.5 * across)
	return MIDDLE + Vector3(x, (0.5 - down) * PAPER.y, bend + wave - curl)


func _hang_tag() -> void:
	var metal: FarmMesh = FarmMesh.new(85)
	metal.ash = 0.0
	metal.tint = WIRE
	metal.board(Vector3(0.0, 0.03, 0.12), Vector3.ZERO, 0.003, 0.003, Vector3.RIGHT)
	metal.board(Vector3.ZERO, Vector3(0.0, -WIRE_LENGTH, 0.0), 0.003, 0.003, Vector3.RIGHT)
	metal.place(tag, "Wire", cloth).visibility_range_end = seen_to
	var plate: FarmMesh = FarmMesh.new(86)
	plate.frame = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, -WIRE_LENGTH - TAG_RADIUS + 0.008, 0.0015))
	plate.turned(Vector3.ZERO, [
		Vector2(0.0005, 0.003), Vector2(TAG_RADIUS - 0.003, 0.003), Vector2(TAG_RADIUS, 0.002), Vector2(TAG_RADIUS, 0.001),
		Vector2(TAG_RADIUS - 0.003, 0.0), Vector2(0.0005, 0.0),
	], 20)
	plate.place(tag, "Brass", brass).visibility_range_end = seen_to
