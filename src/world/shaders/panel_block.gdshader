shader_type spatial;
// Plated basalt for structures: dark panels with seams, each a slightly
// different tone, and the occasional glowing strip. Laid out in canonical
// world space so the plating does not slide when the origin shifts.

global uniform vec3 world_origin_offset;

uniform vec3 base_color : source_color = vec3(0.15, 0.16, 0.185);
uniform vec3 seam_color : source_color = vec3(0.012, 0.012, 0.015);
uniform vec3 strip_color : source_color = vec3(1.0, 0.4, 0.1);
uniform float panel_size = 1.0;
uniform float seam_width = 0.018;
// Share of panels that carry a glowing strip.
uniform float strip_chance : hint_range(0.0, 1.0) = 0.12;
uniform float strip_energy = 2.6;
uniform float detail_fade_start = 40.0;
uniform float detail_fade_end = 110.0;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + world_origin_offset;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 weight = abs(world_normal);
	vec2 coord = world_position.xz;
	if (weight.x > weight.y && weight.x > weight.z) {
		coord = world_position.zy;
	} else if (weight.z > weight.y) {
		coord = world_position.xy;
	}
	float detail = 1.0 - smoothstep(detail_fade_start, detail_fade_end, length(VERTEX));

	vec2 scaled = coord / panel_size;
	vec2 cell = floor(scaled);
	vec2 f = fract(scaled);
	float tone = hash1(cell);
	float flicker = hash1(cell + 7.0);

	vec2 to_edge = min(f, 1.0 - f) * panel_size;
	float edge = min(to_edge.x, to_edge.y);
	float soften = fwidth(edge) + 0.002;
	float seam = (1.0 - smoothstep(seam_width, seam_width + soften, edge)) * detail;
	// A lighter lip just inside the seam reads as a bevel.
	float lip = (1.0 - smoothstep(seam_width, seam_width * 4.0, edge)) * (1.0 - seam) * detail;

	float has_strip = step(1.0 - strip_chance, tone);
	float along = smoothstep(0.14, 0.18, f.x) * (1.0 - smoothstep(0.82, 0.86, f.x));
	float across = 1.0 - smoothstep(0.035, 0.05, abs(f.y - 0.5));
	float strip = has_strip * along * across * detail;
	float breathe = 0.75 + 0.25 * sin(TIME * (0.6 + flicker) + flicker * 40.0);

	vec3 albedo = base_color * (0.75 + 0.5 * tone);
	albedo = mix(albedo, albedo * 1.6, lip * 0.5);
	ALBEDO = mix(albedo, seam_color, seam);
	EMISSION = strip_color * strip * strip_energy * breathe;
	METALLIC = 0.55;
	ROUGHNESS = mix(0.42 + 0.2 * tone, 0.9, seam);
}
