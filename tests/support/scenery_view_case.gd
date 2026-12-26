class_name SceneryViewCase
extends StreamingCase
## Shared by the tests of drawn scenery: a view stepped by hand, since nothing
## is drawn without a screen.

const TICK: float = 1.0 / 60.0
const EYE_HEIGHT: float = 1.7
const RULES: SceneryRules = preload("res://src/world/scenery/default_scenery_rules.tres")
## Steps after which everything must be there.
const ENOUGH_STEPS: int = 20000

var view: SceneryView
var camera: Camera3D


func before_each() -> void:
	super()
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.far = 4000.0
	add_child_autofree(camera)
	camera.make_current()


func after_each() -> void:
	if is_instance_valid(view):
		view.free()
	view = null
	super()


func make_view(in_browser: bool = false) -> void:
	stream()
	fill()
	view = SceneryView.new()
	view.in_browser = in_browser
	add_child(view)
	view.set_process(true)


func fill(layout: SceneryLayout = null) -> void:
	manager.scenery = SceneryPlan.new(manager.generator, RULES, layout)


func look_from(canonical: Vector3) -> void:
	camera.global_position = WorldOrigin.to_local(canonical + Vector3.UP * EYE_HEIGHT)


## One small piece of work for every frame from now on.
func give_no_time() -> void:
	manager.frame_deadline = 0
	view.settings = view.settings.duplicate()
	view.settings.least_time = 0.0
	view.settings.web_least_time = 0.0
	view.settings.hurry_time = 0.0
	view.settings.web_hurry_time = 0.0


## As while the world is hidden: a frame does all it can. Goes on until all
## there is to see is drawn but the skyline, long after the world would be shown.
func draw_all() -> void:
	draw_within(view.settings.far_to)


## The same until all that is nearer than `within` m is drawn.
func draw_within(within: float) -> void:
	for turn: int in ENOUGH_STEPS:
		manager.frame_deadline = Time.get_ticks_usec() + 50000
		view._process(TICK)
		var at: Vector3 = WorldOrigin.to_world(camera.global_position)
		if view.is_ready_round(at) and view.is_made_round(at, within):
			return
	fail_test("the scenery was never drawn")
