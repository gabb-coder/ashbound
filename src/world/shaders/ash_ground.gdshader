shader_type spatial;
// Scorched ground: ash and soot, split by cracks that glow in patches.
// Patterns are laid out in canonical world space (scene position plus the
// floating-origin offset), so they do not slide when the origin shifts.

global uniform vec3 world_origin_offset;

uniform vec3 ash_color : source_color = vec3(0.36, 0.33, 0.32);
uniform vec3 soot_color : source_color = vec3(0.12, 0.115, 0.125);
uniform vec3 ember_color : source_color = vec3(1.0, 0.33, 0.07);
// Crack cells per metre.
uniform float crack_scale = 0.24;
uniform float crack_width = 0.045;
uniform float ember_energy = 5.0;
// Share of the ground whose cracks glow.
uniform float ember_coverage : hint_range(0.0, 1.0) = 0.58;
uniform float pulse_speed = 0.7;
// Distance over which cracks fade out, so they never shimmer far away.
uniform float detail_fade_start = 45.0;
uniform float detail_fade_end = 130.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + world_origin_offset;
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(cell).x;
	float b = hash2(cell + vec2(1.0, 0.0)).x;
	float c = hash2(cell + vec2(0.0, 1.0)).x;
	float d = hash2(cell + vec2(1.0, 1.0)).x;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float total = 0.0;
	float amplitude = 0.5;
	for (int octave = 0; octave < 4; octave++) {
		total += value_noise(p) * amplitude;
		p = p * 2.03 + vec2(17.3, 9.1);
		amplitude *= 0.5;
	}
	return total;
}

// Distance to the nearest cell border (x) and a random value for the cell (y).
vec2 crack_field(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 nearest_offset = vec2(0.0);
	vec2 nearest_cell = vec2(0.0);
	float nearest = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 neighbour = vec2(float(x), float(y));
			vec2 offset = neighbour + hash2(cell + neighbour) - f;
			float distance_squared = dot(offset, offset);
			if (distance_squared < nearest) {
				nearest = distance_squared;
				nearest_offset = offset;
				nearest_cell = cell + neighbour;
			}
		}
	}
	float border = 8.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 neighbour = vec2(float(x), float(y));
			vec2 offset = neighbour + hash2(cell + neighbour) - f;
			vec2 between = offset - nearest_offset;
			if (dot(between, between) > 0.00001) {
				border = min(border, dot(0.5 * (nearest_offset + offset), normalize(between)));
			}
		}
	}
	return vec2(border, hash2(nearest_cell).x);
}

void fragment() {
	vec2 p = world_position.xz;
	float view_distance = length(VERTEX);
	float detail = 1.0 - smoothstep(detail_fade_start, detail_fade_end, view_distance);

	float broad = fbm(p * 0.3);
	float fine = fbm(p * 2.7);
	vec3 albedo = mix(soot_color, ash_color, smoothstep(0.2, 0.8, broad * 0.7 + fine * 0.35));

	vec2 warp = vec2(fbm(p * 0.9), fbm(p * 0.9 + 31.0)) - 0.5;
	vec2 field = crack_field(p * crack_scale + warp * 0.35);
	float border = field.x / crack_scale;
	float soften = fwidth(border) + 0.004;
	float crack = (1.0 - smoothstep(crack_width, crack_width + soften, border)) * detail;
	float halo = (1.0 - smoothstep(0.0, crack_width * 7.0, border)) * detail;

	float patch = smoothstep(1.0 - ember_coverage, 1.0 - ember_coverage + 0.22, fbm(p * 0.07 + 53.0));
	float pulse = 0.6 + 0.4 * sin(TIME * pulse_speed + field.y * 6.2831);
	float glow = patch * pulse;

	ALBEDO = mix(albedo, soot_color * 0.35, crack);
	EMISSION = ember_color * ember_energy * glow * (crack + halo * halo * 0.18);
	ROUGHNESS = mix(0.95, 0.55, crack);
	SPECULAR = 0.25;
}
