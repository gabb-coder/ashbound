class_name GroundHeights
extends RefCounted
## The heights of all drawn tiles in one texture array, so that tiles which
## differ in nothing else are one draw (GroundSheet). Four tiles share a layer,
## since a browser promises no more than 256 of those.

## Tiles along each side of a layer.
const ACROSS: int = 2
const EACH_LAYER: int = ACROSS * ACROSS
## Layers there are from the start: room for all tiles round one eye, about
## 400, and for as many round the place it was at before.
const LAYERS: int = 256
const SIDE: int = TerrainTile.SIDE

var texture: Texture2DArray = Texture2DArray.new()

var _layers: Array[Image] = []
## Places nobody uses, the next one last.
var _free: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_grow(LAYERS)


## Keeps `heights`, those of a finished TerrainTile.plan(), and returns where.
func take(heights: PackedFloat32Array) -> int:
	if _free.is_empty():
		_grow(_layers.size())
	var slot: int = _free[-1]
	_free.remove_at(_free.size() - 1)
	var layer: int = slot / EACH_LAYER
	var part: int = slot % EACH_LAYER
	_layers[layer].blit_rect(
		Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RF, heights.to_byte_array()),
		Rect2i(0, 0, SIDE, SIDE), Vector2i(part % ACROSS, part / ACROSS) * SIDE
	)
	texture.update_layer(_layers[layer], layer)
	return slot


func give_back(slot: int) -> void:
	_free.append(slot)


func _grow(more: int) -> void:
	var before: int = _layers.size()
	for layer: int in more:
		_layers.append(Image.create_empty(ACROSS * SIDE, ACROSS * SIDE, false, Image.FORMAT_RF))
	texture.create_from_images(_layers)
	for slot: int in range(_layers.size() * EACH_LAYER - 1, before * EACH_LAYER - 1, -1):
		_free.append(slot)
