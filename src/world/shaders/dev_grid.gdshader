shader_type spatial;
// World-space grid for greybox geometry. Minor lines sit on whole metres, so
// they stay put when the floating origin shifts by whole units; major lines
// can move, which is acceptable for a dev material.

uniform vec3 base_color : source_color = vec3(0.32, 0.36, 0.34);
uniform vec3 line_color : source_color = vec3(0.62, 0.68, 0.64);
uniform float cell_size = 1.0;
uniform float major_every = 8.0;
uniform float line_width = 0.03;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Line coverage for a grid of `size` metre cells. Edges are softened by one
// pixel and the lines fade out once cells get close to a pixel wide.
float grid(vec2 coord, float size, float width) {
	vec2 scaled = coord / size;
	vec2 pixel = fwidth(scaled);
	vec2 distance_to_line = abs(fract(scaled - 0.5) - 0.5);
	vec2 covered = 1.0 - smoothstep(vec2(width / size), vec2(width / size) + pixel, distance_to_line);
	float fade = 1.0 - clamp(max(pixel.x, pixel.y) * 3.0, 0.0, 1.0);
	return max(covered.x, covered.y) * fade;
}

void fragment() {
	vec3 weight = abs(world_normal);
	vec2 coord = world_position.xz;
	if (weight.x > weight.y && weight.x > weight.z) {
		coord = world_position.zy;
	} else if (weight.z > weight.y) {
		coord = world_position.xy;
	}
	float minor = grid(coord, cell_size, line_width) * 0.35;
	float major = grid(coord, cell_size * major_every, line_width * 2.0);
	ALBEDO = mix(base_color, line_color, max(minor, major));
	ROUGHNESS = 0.9;
}
