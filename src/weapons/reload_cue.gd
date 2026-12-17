class_name ReloadCue
extends Resource
## One sound in a reload, placed by how far through the reload it happens.

## Share of the reload done when it sounds, 0 to 1.
@export_range(0.0, 1.0) var at: float = 0.0
@export var sound: SoundSet
