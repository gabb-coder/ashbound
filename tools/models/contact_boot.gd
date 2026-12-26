extends SceneTree
## Starts contact_sheet.gd once the autoloads are there.


func _initialize() -> void:
	await process_frame
	root.add_child((load("res://tools/models/contact_sheet.gd") as GDScript).new())
