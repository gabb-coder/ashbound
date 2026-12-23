class_name DuskField
extends Node3D
## The flat ground of the drag try-out at dusk. The sky, sun, ash and embers
## are the level's own, lifted out of its scene and copied, with the sun
## lower, redder and weaker, and thicker haze, so that a beast is a shape
## before it is a beast and one lamp is worth walking to.

const LEVEL: String = "res://src/world/sandbox.tscn"
## The vent's hot ground: its radius, m, and how bright it glows, as the
## ground shader takes them.
const HOT_SPOT: Vector2 = Vector2(1.8, 1.9)
const HOT_COLOR: Color = Color(1.0, 0.36, 0.0)

@export_group("Dusk")
## The sun's height over the horizon and its bearing, degrees.
@export var sun_elevation: float = 4.5
@export var sun_bearing: float = 26.0
@export var sun_color: Color = Color(1.0, 0.5, 0.2)
@export var sun_energy: float = 0.75
@export var haze_color: Color = Color(0.8, 0.6, 0.52)
@export var haze_energy: float = 0.17
## Extinction, 1/m: half of what is 32 m off is gone.
@export var haze_density: float = 0.021
@export var exposure: float = 1.35
## The ground is this wide each way, m: from as far as the try-out lets you
## go (HaulSettings.too_far_out) its edge is lost in the haze.
@export var ground_width: float = 1000.0
@export_group("Vent")
@export var vent_at: Vector3 = Vector3(3.1, 0.0, 12.0)


func _ready() -> void:
	var level: Node = (load(LEVEL) as PackedScene).instantiate()
	var air: Atmosphere = _lift(level, ^"WorldEnvironment") as Atmosphere
	var sun: DirectionalLight3D = _lift(level, ^"Sun") as DirectionalLight3D
	var ground: CSGBox3D = _lift(level, ^"Ground") as CSGBox3D
	var embers: Node = _lift(level, ^"AmbientEmbers")
	level.free()
	_make_dusk(air, sun)
	_light_vent(ground)
	ground.position.z = 0.0
	ground.size = Vector3(ground_width, ground.size.y, ground_width)
	for part: Node in [air, sun, ground, embers]:
		add_child(part)


func _make_dusk(air: Atmosphere, sun: DirectionalLight3D) -> void:
	var dusk: Environment = air.environment.duplicate()
	var sky: Sky = dusk.sky.duplicate()
	sky.sky_material = sky.sky_material.duplicate()
	dusk.sky = sky
	dusk.fog_light_color = haze_color
	dusk.fog_light_energy = haze_energy
	dusk.tonemap_exposure = exposure
	air.environment = dusk
	air.ground_density = haze_density
	sun.light_color = sun_color
	sun.light_energy = sun_energy
	sun.rotation = Vector3(deg_to_rad(-sun_elevation), deg_to_rad(sun_bearing), 0.0)
	sun.directional_shadow_max_distance = 90.0


func _light_vent(ground: CSGBox3D) -> void:
	var ash: ShaderMaterial = ground.material.duplicate()
	var spots: PackedVector4Array = []
	spots.resize(8)
	spots[0] = Vector4(vent_at.x, vent_at.z, HOT_SPOT.x, HOT_SPOT.y)
	ash.set_shader_parameter(&"hot_spots", spots)
	ash.set_shader_parameter(&"hot_spot_count", 1)
	ground.material = ash
	var glow: OmniLight3D = OmniLight3D.new()
	glow.position = vent_at + Vector3.UP * 0.7
	glow.light_color = HOT_COLOR
	glow.light_energy = 0.8
	glow.omni_range = 9.0
	glow.omni_attenuation = 2.0
	glow.light_size = 1.0
	glow.shadow_enabled = true
	add_child(glow)


func _lift(level: Node, path: NodePath) -> Node:
	var part: Node = level.get_node(path)
	level.remove_child(part)
	part.owner = null
	return part
