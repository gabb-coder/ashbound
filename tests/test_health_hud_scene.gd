extends GutTest
## The HUD's health parts as the HUD scene is made once the game is up:
## what they show from the first frame, offline, and where the revive
## prompt sits among the HUD's other parts.

const HUD_SCENE: PackedScene = preload("res://src/ui/hud.tscn")

var _hud: CanvasLayer


func before_each() -> void:
	Combat.player_health._reset_entries()
	_hud = HUD_SCENE.instantiate()
	add_child_autofree(_hud)
	await wait_process_frames(1)


## Offline this peer is the host: it said the local player's health before
## the HUD existed, and the HUD shows it without waiting for a change.
func test_offline_the_health_number_shows_from_the_start() -> void:
	var panel: HudHealthPanel = _hud.get_node("%Vitals/HealthPanel")
	assert_eq(panel.get_number_text(), "100")
	assert_eq(panel.get_ratio(), 1.0)


## Both are centred across the screen just below its middle; one is drawn
## while the local player stands by a downed teammate, the other on a kill.
func test_the_revive_prompt_is_drawn_clear_of_the_kill_banner() -> void:
	var overlay: HudDownedOverlay = _hud.get_node("%Vitals/DownedOverlay")
	var banner: Control = _hud.get_node("%Banner")
	var baseline: float = overlay.get_global_rect().get_center().y + overlay.prompt_offset
	var top: float = baseline - overlay.detail_font.get_ascent(overlay.detail_font_size)
	var bottom: float = baseline + overlay.detail_font.get_descent(overlay.detail_font_size)
	var box: Rect2 = banner.get_global_rect()
	assert_gt(box.size.y, 0.0, "the banner has its place laid out")
	assert_true(
		top >= box.end.y or bottom <= box.position.y,
		"prompt %.0f to %.0f px, banner %.0f to %.0f px" % [top, bottom, box.position.y, box.end.y]
	)
