extends GutTest

const HUD_SCENE: PackedScene = preload("res://src/ui/hud.tscn")
const MAIN_SCENE: PackedScene = preload("res://src/main.tscn")
const DUMMY_SCENE: PackedScene = preload("res://src/enemies/target_dummy.tscn")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")

var _hud: CanvasLayer


func before_each() -> void:
	GameState.menu_open = false
	_hud = HUD_SCENE.instantiate()
	add_child_autofree(_hud)


func after_each() -> void:
	GameState.menu_open = false
	GameState.arcade_feedback = false
	GameState.reset()


func _label_text(unique_name: String) -> String:
	var label: Label = _hud.get_node("%" + unique_name)
	return label.text


func _part(node_name: String) -> Node:
	return _hud.get_node("Root/" + node_name)


func _local_id() -> int:
	return NetManager.local_peer_id()


func test_shows_ammo_from_event_bus() -> void:
	assert_eq(_label_text("Magazine"), "")
	EventBus.local_weapon_changed.emit("Rifle", 30, 1.8)
	EventBus.local_ammo_changed.emit(12, 90)
	assert_eq(_label_text("Magazine"), "12")
	assert_eq(_label_text("Reserve"), "90")
	assert_eq(_label_text("WeaponName"), "RIFLE")
	assert_eq(_label_text("State"), "")


func test_warns_when_the_magazine_runs_low_or_empty() -> void:
	var panel: HudAmmoPanel = _part("AmmoPanel")
	EventBus.local_weapon_changed.emit("Rifle", 30, 1.8)
	EventBus.local_ammo_changed.emit(8, 90)
	assert_false(panel.is_low())
	EventBus.local_ammo_changed.emit(7, 90)
	assert_true(panel.is_low())
	assert_eq(_label_text("State"), HudAmmoPanel.STATE_LOW)
	EventBus.local_ammo_changed.emit(0, 90)
	assert_eq(_label_text("State"), HudAmmoPanel.STATE_EMPTY)


func test_marks_reloading_until_it_finishes() -> void:
	var panel: HudAmmoPanel = _part("AmmoPanel")
	EventBus.local_weapon_changed.emit("Rifle", 30, 0.4)
	EventBus.local_ammo_changed.emit(0, 90)
	EventBus.local_reload_changed.emit(true)
	assert_eq(_label_text("State"), HudAmmoPanel.STATE_RELOADING)
	assert_eq(panel.get_reload_progress(), 0.0)
	await wait_seconds(0.2)
	assert_between(panel.get_reload_progress(), 0.3, 0.8)
	EventBus.local_ammo_changed.emit(30, 60)
	EventBus.local_reload_changed.emit(false)
	assert_eq(_label_text("State"), "")
	assert_eq(_label_text("Magazine"), "30")
	assert_eq(panel.get_reload_progress(), 0.0)


func test_main_scene_hud_shows_the_players_weapon_and_starting_ammo() -> void:
	var main: Node = MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var hud: Node = main.get_node("HUD")
	assert_eq((hud.get_node("%Magazine") as Label).text, str(RIFLE.magazine_size))
	assert_eq((hud.get_node("%Reserve") as Label).text, str(RIFLE.reserve_ammo))
	assert_eq((hud.get_node("%WeaponName") as Label).text, RIFLE.display_name.to_upper())


func test_hitmarker_shows_for_own_hits_only() -> void:
	var crosshair: HudCrosshair = _part("Crosshair")
	EventBus.damage_dealt.emit(1, 20.0, &"body", _local_id() + 1)
	assert_false(_hud.is_showing_hitmarker())

	EventBus.damage_dealt.emit(1, 20.0, &"body", _local_id())
	assert_true(_hud.is_showing_hitmarker())
	assert_eq(crosshair.get_marker_color(), crosshair.hit_color)

	EventBus.damage_dealt.emit(1, 40.0, &"head", _local_id())
	assert_eq(crosshair.get_marker_color(), crosshair.head_hit_color)

	EventBus.enemy_killed.emit(1, _local_id(), Vector3.ZERO)
	assert_eq(crosshair.get_marker_color(), crosshair.kill_color)

	await wait_seconds(crosshair.hitmarker_seconds + 0.1)
	assert_false(_hud.is_showing_hitmarker())


func test_crosshair_ticks_sit_on_the_edge_of_the_shot_cone() -> void:
	var crosshair: HudCrosshair = _part("Crosshair")
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	camera.fov = 90.0
	var half_height: float = crosshair.get_viewport_rect().size.y * 0.5

	EventBus.local_spread_changed.emit(2.0)
	await wait_physics_frames(2)
	# At 90 degrees of view, half the screen height is 45 degrees off axis.
	assert_almost_eq(crosshair.get_gap(), tan(deg_to_rad(2.0)) * half_height, 0.01)

	camera.fov = 45.0
	var zoomed: float = tan(deg_to_rad(2.0)) / tan(deg_to_rad(22.5)) * half_height
	assert_almost_eq(crosshair.get_gap(), zoomed, 0.01, "the same cone looks wider zoomed in")


func test_crosshair_ticks_never_close_past_their_smallest_gap() -> void:
	var crosshair: HudCrosshair = _part("Crosshair")
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	EventBus.local_spread_changed.emit(0.0)
	await wait_physics_frames(2)
	assert_eq(crosshair.get_gap(), crosshair.min_gap)


func test_crosshair_moves_smoothly_between_the_steps_spread_changes_on() -> void:
	var crosshair: HudCrosshair = _part("Crosshair")
	EventBus.local_spread_changed.emit(1.0)
	await wait_physics_frames(2)
	EventBus.local_spread_changed.emit(2.0)
	assert_between(crosshair.get_shown_spread_degrees(), 1.0, 2.0)
	await wait_physics_frames(2)
	assert_eq(crosshair.get_shown_spread_degrees(), 2.0)


func test_compass_heading_follows_the_view_direction() -> void:
	assert_almost_eq(HudCompass.heading_from_forward(Vector3.FORWARD), 0.0, 0.001)
	assert_almost_eq(HudCompass.heading_from_forward(Vector3.RIGHT), 90.0, 0.001)
	assert_almost_eq(HudCompass.heading_from_forward(Vector3.BACK), 180.0, 0.001)
	assert_almost_eq(HudCompass.heading_from_forward(Vector3.LEFT), 270.0, 0.001)

	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	camera.rotation.y = -PI / 2.0
	await wait_process_frames(2)
	var compass: HudCompass = _part("Compass")
	assert_true(compass.visible)
	assert_almost_eq(compass.get_heading(), 90.0, 0.01)


func test_squad_list_shows_only_this_player_when_solo() -> void:
	var squad: HudSquadList = _part("SquadList")
	assert_eq(squad.get_header(), HudSquadList.HEADER_SOLO)
	assert_eq(squad.get_listed_peers(), [_local_id()] as Array[int])
	assert_eq(SquadNames.tag_of(_local_id()), SquadNames.TAG_YOU)
	assert_eq(SquadNames.name_of(_local_id()), "P1")


func test_squad_list_names_tags_and_measures_the_roster() -> void:
	var squad: HudSquadList = _part("SquadList")
	var other: int = _local_id() + 41
	GameState.add_player(other)
	GameState.add_player(_local_id())
	assert_eq(squad.get_listed_peers(), [_local_id(), other] as Array[int])
	assert_eq(SquadNames.name_of(_local_id()), "P1")
	assert_eq(SquadNames.name_of(other), "P2")
	assert_eq(SquadNames.tag_of(other), "")
	assert_eq(SquadNames.tag_of(NetManager.HOST_PEER_ID), SquadNames.TAG_YOU)

	assert_eq(squad.get_distance(other), -1, "unknown until both positions are known")
	GameState.set_player_position(_local_id(), Vector3(0.0, 0.0, 0.0))
	GameState.set_player_position(other, Vector3(30.0, 0.0, 40.0))
	assert_eq(squad.get_distance(other), 50)
	assert_eq(squad.get_distance(_local_id()), -1)
	GameState.clear_player_position(other)
	GameState.clear_player_position(_local_id())


func test_damage_numbers_are_off_unless_arcade_feedback_is_on() -> void:
	var numbers: HudDamageNumbers = _part("DamageNumbers")
	var dummy: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(dummy)
	var target_id: int = (dummy.get_node("Damageable") as Damageable).target_id
	EventBus.damage_dealt.emit(target_id, 20.0, &"body", _local_id())
	assert_eq(numbers.get_active_count(), 0, "off by default")
	GameState.arcade_feedback = true
	EventBus.damage_dealt.emit(target_id, 20.0, &"body", _local_id())
	assert_eq(numbers.get_active_count(), 1)


func test_damage_numbers_rise_for_own_hits_and_expire() -> void:
	GameState.arcade_feedback = true
	var numbers: HudDamageNumbers = _part("DamageNumbers")
	var dummy: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(dummy)
	var target_id: int = (dummy.get_node("Damageable") as Damageable).target_id

	EventBus.damage_dealt.emit(target_id, 20.0, &"body", _local_id() + 1)
	assert_eq(numbers.get_active_count(), 0, "other players' hits are not shown")
	EventBus.damage_dealt.emit(target_id + 1, 20.0, &"body", _local_id())
	assert_eq(numbers.get_active_count(), 0, "unknown targets are ignored")

	EventBus.damage_dealt.emit(target_id, 20.0, &"body", _local_id())
	EventBus.damage_dealt.emit(target_id, 40.0, &"head", _local_id())
	assert_eq(numbers.get_active_count(), 2)
	var shown: Label = numbers.get_child(numbers.get_child_count() - 1)
	assert_eq(shown.text, "40")

	await wait_seconds(numbers.lifetime_seconds + 0.2)
	assert_eq(numbers.get_active_count(), 0)


func test_damage_numbers_drop_the_oldest_beyond_the_limit() -> void:
	GameState.arcade_feedback = true
	var numbers: HudDamageNumbers = _part("DamageNumbers")
	var dummy: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(dummy)
	var target_id: int = (dummy.get_node("Damageable") as Damageable).target_id
	for _hit: int in numbers.max_numbers + 5:
		EventBus.damage_dealt.emit(target_id, 20.0, &"body", _local_id())
	assert_eq(numbers.get_active_count(), numbers.max_numbers)


func test_kill_feed_lists_own_kills_without_a_banner_by_default() -> void:
	var feed: HudKillFeed = _part("KillFeed")
	GameState.add_player(_local_id())
	EventBus.enemy_killed.emit(1, _local_id(), Vector3.ZERO)
	assert_false(feed.is_showing_banner(), "the banner is arcade feedback")
	assert_eq(feed.get_line_texts(), PackedStringArray([HudKillFeed.OWN_LINE]))


func test_kill_feed_banners_own_kills_and_lists_everyones() -> void:
	GameState.arcade_feedback = true
	var feed: HudKillFeed = _part("KillFeed")
	var other: int = _local_id() + 41
	GameState.add_player(_local_id())
	GameState.add_player(other)

	EventBus.enemy_killed.emit(1, other, Vector3.ZERO)
	assert_false(feed.is_showing_banner())
	assert_eq(feed.get_line_texts(), PackedStringArray([HudKillFeed.OTHER_LINE_FORMAT % "P2"]))

	EventBus.enemy_killed.emit(1, _local_id(), Vector3.ZERO)
	assert_true(feed.is_showing_banner())
	assert_eq(feed.get_line_texts().size(), 2)
	assert_eq(feed.get_line_texts()[1], HudKillFeed.OWN_LINE)

	for _kill: int in feed.max_lines + 3:
		EventBus.enemy_killed.emit(1, other, Vector3.ZERO)
	assert_eq(feed.get_line_texts().size(), feed.max_lines)


func test_fades_out_while_a_menu_is_open() -> void:
	var root: Control = _hud.get_node("%Root")
	assert_eq(root.modulate.a, 1.0)
	GameState.menu_open = true
	await wait_seconds(_hud.fade_seconds + 0.1)
	assert_eq(root.modulate.a, 0.0)
	GameState.menu_open = false
	await wait_seconds(_hud.fade_seconds + 0.1)
	assert_eq(root.modulate.a, 1.0)
