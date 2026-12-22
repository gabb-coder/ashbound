extends GutTest
## What the crosshair's hit marker and the damage numbers mark as critical:
## a zone of the target that does more than base damage, or, for a target
## this peer does not know, the head.

const HUD_SCENE: PackedScene = preload("res://src/ui/hud.tscn")
const DUMMY_SCENE: PackedScene = preload("res://src/enemies/target_dummy.tscn")

var _hud: CanvasLayer
var _crosshair: HudCrosshair
var _numbers: HudDamageNumbers


func before_each() -> void:
	GameState.menu_open = false
	_hud = HUD_SCENE.instantiate()
	add_child_autofree(_hud)
	_crosshair = _hud.get_node("Root/Crosshair")
	_numbers = _hud.get_node("Root/DamageNumbers")


func after_each() -> void:
	GameState.menu_open = false
	GameState.arcade_feedback = false
	GameState.reset()


func _local_id() -> int:
	return NetManager.local_peer_id()


## A beast whose throat does extra damage and whose head does not.
func _beast_id() -> int:
	var beast: Node3D = TargetFixtures.target(
		{&"throat": 2.5, &"head": 1.0, &"body": 1.0}, "ASHMAW"
	)
	add_child_autofree(beast)
	return TargetFixtures.damageable_of(beast).target_id


## The dummies: head x2.0, body x1.0.
func _dummy_id() -> int:
	var dummy: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(dummy)
	return (dummy.get_node("Damageable") as Damageable).target_id


## The id a target had before it was freed: no one knows it now.
func _gone_id() -> int:
	var beast: Node3D = TargetFixtures.target({&"throat": 2.5, &"head": 1.0})
	add_child(beast)
	var target_id: int = TargetFixtures.damageable_of(beast).target_id
	beast.free()
	assert_null(Combat.get_target(target_id))
	return target_id


## Confirms a hit by the local player and returns the marker it drew.
func _marker_for(target_id: int, zone: StringName) -> Color:
	EventBus.damage_dealt.emit(target_id, 20.0, zone, _local_id())
	assert_true(_crosshair.is_showing_hitmarker())
	return _crosshair.get_marker_color()


## Confirms a hit by the local player and returns whether the number it
## raised was drawn as critical. Its size and colour must agree.
func _number_is_critical(target_id: int, zone: StringName) -> bool:
	var before: int = _numbers.get_active_count()
	EventBus.damage_dealt.emit(target_id, 20.0, zone, _local_id())
	assert_eq(_numbers.get_active_count(), before + 1)
	var label: Label = _numbers.get_child(_numbers.get_child_count() - 1)
	var big: bool = label.get_theme_font_size(&"font_size") == _numbers.critical_font_size
	var hot: bool = label.get_theme_color(&"font_color") == _numbers.critical_color
	assert_eq(big, hot, "a critical number is both larger and hotter")
	return hot


func test_the_two_markers_look_different() -> void:
	assert_ne(_crosshair.critical_hit_color, _crosshair.hit_color)
	assert_ne(_numbers.critical_color, _numbers.color)
	assert_ne(_numbers.critical_font_size, _numbers.font_size)


func test_the_marker_is_critical_on_a_zone_that_does_extra_damage() -> void:
	var beast: int = _beast_id()
	assert_eq(_marker_for(beast, &"throat"), _crosshair.critical_hit_color, "x2.5")
	assert_eq(_marker_for(beast, &"head"), _crosshair.hit_color, "a x1.0 head is not")
	assert_eq(_marker_for(beast, &"body"), _crosshair.hit_color)


func test_the_marker_on_the_dummies_is_as_it_was() -> void:
	var dummy: int = _dummy_id()
	assert_eq(_marker_for(dummy, &"head"), _crosshair.critical_hit_color)
	assert_eq(_marker_for(dummy, &"body"), _crosshair.hit_color)


func test_the_marker_falls_back_to_the_head_for_an_unknown_target() -> void:
	var gone: int = _gone_id()
	assert_eq(_marker_for(gone, &"head"), _crosshair.critical_hit_color)
	assert_eq(_marker_for(gone, &"throat"), _crosshair.hit_color, "its zones went with it")


func test_damage_numbers_are_critical_on_a_zone_that_does_extra_damage() -> void:
	GameState.arcade_feedback = true
	var beast: int = _beast_id()
	assert_true(_number_is_critical(beast, &"throat"), "x2.5")
	assert_false(_number_is_critical(beast, &"head"), "a x1.0 head is not")
	assert_false(_number_is_critical(beast, &"body"))


func test_damage_numbers_on_the_dummies_are_as_they_were() -> void:
	GameState.arcade_feedback = true
	var dummy: int = _dummy_id()
	assert_true(_number_is_critical(dummy, &"head"))
	assert_false(_number_is_critical(dummy, &"body"))
