extends GutTest
## Filling a weapon up from the sledge (Weapon.refill), and breaking off a
## reload.

const WEAPON_SCENE: PackedScene = preload("res://src/weapons/weapon.tscn")
const MAGAZINE: int = 3
const RESERVE: int = 4
const RELOAD_SECONDS: float = 0.5

var _weapon: Weapon


func before_each() -> void:
	var data: WeaponData = WeaponFixtures.steady(1.0)
	data.magazine_size = MAGAZINE
	data.reserve_ammo = RESERVE
	data.reload_seconds = RELOAD_SECONDS
	_weapon = WEAPON_SCENE.instantiate()
	_weapon.data = data
	add_child_autofree(_weapon)
	# Time is advanced by hand so the tests do not depend on frame timing.
	_weapon.set_physics_process(false)


func test_fills_the_magazine_and_the_reserve_and_says_so() -> void:
	_weapon.ammo_in_magazine = 0
	_weapon.ammo_in_reserve = 1
	watch_signals(_weapon)
	_weapon.refill()
	assert_eq(_weapon.ammo_in_magazine, MAGAZINE)
	assert_eq(_weapon.ammo_in_reserve, RESERVE)
	assert_signal_emitted_with_parameters(_weapon, "ammo_changed", [MAGAZINE, RESERVE])


func test_never_takes_any_away() -> void:
	_weapon.ammo_in_reserve = RESERVE + 5
	_weapon.refill()
	assert_eq(_weapon.ammo_in_reserve, RESERVE + 5)


func test_ends_a_reload_under_way() -> void:
	_weapon.ammo_in_magazine = 1
	assert_true(_weapon.start_reload())
	watch_signals(_weapon)
	_weapon.refill()
	assert_false(_weapon.is_reloading())
	assert_signal_emitted_with_parameters(_weapon, "reload_changed", [false])
	_weapon._physics_process(RELOAD_SECONDS * 2.0)
	assert_eq(_weapon.ammo_in_magazine, MAGAZINE)
	assert_eq(_weapon.ammo_in_reserve, RESERVE, "No round is moved after")


func test_a_reload_broken_off_moves_nothing() -> void:
	_weapon.ammo_in_magazine = 1
	assert_true(_weapon.start_reload())
	_weapon.cancel_reload()
	_weapon._physics_process(RELOAD_SECONDS * 2.0)
	assert_eq([_weapon.ammo_in_magazine, _weapon.ammo_in_reserve], [1, RESERVE])
	watch_signals(_weapon)
	_weapon.cancel_reload()
	assert_signal_not_emitted(_weapon, "reload_changed")
	assert_true(_weapon.start_reload(), "And can be begun again")


func test_a_filled_weapon_fires() -> void:
	_weapon.ammo_in_magazine = 0
	_weapon.ammo_in_reserve = 0
	_weapon.refill()
	assert_true(_weapon.try_fire(Vector3(0.0, 1.0, 0.0), Vector3.FORWARD, []))
	Combat.rounds.clear()
