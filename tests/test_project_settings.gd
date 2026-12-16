extends GutTest
## Guards the project-wide contracts in CLAUDE.md that live in project.godot.

const PHYSICS_LAYERS: Array[String] = [
	"World", "PlayerBody", "EnemyBody", "Hitbox", "Interactable", "Projectile",
]
const AUTOLOADS: Array[String] = [
	"EventBus", "WorldOrigin", "GameState", "NetManager", "Combat",
]
const INPUT_ACTIONS: Array[String] = [
	"move_forward", "move_back", "move_left", "move_right",
	"jump", "sprint", "fire", "aim", "reload", "interact",
]


func test_physics_layer_names() -> void:
	for index: int in PHYSICS_LAYERS.size():
		var setting: String = "layer_names/3d_physics/layer_%d" % (index + 1)
		assert_eq(ProjectSettings.get_setting(setting, ""), PHYSICS_LAYERS[index])


func test_autoloads_are_registered() -> void:
	for autoload_name: String in AUTOLOADS:
		assert_not_null(
			get_tree().root.get_node_or_null(autoload_name), autoload_name
		)


func test_input_actions_exist() -> void:
	for action: String in INPUT_ACTIONS:
		assert_true(InputMap.has_action(action), action)
