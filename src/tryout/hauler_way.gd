class_name HaulerWay
extends RefCounted
## How the try-out's fetcher gets about on flat, open ground: where it is
## from you and you are from the lamp, its ring round you, and steering clear
## of the Standing Man and hot ground.

const LOOK_RATE: float = 7.0

var settings: HaulSettings
## Where the Standing Man is, and hot ground to keep off (INF for none),
## local.
var lamp: Vector3
var hot: Vector3

var _monster: Monster
var _player: Player


func _init(
	monster: Monster, player: Player, tuning: HaulSettings, lamp_at: Vector3, hot_at: Vector3
) -> void:
	_monster = monster
	_player = player
	settings = tuning
	lamp = lamp_at
	hot = hot_at


## Goes to `to` at `speed`, round whatever is in the way.
func go(to: Vector3, speed: float, delta: float) -> void:
	var here: Vector3 = _monster.global_position
	var way: Vector3 = _flat(to - here).normalized()
	var near: float = settings.keep_clear * 1.6
	for thing: Vector3 in [lamp, hot]:
		var from: Vector3 = _flat(here - thing)
		if thing.is_finite() and from.length() < near:
			way += from.normalized() * (near - from.length())
	way = way.normalized()
	_monster.drive(way * speed, MonsterMotor.yaw_of(way), delta)


func look_at_player(delta: float) -> void:
	var most: float = deg_to_rad(settings.max_head_yaw)
	var want: float = clampf(
		angle_difference(_monster.motor.facing, MonsterMotor.yaw_of(to_player())), -most, most
	)
	_monster.head_yaw = lerpf(_monster.head_yaw, want, 1.0 - exp(-LOOK_RATE * delta))


## How far round you it is from the side away from the lamp, radians.
func ring_angle() -> float:
	return (-to_lamp()).signed_angle_to(-to_player(), Vector3.UP)


## The point on its ring that far round.
func ring_point(angle: float) -> Vector3:
	var out: Vector3 = (-to_lamp()).normalized().rotated(Vector3.UP, angle)
	return _player.global_position + out * settings.ring_radius


func to_player() -> Vector3:
	return _flat(_player.global_position - _monster.global_position)


func to_lamp() -> Vector3:
	return _flat(lamp - _player.global_position)


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)
