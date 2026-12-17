class_name WeaponFixtures
extends RefCounted
## Weapon data for tests: values simple enough to work results out by hand.


## A weapon that shoots exactly where it is aimed and kicks straight up by
## `climb_degrees` every shot.
static func steady(climb_degrees: float = 0.0) -> WeaponData:
	var data: WeaponData = WeaponData.new()
	data.spread = no_spread()
	data.recoil = straight_recoil(climb_degrees)
	data.zero_range = 0.0
	return data


static func no_spread() -> SpreadSettings:
	var spread: SpreadSettings = SpreadSettings.new()
	spread.hip_degrees = 0.0
	spread.aimed_degrees = 0.0
	spread.move_degrees_per_speed = 0.0
	spread.airborne_degrees = 0.0
	spread.per_shot_degrees = 0.0
	return spread


## Every shot climbs by the same amount, with no drift and nothing left to
## chance.
static func straight_recoil(climb_degrees: float) -> RecoilPattern:
	var pattern: RecoilPattern = RecoilPattern.new()
	pattern.climb_degrees = PackedFloat32Array([climb_degrees])
	pattern.drift_degrees = PackedFloat32Array([0.0])
	pattern.variation = 0.0
	pattern.aimed_scale = 1.0
	pattern.crouch_scale = 1.0
	return pattern
