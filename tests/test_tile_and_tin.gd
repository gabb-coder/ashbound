extends GutTest
## The two surfaces Cold Acre brings: its broken roof tiles and its tin sheds.

const SURFACES: Array[String] = [
	"flesh", "armor", "dirt", "stone", "metal", "wood", "tile", "tin",
]


func test_tile_and_tin_answer_a_round_and_a_foot_as_the_others_do() -> void:
	var bursts: Dictionary[String, bool] = {}
	for id: String in SURFACES:
		var surface: SurfaceMaterial = load("res://src/world/surfaces/%s.tres" % id)
		assert_eq(surface.id, StringName(id))
		bursts[surface.impact_scene.resource_path] = true
	assert_eq(bursts.size(), SURFACES.size(), "no two surfaces share a burst")
	for id: String in ["tile", "tin"]:
		var surface: SurfaceMaterial = load("res://src/world/surfaces/%s.tres" % id)
		assert_not_null(surface.decal_texture, "%s keeps a mark" % id)
		assert_between(surface.decal_size, 0.02, 0.2)
		assert_between(surface.impulse_share, 0.0, 1.0)
		assert_eq(surface.impact_sound.get_problems(), PackedStringArray(), id)
		assert_eq(surface.footstep_sound.get_problems(), PackedStringArray(), id)
		var burst: ImpactBurst = surface.impact_scene.instantiate()
		add_child_autofree(burst)
		var layers: Array[Node] = burst.find_children("*", "GPUParticles3D")
		assert_gt(layers.size(), 1, id)
		for layer: Node in layers:
			assert_lte((layer as GPUParticles3D).lifetime, burst.lifetime_seconds, layer.name)
	assert_eq((load("res://src/world/surfaces/tile.tres") as SurfaceMaterial).footstep_sound.id, &"footstep_tile")
	assert_eq((load("res://src/world/surfaces/tin.tres") as SurfaceMaterial).impact_sound.id, &"impact_tin")
