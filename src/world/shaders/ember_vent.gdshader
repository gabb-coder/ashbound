shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// A patch of ground that glows from below. Drawn on a flat quad.

uniform vec3 core_color : source_color = vec3(1.0, 0.75, 0.35);
uniform vec3 rim_color : source_color = vec3(1.0, 0.22, 0.03);
uniform float energy = 3.0;
uniform float pulse_speed = 1.3;

void fragment() {
	float radius = length(UV - 0.5) * 2.0;
	float angle = atan(UV.y - 0.5, UV.x - 0.5);
	float ragged = 0.82 + 0.18 * sin(angle * 7.0 + TIME * 0.4) * sin(angle * 3.0 - TIME * 0.25);
	float body = 1.0 - smoothstep(0.0, ragged, radius);
	float pulse = 0.8 + 0.2 * sin(TIME * pulse_speed);
	vec3 color = mix(rim_color, core_color, body * body);
	ALBEDO = color * body * body * energy * pulse;
}
