class_name FlyByAudio
extends Node
## The crack of a round passing close to the listener. It sounds from the
## point where the round came nearest, on the step it passed that point.
## A peer's own rounds only ever leave, so they are not listened for.


func _ready() -> void:
	Combat.rounds.round_flew.connect(_on_round_flew)


func _on_round_flew(shot: Shot, from: Vector3, to: Vector3, owned: bool) -> void:
	var sounds: WeaponSounds = shot.weapon.sounds
	var listener: Camera3D = get_viewport().get_camera_3d()
	if owned or sounds == null or listener == null:
		return
	var nearest: Vector3 = nearest_point_passed(from, to, listener.global_position)
	if not nearest.is_finite():
		return
	var distance: float = nearest.distance_to(listener.global_position)
	if distance >= sounds.fly_by_distance:
		return
	var loudness: float = 1.0 - distance / sounds.fly_by_distance
	Sounds.make(sounds.fly_by, WorldOrigin.to_world(nearest), loudness, 0, "a round passing")


## The point on the straight piece from `from` to `to` nearest to `point`,
## when the piece passes that nearest point; Vector3.INF when it is still
## approaching at `to` or was already leaving at `from`.
static func nearest_point_passed(from: Vector3, to: Vector3, point: Vector3) -> Vector3:
	var piece: Vector3 = to - from
	var length_squared: float = piece.length_squared()
	if length_squared <= 0.0:
		return Vector3.INF
	var along: float = (point - from).dot(piece) / length_squared
	if along < 0.0 or along >= 1.0:
		return Vector3.INF
	return from + piece * along
