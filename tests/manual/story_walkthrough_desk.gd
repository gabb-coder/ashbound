extends RefCounted
## For story_walkthrough.gd: what the person at the desk does outside the
## game itself, on the start screen and the end card, by clicks and keys; and
## what free roam looks like, in words, to compare before and after a story.

## Where it is when it starts from far out, canonical m, and how it feels.
const FAR_OUT: Vector3 = Vector3(600.0, 0.0, 30.0)
const MENU: NodePath = ^"Main/LobbyMenu"
const HURT: float = 80.0
## As many choices as the end card can have.
const CHOICES: int = 3

## Main is this one's child, and is replaced by the story.
var _stage: Node


func _init(stage: Node) -> void:
	_stage = stage


## Clicks the button of the menu that goes by the unique name `called`.
func press_button(called: String) -> void:
	var at: Vector2 = _button(called).get_global_rect().get_center()
	for down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		click.global_position = at
		_stage.get_viewport().push_input(click, true)


## Presses the button that starts `chapter`.
func start(chapter: StringName) -> void:
	if chapter == &"ch1":
		press_button("Story")
	elif _stage.has_node(MENU) and _stage.get_node(MENU).has_node(^"%ColdAcre"):
		press_button("ColdAcre")
	else:
		Story.start_story(chapter)


## Takes the end card's first choice, which moves the crew on. With a card
## that has no such choice yet, the story is told itself.
func go_on() -> void:
	press_key(KEY_ENTER)
	if StoryChapters.next_chapter() != &"":
		push_warning("The end card does not go on")
		StoryChapters.go_on()


## Moves the end card's mark to the choice named `called`, and takes it.
func answer(called: String) -> void:
	for step: int in CHOICES:
		var marked: Control = _stage.get_viewport().gui_get_focus_owner()
		if marked != null and marked.name == called:
			break
		press_key(KEY_DOWN)
	press_key(KEY_ENTER)


func text_of(called: String) -> String:
	return _button(called).text


func press_key(key: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		_stage.get_viewport().push_input(event)


## The one thing here nobody can do from the desk: it would be two minutes of
## running, and something to be bitten by.
func go_far_and_get_hurt(player: Player) -> void:
	var at: Vector3 = FAR_OUT
	var ground: TerrainGenerator = (_stage.get_node(^"Main/ChunkManager") as ChunkManager).generator
	at.y = ground.height_at(at.x, at.z) + 0.2
	player.global_position = WorldOrigin.to_local(at)
	Combat.player_health.damage(NetManager.local_player_id(), HURT, at, &"claw")


## The vents' light, the glowing ground, the haze, the drones and what lives
## there. No spaces.
func describe_yard() -> String:
	var sandbox: Node = _stage.get_node(^"Main/Sandbox")
	var lights: PackedStringArray = []
	for light: Light3D in _stage.get_tree().get_nodes_in_group(StoryLevel.LIGHT_GROUP):
		lights.append("%.2f/%.2f/%x" % [light.light_energy, light.position.y, light.light_cull_mask])
	var ground: CSGBox3D = sandbox.get_node(^"Ground")
	var drawn: ShaderMaterial = ground.material_override
	if drawn == null:
		drawn = ground.material
	var glow: PackedStringArray = []
	for patch: Vector4 in drawn.get_shader_parameter(&"hot_spots") as PackedVector4Array:
		glow.append("%.2f/%.2f" % [patch.z, patch.w])
	var air: Environment = (sandbox.get_node(^"WorldEnvironment") as WorldEnvironment).environment
	var drones: PackedStringArray = []
	for drone: TargetDummy in _stage.get_tree().get_nodes_in_group(&"target_dummies"):
		drones.append("%s/%.0f/%.0f/%.1f/%s" % [
			drone.get_damageable().is_alive(), drone.get_hum().max_distance,
			drone.get_hum().level_db, drone.get_hum().pitch_semitones, drone.hides_when_down])
	var animals: Dictionary[StringName, int] = {}
	for monster: Monster in Combat.enemies.get_monsters():
		animals[monster.archetype.id] = animals.get(monster.archetype.id, 0) + 1
	return ("lights=%s glow=%s haze=%.5f/%.5f/%.5f drones=%s animals=%s level=%s places=%d" % [
		",".join(lights), ",".join(glow), air.fog_density, air.fog_height_density,
		air.volumetric_fog_density, ",".join(drones), str(animals).replace(" ", ""),
		(sandbox.get_node(^"StoryLevelLoader") as StoryLevelLoader).get_level() != null,
		_stage.get_tree().get_nodes_in_group(StoryLevel.PLACE_GROUP).size()])


func _button(called: String) -> Button:
	return _stage.get_node(MENU).get_node("%" + called) as Button
