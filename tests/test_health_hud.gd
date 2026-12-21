extends GutTest
## The HUD's health parts: the Vitals container beside Root, the health bar,
## the damage direction arcs and the downed overlay. They only read EventBus
## and the session clock, so the signals are raised here directly.

const HUD_SCENE: PackedScene = preload("res://src/ui/hud.tscn")
const DOWNED: int = PlayerCondition.Kind.DOWNED
const DEAD: int = PlayerCondition.Kind.DEAD
const ALIVE: int = PlayerCondition.Kind.ALIVE
## Keeps countdowns clear of a whole second, so a frame cannot change them, s.
const CLOCK_MARGIN: float = 0.5

var _hud: CanvasLayer


func before_each() -> void:
	GameState.menu_open = false
	# Offline, as at startup: the local player's health is known before the HUD.
	Combat.player_health._reset_entries()
	_hud = HUD_SCENE.instantiate()
	add_child_autofree(_hud)


func after_each() -> void:
	GameState.menu_open = false
	GameState.reset()
	WorldOrigin.reset()


func _vital(node_name: String) -> Node:
	return _hud.get_node("%Vitals").get_node(node_name)


func _local_id() -> int:
	return NetManager.local_player_id()


func _now() -> float:
	return NetManager.session_time()


## How opaque `item` is drawn: its own modulate times every parent's.
func _drawn_alpha(item: CanvasItem) -> float:
	var alpha: float = 1.0
	var node: Node = item
	while node is CanvasItem:
		alpha *= (node as CanvasItem).modulate.a
		node = node.get_parent()
	return alpha


func test_vitals_sit_beside_root_and_stay_visible_with_the_menu_open() -> void:
	var vitals: Control = _hud.get_node("%Vitals")
	assert_eq(vitals.get_parent(), _hud, "a sibling of Root, not under it")
	assert_eq(vitals.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_true(_vital("HealthPanel") is HudHealthPanel)
	assert_true(_vital("DamageDirection") is HudDamageDirection)
	assert_true(_vital("DownedOverlay") is HudDownedOverlay)
	GameState.menu_open = true
	await wait_seconds(_hud.fade_seconds + 0.1)
	assert_eq(_drawn_alpha(_hud.get_node("%Root/Compass")), 0.0, "the rest fades out")
	for part: String in ["HealthPanel", "DamageDirection", "DownedOverlay"]:
		assert_eq(_drawn_alpha(_vital(part)), 1.0, "%s still shows" % part)
		assert_true((_vital(part) as CanvasItem).is_visible_in_tree())


func test_health_panel_shows_only_the_local_players_health() -> void:
	var panel: HudHealthPanel = _vital("HealthPanel")
	assert_eq(panel.get_ratio(), 1.0, "full until told otherwise")
	EventBus.player_health_changed.emit(_local_id() + 1, 10.0, 100.0)
	assert_eq(panel.get_ratio(), 1.0, "another player's health is not shown")
	assert_eq(panel.get_number_text(), "100", "what the host (offline, this peer) already said")
	EventBus.player_health_changed.emit(_local_id(), 71.2, 100.0)
	assert_almost_eq(panel.get_ratio(), 0.712, 0.0001)
	assert_eq(panel.get_number_text(), "72", "rounded up: 0 only when it is 0")
	assert_false(panel.is_danger())
	assert_eq(panel.get_bar_color(), panel.bar_color)
	EventBus.player_health_changed.emit(_local_id(), 30.0, 100.0)
	assert_false(panel.is_danger(), "danger is below 30%, not at it")
	EventBus.player_health_changed.emit(_local_id(), 29.0, 100.0)
	assert_true(panel.is_danger())
	assert_eq(panel.get_bar_color(), UiPalette.DANGER)


func test_health_trail_holds_then_drains_the_same_at_any_frame_rate() -> void:
	var panel: HudHealthPanel = _vital("HealthPanel")
	panel.set_process(false)
	# Both rates step whole frames to the same moments: 1/6 s, then 1/2 s.
	var held_until: float = 1.0 / 6.0
	var looked_at: float = 0.5
	assert_between(panel.trail_hold_seconds, held_until, looked_at, "the fixture fits the hold")
	var settled: Array[float] = []
	for rate: float in [30.0, 144.0]:
		EventBus.player_health_changed.emit(_local_id(), 100.0, 100.0)
		EventBus.player_health_changed.emit(_local_id(), 60.0, 100.0)
		assert_eq(panel.get_trail_ratio(), 1.0, "the trail starts where the blow landed")
		for _step: int in roundi(rate * held_until):
			panel._process(1.0 / rate)
		assert_eq(panel.get_trail_ratio(), 1.0, "held at %d Hz" % rate)
		for _step: int in roundi(rate * (looked_at - held_until)):
			panel._process(1.0 / rate)
		settled.append(panel.get_trail_ratio())
	assert_between(settled[0], 0.62, 0.95, "draining, not yet drained")
	assert_almost_eq(settled[0], settled[1], 0.001, "30 Hz and 144 Hz drain alike")
	EventBus.player_health_changed.emit(_local_id(), 100.0, 100.0)
	assert_eq(panel.get_trail_ratio(), 1.0, "healing leaves no trail")


func test_damage_arc_points_at_the_source_from_the_view() -> void:
	var eye: Vector3 = Vector3(3.0, 1.6, -2.0)
	var basis: Basis = Basis.IDENTITY
	assert_almost_eq(HudDamageDirection.bearing_degrees(basis, eye, eye + Vector3(0, 0, -9)), 0.0, 0.01)
	assert_almost_eq(HudDamageDirection.bearing_degrees(basis, eye, eye + Vector3(9, 4, 0)), 90.0, 0.01)
	assert_almost_eq(HudDamageDirection.bearing_degrees(basis, eye, eye + Vector3(0, -1, 9)), 180.0, 0.01)
	assert_almost_eq(HudDamageDirection.bearing_degrees(basis, eye, eye + Vector3(-9, 0, 0)), 270.0, 0.01)
	var looking_down: Basis = Basis.from_euler(Vector3(deg_to_rad(-89.0), 0.0, 0.0))
	assert_almost_eq(
		HudDamageDirection.bearing_degrees(looking_down, eye, eye + Vector3(9, 0, 0)), 90.0, 0.01,
		"pitch does not matter"
	)
	assert_true(is_nan(HudDamageDirection.bearing_degrees(basis, eye, eye + Vector3.UP)))


func test_damage_arcs_follow_the_camera_and_show_local_hurts_only() -> void:
	var arcs: HudDamageDirection = _vital("DamageDirection")
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	EventBus.player_hurt.emit(_local_id() + 1, 25.0, Vector3(0, 0, -10), &"test")
	assert_eq(arcs.get_active_count(), 0, "another player's hurt is not shown")
	for source: Vector3 in [Vector3(0, 0, -10), Vector3(10, 0, 0), Vector3(0, 0, 10)]:
		EventBus.player_hurt.emit(_local_id(), 25.0, source, &"test")
	var bearings: PackedFloat32Array = arcs.get_arc_bearings()
	assert_eq(bearings.size(), 3)
	assert_almost_eq(bearings[0], 0.0, 0.01, "ahead")
	assert_almost_eq(bearings[1], 90.0, 0.01, "to the right")
	assert_almost_eq(bearings[2], 180.0, 0.01, "behind")
	camera.rotation.y = -PI / 2.0
	assert_almost_eq(arcs.get_arc_bearings()[1], 0.0, 0.01, "turning to face it brings it ahead")
	camera.rotation.y = 0.0
	WorldOrigin.offset = Vector3i(0, 0, 1000)
	EventBus.player_hurt.emit(_local_id(), 25.0, Vector3(10, 0, 1000), &"test")
	assert_almost_eq(
		arcs.get_arc_bearings()[3], 90.0, 0.01, "sources are canonical; the camera is local"
	)


func test_damage_arcs_fade_over_their_time_and_scale_with_damage() -> void:
	var arcs: HudDamageDirection = _vital("DamageDirection")
	arcs.set_process(false)
	EventBus.player_hurt.emit(_local_id(), 1000.0, Vector3(0, 0, -10), &"test")
	EventBus.player_hurt.emit(_local_id(), 1.0, Vector3(0, 0, -10), &"test")
	assert_eq(arcs.get_arc_alpha(0), 1.0)
	assert_eq(arcs.get_arc_alpha(1), arcs.min_strength, "a scratch draws faint, but drawn")
	arcs._process(arcs.fade_seconds * 0.5)
	assert_almost_eq(arcs.get_arc_alpha(0), 0.5, 0.001)
	arcs._process(arcs.fade_seconds * 0.5 + 0.01)
	assert_eq(arcs.get_active_count(), 0)


func test_clock_counts_down_in_minutes_and_seconds_rounded_up() -> void:
	assert_eq(HudDownedOverlay.format_clock(30.0), "0:30")
	assert_eq(HudDownedOverlay.format_clock(29.2), "0:30")
	assert_eq(HudDownedOverlay.format_clock(59.5), "1:00")
	assert_eq(HudDownedOverlay.format_clock(90.5), "1:31")
	assert_eq(HudDownedOverlay.format_clock(0.2), "0:01")
	assert_eq(HudDownedOverlay.format_clock(0.0), "0:00")
	assert_eq(HudDownedOverlay.format_clock(-3.0), "0:00")


func test_downed_overlay_counts_down_bleed_out_then_respawn() -> void:
	var overlay: HudDownedOverlay = _vital("DownedOverlay")
	assert_eq(overlay.get_status_text(), "")
	EventBus.player_condition_changed.emit(_local_id() + 1, DOWNED, _now() + 20.0)
	assert_eq(overlay.get_status_text(), "", "another player's condition is not shown")
	EventBus.player_condition_changed.emit(_local_id(), DOWNED, _now() + 27.0 - CLOCK_MARGIN)
	assert_eq(overlay.get_status_text(), "BLEEDING OUT 0:27")
	EventBus.player_condition_changed.emit(_local_id(), DEAD, _now() + 5.0 - CLOCK_MARGIN)
	assert_eq(overlay.get_status_text(), "RESPAWN IN 5")
	EventBus.player_condition_changed.emit(_local_id(), ALIVE, _now() + 1.5)
	assert_eq(overlay.get_status_text(), "")


func test_downed_overlay_shows_who_is_reviving_the_local_player() -> void:
	var overlay: HudDownedOverlay = _vital("DownedOverlay")
	var other: int = _local_id() + 41
	GameState.add_player(_local_id())
	GameState.add_player(other)
	EventBus.player_condition_changed.emit(_local_id(), DOWNED, _now() + 30.0)
	EventBus.revive_progress_changed.emit(other + 1, other, _now(), _now() + 4.0)
	assert_eq(overlay.get_revive_text(), "", "someone else's revive")
	EventBus.revive_progress_changed.emit(_local_id(), other, _now() - 1.0, _now() + 3.0)
	assert_eq(overlay.get_revive_text(), "P2 REVIVING")
	assert_almost_eq(overlay.get_revive_progress(), 0.25, 0.02)
	EventBus.revive_progress_changed.emit(_local_id(), 0, 0.0, 0.0)
	assert_eq(overlay.get_revive_text(), "", "cancelled")
	assert_eq(overlay.get_revive_progress(), 0.0)
	EventBus.revive_progress_changed.emit(_local_id(), other, _now(), _now() + 4.0)
	EventBus.player_condition_changed.emit(_local_id(), ALIVE, _now() + 1.5)
	assert_eq(overlay.get_revive_text(), "", "done once the player is up")


func test_revive_prompt_names_the_bound_key_and_the_teammate() -> void:
	var overlay: HudDownedOverlay = _vital("DownedOverlay")
	var other: int = _local_id() + 41
	var third: int = _local_id() + 42
	for peer_id: int in [_local_id(), other, third]:
		GameState.add_player(peer_id)
	assert_eq(HudDownedOverlay.action_key_name(&"interact"), "E", "as project.godot binds it")
	EventBus.local_revive_target_changed.emit(third)
	assert_eq(overlay.get_prompt_text(), "HOLD [E] TO REVIVE P3")

	var bound: Array[InputEvent] = InputMap.action_get_events(&"interact")
	var rebound: InputEventKey = InputEventKey.new()
	rebound.keycode = KEY_F
	InputMap.action_erase_events(&"interact")
	InputMap.action_add_event(&"interact", rebound)
	var shown: String = overlay.get_prompt_text()
	InputMap.action_erase_events(&"interact")
	for event: InputEvent in bound:
		InputMap.action_add_event(&"interact", event)
	assert_eq(shown, "HOLD [F] TO REVIVE P3", "follows a rebinding")

	EventBus.revive_progress_changed.emit(third, _local_id(), _now(), _now() + 4.0)
	assert_eq(overlay.get_prompt_text(), "", "holding replaces the prompt")
	assert_eq(overlay.get_revive_text(), "REVIVING P3")
	EventBus.revive_progress_changed.emit(third, 0, 0.0, 0.0)
	assert_eq(overlay.get_revive_text(), "", "released")
	assert_eq(overlay.get_prompt_text(), "HOLD [E] TO REVIVE P3")
	EventBus.player_condition_changed.emit(_local_id(), DOWNED, _now() + 30.0)
	assert_eq(overlay.get_prompt_text(), "", "no prompt while down")
	EventBus.player_condition_changed.emit(_local_id(), ALIVE, _now())
	EventBus.local_revive_target_changed.emit(0)
	assert_eq(overlay.get_prompt_text(), "")


func test_squad_list_marks_downed_and_dead_teammates() -> void:
	var squad: HudSquadList = _hud.get_node("Root/SquadList")
	var other: int = _local_id() + 41
	GameState.add_player(_local_id())
	GameState.add_player(other)
	assert_eq(squad.get_status(other), "")
	EventBus.player_condition_changed.emit(other, DOWNED, _now() + 24.0 - CLOCK_MARGIN)
	assert_eq(squad.get_status(other), "DOWN 0:24")
	EventBus.player_condition_changed.emit(other, DEAD, _now() + 8.0)
	assert_eq(squad.get_status(other), "DEAD")
	EventBus.player_condition_changed.emit(_local_id(), DOWNED, _now() + 30.0)
	assert_eq(squad.get_status(_local_id()), "", "the overlay shows the local player's own")
	GameState.remove_player(other)
	assert_eq(squad.get_status(other), "", "forgotten when they leave")
