extends GutTest
## The notice that the host has gone quiet.

const HUD_SCENE: PackedScene = preload("res://src/ui/hud.tscn")

var _notice: HudLinkNotice


func before_each() -> void:
	var hud: CanvasLayer = HUD_SCENE.instantiate()
	add_child_autofree(hud)
	_notice = hud.get_node("Root/LinkNotice")
	_notice.fade_seconds = 0.05


func _faded() -> Signal:
	return wait_seconds(3.0 * _notice.fade_seconds)


func test_stays_out_of_the_way_until_the_host_goes_quiet() -> void:
	assert_false(_notice.visible)
	EventBus.host_silent_changed.emit(true)
	await _faded()
	assert_true(_notice.visible)
	assert_eq(_notice.modulate.a, 1.0)


func test_goes_when_the_host_is_heard_again() -> void:
	EventBus.host_silent_changed.emit(true)
	await _faded()
	EventBus.host_silent_changed.emit(false)
	await _faded()
	assert_false(_notice.visible)


func test_goes_with_the_session() -> void:
	EventBus.host_silent_changed.emit(true)
	EventBus.session_ended.emit(NetManager.END_HOST_DISCONNECTED)
	await _faded()
	assert_false(_notice.visible)
