shader_type sky;
// Smoke-filled dusk: a dark zenith, a burning horizon around the sun, and a
// still layer of smoke lit from underneath.

uniform vec3 zenith_color : source_color = vec3(0.03, 0.04, 0.08);
uniform vec3 horizon_color : source_color = vec3(0.36, 0.15, 0.08);
uniform vec3 sun_glow_color : source_color = vec3(1.0, 0.42, 0.12);
uniform vec3 smoke_color : source_color = vec3(0.03, 0.028, 0.035);
uniform vec3 ground_color : source_color = vec3(0.03, 0.025, 0.025);
uniform float horizon_sharpness = 3.2;
uniform float smoke_cover : hint_range(0.0, 1.0) = 0.55;
uniform float sun_disc_size = 0.035;
uniform float energy = 1.0;

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash1(cell), hash1(cell + vec2(1.0, 0.0)), f.x),
		mix(hash1(cell + vec2(0.0, 1.0)), hash1(cell + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float total = 0.0;
	float amplitude = 0.5;
	for (int octave = 0; octave < 5; octave++) {
		total += value_noise(p) * amplitude;
		p = p * 2.07 + vec2(11.7, 5.3);
		amplitude *= 0.5;
	}
	return total;
}

void sky() {
	float height = EYEDIR.y;
	float upward = clamp(height, 0.0, 1.0);
	vec3 color = mix(horizon_color, zenith_color, 1.0 - pow(1.0 - upward, horizon_sharpness));

	float toward_sun = 0.0;
	if (LIGHT0_ENABLED) {
		toward_sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	}
	// Wide wash, tighter bloom and the disc itself.
	color += sun_glow_color * pow(toward_sun, 6.0) * 0.3 * (1.0 - upward * 0.6);
	color += sun_glow_color * pow(toward_sun, 80.0) * 0.9;
	color += vec3(1.0, 0.75, 0.5) * smoothstep(1.0 - sun_disc_size * 0.03, 1.0, toward_sun) * 5.0;

	if (height > 0.0) {
		vec2 uv = EYEDIR.xz / (height + 0.12);
		float density = fbm(uv * 0.55 + vec2(3.0, 1.0));
		float wisps = fbm(uv * 1.9 + vec2(40.0, 7.0));
		float cover = smoothstep(1.0 - smoke_cover, 1.0 - smoke_cover + 0.35, density * 0.75 + wisps * 0.3);
		// Underlit near the horizon and toward the sun.
		vec3 lit = smoke_color + horizon_color * 0.9 * pow(1.0 - upward, 3.0);
		lit += sun_glow_color * pow(toward_sun, 6.0) * 0.5;
		color = mix(color, lit, cover * smoothstep(0.0, 0.12, height));
	} else {
		color = mix(horizon_color * 0.6, ground_color, smoothstep(0.0, -0.25, height));
	}
	COLOR = color * energy;
}
