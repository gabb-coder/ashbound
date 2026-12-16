shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Star-shaped burst for the muzzle flash, drawn on crossed quads.

uniform vec3 core_color : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 edge_color : source_color = vec3(1.0, 0.45, 0.1);
uniform float energy = 6.0;
uniform float ray_count = 5.0;

void fragment() {
	vec2 centred = UV - 0.5;
	float radius = length(centred) * 2.0;
	float angle = atan(centred.y, centred.x);
	float rays = pow(abs(cos(angle * ray_count * 0.5)), 6.0);
	float reach = mix(0.45, 1.0, rays);
	float body = 1.0 - smoothstep(0.0, reach, radius);
	vec3 color = mix(edge_color, core_color, body);
	ALBEDO = color * body * body * energy;
}
