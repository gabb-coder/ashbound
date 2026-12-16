extends GutTest

const HUD_SCENE: PackedScene = preload("res://src/ui/hud.tscn")
const MAIN_SCENE: PackedScene = preload("res://src/main.tscn")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")


func _ammo_text(hud: Node) -> String:
	var label: Label = hud.get_node("AmmoLabel")
	return label.text


func test_shows_ammo_from_event_bus() -> void:
	var hud: Node = HUD_SCENE.instantiate()
	add_child_autofree(hud)
	assert_eq(_ammo_text(hud), "")
	EventBus.local_ammo_changed.emit(12, 90)
	assert_eq(_ammo_text(hud), "12 / 90")


func test_marks_reloading_until_it_finishes() -> void:
	var hud: Node = HUD_SCENE.instantiate()
	add_child_autofree(hud)
	EventBus.local_ammo_changed.emit(0, 90)
	EventBus.local_reload_changed.emit(true)
	assert_eq(_ammo_text(hud), "0 / 90  reloading")
	EventBus.local_ammo_changed.emit(30, 60)
	EventBus.local_reload_changed.emit(false)
	assert_eq(_ammo_text(hud), "30 / 60")


func test_main_scene_hud_shows_the_players_starting_ammo() -> void:
	var main: Node = MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var expected: String = "%d / %d" % [RIFLE.magazine_size, RIFLE.reserve_ammo]
	assert_eq(_ammo_text(main.get_node("HUD")), expected)


func test_hitmarker_shows_for_own_hits_only() -> void:
	var hud: Node = HUD_SCENE.instantiate()
	add_child_autofree(hud)
	var crosshair: ColorRect = hud.get_node("Crosshair")
	var other_peer: int = NetManager.local_peer_id() + 1

	EventBus.damage_dealt.emit(1, 20.0, &"body", other_peer)
	assert_false(hud.is_showing_hitmarker())
	assert_eq(crosshair.color, hud.crosshair_color)

	EventBus.damage_dealt.emit(1, 20.0, &"body", NetManager.local_peer_id())
	assert_true(hud.is_showing_hitmarker())
	assert_eq(crosshair.color, hud.hit_color)

	EventBus.damage_dealt.emit(1, 40.0, &"head", NetManager.local_peer_id())
	assert_eq(crosshair.color, hud.head_hit_color)

	await wait_seconds(hud.hitmarker_seconds + 0.1)
	assert_false(hud.is_showing_hitmarker())
	assert_eq(crosshair.color, hud.crosshair_color)
