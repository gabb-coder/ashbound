extends GutTest
## Emission only at real light sources on the figures: the drone's core lamp
## and the rifle's red-dot LED glow; paint, fabric, visors and markings do not.
## No surface on them is pure black or pure white.

const FIGURES: Dictionary = {
	"res://src/player/player_figure.tscn": [],
	"res://src/enemies/drone_figure.tscn": ["Core"],
	"res://src/weapons/rifle_viewmodel.tscn": ["SightDot"],
	"res://src/enemies/monster.tscn": [],
}
## Plausible albedo (sRGB): darker than this is unlike any real paint, cloth
## or polymer; brighter is snow. Metals are judged by reflectance, not here.
const MIN_ALBEDO: float = 0.1
const MAX_ALBEDO: float = 0.95


func test_only_real_light_sources_emit() -> void:
	for path: String in FIGURES:
		var allowed: Array = FIGURES[path]
		var root: Node = (load(path) as PackedScene).instantiate()
		add_child_autofree(root)
		for node: Node in root.find_children("*", "MeshInstance3D", true, false):
			for material: BaseMaterial3D in _standard_materials(node as MeshInstance3D):
				if material.emission_enabled:
					assert_has(allowed, String(node.name), "%s: %s glows" % [path, node.name])


func test_albedo_stays_in_a_plausible_range() -> void:
	for path: String in FIGURES:
		var root: Node = (load(path) as PackedScene).instantiate()
		add_child_autofree(root)
		for node: Node in root.find_children("*", "MeshInstance3D", true, false):
			for material: BaseMaterial3D in _standard_materials(node as MeshInstance3D):
				if material.emission_enabled or material.metallic >= 0.5:
					continue
				var brightest: float = maxf(material.albedo_color.r, maxf(material.albedo_color.g, material.albedo_color.b))
				assert_between(brightest, MIN_ALBEDO, MAX_ALBEDO, "%s: %s albedo" % [path, node.name])


func _standard_materials(mesh_instance: MeshInstance3D) -> Array[BaseMaterial3D]:
	var found: Array[BaseMaterial3D] = []
	if mesh_instance.mesh == null:
		return found
	for surface: int in mesh_instance.mesh.get_surface_count():
		var material: Material = mesh_instance.get_active_material(surface)
		if material is BaseMaterial3D:
			found.append(material as BaseMaterial3D)
	return found
