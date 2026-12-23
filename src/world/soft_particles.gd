class_name SoftParticles
extends RefCounted
## Dust and embers whose material fades where they meet something solid.
## Compatibility, the browser's renderer, draws nothing at all of such a
## material (Godot 4.4.1), so there they do without the fade.


## Whether the renderer in use cannot draw them as they are.
static func are_lost() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Takes the fade away. The material is shared by every emitter of the kind,
## so this happens once.
static func harden(emitter: GPUParticles3D) -> void:
	var look: BaseMaterial3D = emitter.draw_pass_1.surface_get_material(0) as BaseMaterial3D
	if look != null and look.proximity_fade_enabled:
		look.proximity_fade_enabled = false
