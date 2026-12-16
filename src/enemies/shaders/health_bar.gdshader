shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// World-space health bar that always faces the camera.

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec3 full_color : source_color = vec3(1.0, 0.55, 0.15);
uniform vec3 low_color : source_color = vec3(1.0, 0.12, 0.08);
uniform vec3 back_color : source_color = vec3(0.02, 0.02, 0.025);
uniform float glow = 2.2;
// Border thickness as a share of the bar's height.
uniform float border = 0.22;
// Width divided by height of the quad this is drawn on.
uniform float aspect = 10.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1],
		MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]
	);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 edge = min(UV, 1.0 - UV) * vec2(aspect, 1.0);
	float inside = step(border, min(edge.x, edge.y));
	float filled = step(UV.x, fill) * inside;
	vec3 bar = mix(low_color, full_color, smoothstep(0.15, 0.6, fill)) * glow;
	ALBEDO = mix(back_color, bar, filled);
	ALPHA = mix(0.75, 1.0, filled);
}
