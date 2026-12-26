class_name AshGround
extends RefCounted
## The height of the ground round the eye as a small picture for a shader,
## made anew a few rows a frame as the eye moves on. What was there is kept
## until the next one is whole.

## The heights, canonical, m; null until the first is made.
var picture: ImageTexture
## Canonical x and z of its first height.
var corner: Vector2 = Vector2.INF

var _step: float
var _side: int
var _slack: float
var _rows: int
var _job: HeightJob
var _job_corner: Vector2
var _generator: TerrainGenerator


func _init(by: AshSettings) -> void:
	_step = by.ground_step
	_side = by.ground_side
	_slack = by.ground_slack
	_rows = by.ground_rows


## Goes on with it for an eye at `eye` (canonical x and z).
func follow(eye: Vector2, generator: TerrainGenerator) -> void:
	if generator != _generator:
		_generator = generator
		_job = null
		picture = null
		corner = Vector2.INF
	var middle: Vector2 = corner + Vector2.ONE * (_side - 1) * _step * 0.5
	if _job == null and not eye.distance_to(middle) < _slack:
		_job_corner = (eye / _step).round() * _step - Vector2.ONE * (_side / 2) * _step
		_job = HeightJob.new(generator, _side, _job_corner, _step)
	if _job != null and _job.step(_rows):
		var heights: PackedByteArray = _job.get_heights().to_byte_array()
		# A new one each time: the old one may still be drawn from.
		picture = ImageTexture.create_from_image(
			Image.create_from_data(_side, _side, false, Image.FORMAT_RF, heights)
		)
		corner = _job_corner
		_job = null
