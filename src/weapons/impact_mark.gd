class_name ImpactMark
extends MeshInstance3D
## The mark a round leaves, for the renderer that draws no Decals (the
## browser's, Compatibility): a small sheet lying just off the surface, its +Y
## out of it. Flat, so it is only for marks a hand's breadth wide.

## How far off the surface it lies, m: enough not to flicker in it.
const LIFT: float = 0.006
const ROUGHNESS: float = 0.9
## Not drawn from further off than this, m, where it is less than a pixel.
const SEEN_FROM: float = 60.0

## How much of it is left to see, 0 to 1.
var amount: float = 1.0:
	set(value):
		amount = value
		_look.albedo_color.a = value

var _look: StandardMaterial3D = StandardMaterial3D.new()


func _init(texture: Texture2D, across: float) -> void:
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2.ONE * across
	sheet.center_offset = Vector3.UP * LIFT
	mesh = sheet
	_look.albedo_texture = texture
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_look.roughness = ROUGHNESS
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = SEEN_FROM


## Whether this has to stand in for Decals with the renderer in use.
static func is_needed() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"
