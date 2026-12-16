extends GPUParticles3D
## Embers and ash drifting through the air. The emitter stays centred on
## whichever camera is in use, so there are always some around the viewer
## without filling the whole world. Purely cosmetic.

## How far in front of the camera the emitter sits, so most particles are in
## view.
@export var lead_distance: float = 8.0


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var forward: Vector3 = -camera.global_basis.z
	forward.y = 0.0
	global_position = camera.global_position + forward.normalized() * lead_distance
