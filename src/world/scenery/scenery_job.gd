class_name SceneryJob
extends RefCounted
## Works out one SceneryCell a small piece at a time, so that the work can be
## spread over frames. The result is the same however it is cut up.

var _cell: SceneryCell


## A job that is done already, with `cell` for its result. SceneryCellJob is
## one that is not.
func _init(cell: SceneryCell) -> void:
	_cell = cell


## Does one small piece of the work. Returns whether that was the last.
func step() -> bool:
	return is_done()


## Works out all that is left.
func finish() -> void:
	while not step():
		pass


func is_done() -> bool:
	return true


## The cell. Whole once is_done().
func get_cell() -> SceneryCell:
	return _cell
