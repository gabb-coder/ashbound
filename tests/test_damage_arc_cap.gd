extends GutTest
## The HUD's damage direction arcs are capped: past max_arcs blows at once,
## the oldest arc is dropped so the newest always show. Raised on EventBus
## directly, as the HUD's other health tests do.

## How many blows land past the cap.
const EXTRA_BLOWS: int = 2
## How far round to the right each blow comes from after the last, degrees.
const BEARING_STEP: float = 10.0
## How far the blows come from, m, and how hard they land, hp.
const BLOW_DISTANCE: float = 10.0
const BLOW: float = 25.0

var _arcs: HudDamageDirection


func before_each() -> void:
	WorldOrigin.reset()
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	_arcs = HudDamageDirection.new()
	add_child_autofree(_arcs)
	_arcs.set_process(false)


func after_each() -> void:
	WorldOrigin.reset()


func test_damage_arcs_beyond_the_cap_drop_the_oldest() -> void:
	var blows: int = _arcs.max_arcs + EXTRA_BLOWS
	for blow: int in blows:
		var bearing: float = deg_to_rad(BEARING_STEP * blow)
		var source: Vector3 = Vector3(sin(bearing), 0.0, -cos(bearing)) * BLOW_DISTANCE
		EventBus.player_hurt.emit(NetManager.local_player_id(), BLOW, source, &"test")
	assert_eq(_arcs.get_active_count(), _arcs.max_arcs, "no more than max_arcs are drawn")
	var bearings: PackedFloat32Array = _arcs.get_arc_bearings()
	assert_eq(bearings.size(), _arcs.max_arcs)
	assert_almost_eq(bearings[0], BEARING_STEP * EXTRA_BLOWS, 0.01, "the oldest went first")
	assert_almost_eq(
		bearings[bearings.size() - 1], BEARING_STEP * (blows - 1), 0.01, "the newest is kept"
	)
