shader_type spatial;
// What Cold Acre is made of: a photographed CC0 surface, laid as the thing is
// built (stones in courses, corrugated sheets, broken tiles, cloth), worn,
// burnt where it burnt, and with ash lying on whatever faces up.
//
// The meshes (FarmMesh) say for each corner what the place has seen:
//   UV    metres along the piece, so that grain follows a board
//   UV2.x how much ash can lie there (0 = none, swept or under a roof)
//   UV2.y how much smoother than the rest it is worn (0 to 1)
//   COLOR tint; its alpha is how burnt it is (0 to 1)
// Everything goes by the object's own space, so it stays where it is when
// WorldOrigin shifts the scene.

#include "res://src/world/shaders/world_lattice.gdshaderinc"

group_uniforms photo;
/** Surface albedo (sRGB photo). */
uniform sampler2D surface_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
/** Surface normal map, OpenGL convention (+Y up). */
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
/** Roughness in G (an ARM map, or a grey one). */
uniform sampler2D surface_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** Size of one photo on the surface, metres. */
uniform float tile_m = 1.5;
/** Linear gain on the photo's albedo. */
uniform vec3 albedo_gain = vec3(1.0);
/** Share of the photo's colour kept (0 = grey). */
uniform float saturation : hint_range(0.0, 1.0) = 1.0;
/** Share of the photo's light and dark kept (0 = its gain alone). */
uniform float photo_contrast : hint_range(0.0, 1.0) = 1.0;
/** Linear albedo the photo is levelled toward as photo_contrast falls. */
uniform vec3 photo_mean = vec3(0.15);
/** Roughness where the photo's is 0 and where it is 1. */
uniform float roughness_low : hint_range(0.0, 1.0) = 0.5;
uniform float roughness_high : hint_range(0.0, 1.0) = 1.0;
/** Strength of the photographed relief. */
uniform float normal_strength = 1.0;
uniform float specular_share : hint_range(0.0, 1.0) = 0.5;
/** Metalness of the bare, bright parts of the photo; its coloured parts are rust. */
uniform float metal_share : hint_range(0.0, 1.0) = 0.0;
/** Peak brightness change over metres (0.2 = +-20 %). */
uniform float broad_tone = 0.15;

group_uniforms masonry;
/** Height of a course of stones, metres (0 = none). */
uniform float course_m = 0.0;
/** Middling length of a stone, metres. */
uniform float stone_m = 0.42;
/** Half width of a joint, metres. */
uniform float joint_m = 0.004;
/** How far from a joint a stone begins to round off, metres. */
uniform float round_m = 0.05;
/** Peak brightness change from stone to stone. */
uniform float stone_tone = 0.3;
uniform vec3 mortar_color = vec3(0.075, 0.066, 0.054);
/** Share of the wall still under limewash and plaster. */
uniform float plaster : hint_range(0.0, 1.0) = 0.0;
uniform vec3 plaster_color = vec3(0.36, 0.33, 0.28);

group_uniforms sheet;
/** From wave to wave of a corrugated sheet, metres (0 = flat). */
uniform float wave_m = 0.0;
/** Depth of a wave from crest to trough, metres. */
uniform float wave_depth_m = 0.018;

group_uniforms rubble;
/** Middling size of the broken pieces the ground is covered with, metres (0 = none). */
uniform float shard_m = 0.0;
/** How far a piece lies out of the level at most, as the slope of its face; much more, and under a low sun one is black and the next glares. */
uniform float shard_tilt = 0.07;
/** What lies between them. */
uniform vec3 crumb_color = vec3(0.066, 0.056, 0.048);

group_uniforms cloth;
/** From thread to thread, metres (0 = not woven). */
uniform float weave_m = 0.0;

group_uniforms weather;
uniform vec3 ash_color = vec3(0.088, 0.081, 0.073);
/** The ash that lies on things: the photo the ground outside is made of (forest_ground_04), its relief and its roughness (G). Seen from above, it runs on from one piece to the next. */
uniform sampler2D ash_photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ash_relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ash_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** Size of that photo on the ground, metres. */
uniform float ash_tile_m = 1.6;
/** Mean linear luminance of that photo; it is levelled to ash_color. */
uniform float ash_photo_mean = 0.114;
/** Share of its light and dark kept, and strength of its relief: what drifts is finer than what it drifted from. */
uniform float ash_contrast : hint_range(0.0, 1.0) = 0.75;
uniform float ash_relief_strength = 0.8;
/** Height above the ground up to which dust is splashed on it, metres (0 = none). */
uniform float splash_m = 0.0;
uniform vec3 char_color = vec3(0.022, 0.02, 0.019);
uniform vec3 scorch_color = vec3(0.42, 0.34, 0.27);

group_uniforms pale_patches;
/** Paler patches where something hung on a wall of constant x: the x of the wall, metres. */
uniform float patch_plane = -1000.0;
/** Each: z of its middle, top, bottom, half its width; metres. */
uniform vec4 patches[5];
/** Peak brightening there. */
uniform float patch_gain = 1.6;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

varying vec3 at;
varying float faces_up;
varying vec3 facing;

// The browser's renderer works in sRGB until after this shader
// (gles3/shaders/scene.glsl). Everything here is linear, in both.
vec3 to_linear(vec3 colour) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return pow(colour, vec3(2.2));
#else
	return colour;
#endif
}

vec3 from_linear(vec3 colour) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return pow(colour, vec3(1.0 / 2.2));
#else
	return colour;
#endif
}

float grain(vec2 p, int seed) {
	ivec2 c = ivec2(floor(p)) + ivec2(seed * 7919, seed * 104729);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash22(c).x, hash22(c + ivec2(1, 0)).x, f.x),
		mix(hash22(c + ivec2(0, 1)).x, hash22(c + ivec2(1, 1)).x, f.x), f.y
	);
}

// Where the end of stone `number` of course `row` is, in stones.
float stone_end(int number, int row) {
	return float(number) + (hash22(ivec2(number, row)).x - 0.5) * 0.72;
}

// Broken courses of rubble. Returns the distance to the nearest joint, metres;
// `toward` is the way to it and `tone` a random value of the stone.
float stones(vec2 m, out vec2 toward, out vec2 tone) {
	m += (vec2(grain(m * 3.3, 1), grain(m * 3.3, 2)) - 0.5) * 0.055
			+ (vec2(grain(m * 11.0, 17), grain(m * 11.0, 18)) - 0.5) * 0.02;
	float height = m.y / course_m;
	int row = int(floor(height));
	// Courses are not all as high as each other.
	float lift = (hash22(ivec2(row, 77)).x - 0.5) * 0.55;
	float next = 1.0 + (hash22(ivec2(row + 1, 77)).x - 0.5) * 0.55;
	float in_row = height - float(row);
	if (in_row < lift) {
		row -= 1;
		in_row += 1.0;
		next = 1.0 + lift;
		lift = (hash22(ivec2(row, 77)).x - 0.5) * 0.55;
	} else if (in_row > next) {
		row += 1;
		in_row -= 1.0;
		lift = next - 1.0;
		next = 1.0 + (hash22(ivec2(row + 1, 77)).x - 0.5) * 0.55;
	}
	vec2 course = hash22(ivec2(row, 91));
	float size = stone_m * mix(0.6, 1.7, course.x);
	float along = m.x / size + course.y * 13.0;
	int number = int(floor(along));
	if (along < stone_end(number, row)) {
		number -= 1;
	} else if (along > stone_end(number + 1, row)) {
		number += 1;
	}
	tone = hash22(ivec2(number * 3 + 5, row * 7 + 11));
	float left = (along - stone_end(number, row)) * size;
	float right = (stone_end(number + 1, row) - along) * size;
	float below = (in_row - lift) * course_m;
	float above = (next - in_row) * course_m;
	float side = min(left, right);
	float bed = min(below, above);
	toward = side < bed ? vec2(left < right ? -1.0 : 1.0, 0.0) : vec2(0.0, below < above ? -1.0 : 1.0);
	return min(side, bed);
}

void vertex() {
	at = VERTEX;
	facing = NORMAL;
	faces_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec2 m = UV;
	float footprint = max(length(dFdx(m)), length(dFdy(m)));
	float detail = 1.0 - smoothstep(0.01, 0.05, footprint);
	float burn = COLOR.a;
	float broad = grain(at.xz * 0.45 + at.yy * vec2(0.4, 0.7), 3) * 0.6
			+ grain(at.xz * 1.7 + at.yy * vec2(1.6, 1.1), 4) * 0.4;
	float fine = grain(m * 9.0, 5) * 0.6 + grain(m * 31.0, 6) * 0.4;
	float speck = grain(m * 95.0, 7);

	vec2 uv = m / tile_m;
	vec3 photo = to_linear(texture(surface_albedo, uv).rgb);
	float value = dot(photo, LUMA);
	float coloured = (max(photo.r, max(photo.g, photo.b)) - min(photo.r, min(photo.g, photo.b)))
			/ max(max(photo.r, max(photo.g, photo.b)), 0.001);
	vec3 albedo = mix(photo_mean, mix(vec3(value), photo, saturation), photo_contrast) * albedo_gain;
	float roughness = mix(roughness_low, roughness_high, texture(surface_rough, uv).g);
	float bright = metal_share * (1.0 - smoothstep(0.18, 0.5, coloured));
	vec2 relief = (texture(surface_normal, uv).xy * 2.0 - 1.0) * normal_strength;
	float occlusion = 1.0;

	albedo *= COLOR.rgb * (1.0 + broad_tone * (2.0 * broad - 1.0));

	if (course_m > 0.0) {
		vec2 toward;
		vec2 tone;
		float edge = stones(m, toward, tone);
		float soften = fwidth(m.x) + fwidth(m.y) + 0.004;
		float joint = (1.0 - smoothstep(joint_m, joint_m + soften, edge)) * detail;
		vec3 stone = albedo * (1.0 + stone_tone * (2.0 * tone.x - 1.0))
				* mix(vec3(1.06, 1.0, 0.92), vec3(0.94, 1.0, 1.05), tone.y);
		float curve = (1.0 - smoothstep(joint_m, round_m, edge)) * detail;
		relief += vec2(toward.x, -toward.y) * curve * curve * 0.75 * (1.0 - joint);
		// Each stone was laid a little out of true.
		relief += (tone - 0.5) * 0.22 * detail;
		albedo = mix(stone, mortar_color * COLOR.rgb * (0.8 + 0.4 * fine), joint);
		roughness = mix(roughness, 0.96, joint);
		occlusion *= mix(1.0, 0.85, joint);
		if (plaster > 0.0) {
			float hold = grain(m * 0.9, 8) * 0.5 + grain(m * 3.1, 9) * 0.3 + fine * 0.2;
			float gone = 1.0 - plaster + burn * 0.5;
			float rim = smoothstep(gone - 0.012 - footprint, gone + footprint, hold);
			float lip = rim * (1.0 - smoothstep(gone, gone + 0.05, hold));
			vec3 lime = plaster_color * COLOR.rgb * (0.86 + 0.16 * broad + 0.1 * fine);
			// Its broken edge is a paler line, and the wall is dark under it.
			albedo = mix(albedo * mix(0.7, 1.0, smoothstep(gone - 0.09, gone - 0.03, hold)),
					lime * (1.0 + 0.25 * lip), rim);
			vec2 trowel = vec2(grain(m * 5.0, 10), grain(m * 5.0, 11)) - 0.5;
			relief = mix(relief, trowel * 0.22 + (fine - 0.5) * 0.12, rim);
			roughness = mix(roughness, 0.8 + 0.14 * fine, rim);
			occlusion = mix(occlusion, 1.0, rim);
		}
	}

	if (shard_m > 0.0) {
		vec2 bend = vec2(grain(m * 4.0, 12), grain(m * 4.0, 13)) * 0.7 + vec2(fine, speck) * 0.12;
		vec2 field = crack_field(m, vec2(0.0), shard_m, bend);
		float gap = 1.0 - smoothstep(0.012, 0.03 + (footprint * 2.0 + 0.004) / shard_m, field.x);
		// Some lie flat, some on edge, some have gone under.
		float sunk = smoothstep(0.5, 0.62, fract(field.y * 7.3) * 0.55 + fine * 0.25 + broad * 0.2);
		float tone = fract(field.y * 13.7);
		albedo *= mix(0.65, 1.15, tone);
		relief += (vec2(fract(field.y * 5.1), fract(field.y * 9.7)) - 0.5) * 2.0 * shard_tilt * detail;
		// Where one has gone under, small bits of others lie in the ash.
		vec2 bits = crack_field(m, vec2(0.37), shard_m * 0.36, bend.yx);
		float bit = smoothstep(0.05, 0.14, bits.x) * step(0.45, bits.y) * detail;
		vec3 crumbs = mix(crumb_color * (0.7 + 0.6 * speck), albedo * mix(0.7, 1.1, fract(bits.y * 9.1)), bit);
		float lost = max(gap * detail, sunk);
		albedo = mix(albedo, crumbs, lost);
		roughness = mix(roughness, 0.98, lost);
		occlusion *= mix(1.0, 0.75, gap * detail);
	}

	if (weave_m > 0.0) {
		float seen = 1.0 - smoothstep(0.12, 0.5, footprint / weave_m);
		vec2 thread = sin(m * TAU / weave_m);
		albedo *= 1.0 + 0.16 * thread.x * thread.y * seen;
		relief += vec2(cos(m.x * TAU / weave_m), cos(m.y * TAU / weave_m)) * 0.3 * seen;
	}

	if (metal_share > 0.0) {
		// Rust runs down from the nails and creeps in from the edges.
		float run = grain(vec2(m.x * 7.0, m.y * 0.8), 14) * 0.6 + broad * 0.4;
		float rust = smoothstep(0.62, 0.78, run + burn * 0.4) * 0.75;
		vec3 oxide = vec3(0.12, 0.052, 0.026) * (0.6 + 0.8 * fine);
		albedo = mix(albedo, oxide, rust);
		bright *= 1.0 - rust;
		roughness = mix(roughness, 0.92, rust);
	}

	float ember_free = burn * 1.2;
	if (burn > 0.0) {
		float bite = fine * 0.55 + broad * 0.45;
		float scorch = smoothstep(bite - 0.4, bite, ember_free);
		float coal = smoothstep(bite, bite + 0.18, ember_free);
		albedo *= mix(vec3(1.0), scorch_color, scorch);
		albedo = mix(albedo, char_color * (0.7 + 0.8 * speck), coal);
		// Coal is cracked across the grain, and shines a little.
		vec2 crackle = vec2(grain(m * vec2(60.0, 24.0), 15), grain(m * vec2(60.0, 24.0), 16)) - 0.5;
		relief += crackle * 0.9 * coal * detail;
		roughness = mix(roughness, 0.72 + 0.2 * fine, coal);
		bright *= 1.0 - coal;
	}

	if (patch_plane > -999.0 && abs(at.x - patch_plane) < 0.03) {
		float pale = 0.0;
		for (int index = 0; index < 5; index++) {
			vec4 spot = patches[index];
			float down = (spot.y - at.y) / max(spot.y - spot.z, 0.001);
			// As a coat hangs: from a peg, over its own shoulders, wider to the hem.
			float half_width = spot.w * (0.2 + 0.52 * smoothstep(0.0, 0.2, down) + 0.28 * down);
			float blur = 0.05 + 0.05 * clamp(down, 0.0, 1.0);
			float across = 1.0 - smoothstep(half_width - blur, half_width + blur * 0.5,
					abs(at.z - spot.x) + (fine - 0.5) * 0.05 + (broad - 0.5) * 0.06);
			pale = max(pale, across * smoothstep(-0.07, 0.03, down) * (1.0 - smoothstep(0.9, 1.05, down)));
		}
		albedo *= mix(1.0, patch_gain, pale);
		roughness = mix(roughness, roughness * 0.93, pale);
	}

	if (splash_m > 0.0) {
		float low = 1.0 - smoothstep(0.0, splash_m, at.y + (broad - 0.5) * splash_m);
		float dust = low * 0.75 * (1.0 - smoothstep(0.7, 0.9, abs(faces_up)));
		albedo = mix(albedo, ash_color * (0.8 + 0.3 * fine), dust);
		roughness = mix(roughness, 0.97, dust);
		bright *= 1.0 - dust;
	}

	// Ash lies on what faces up, and thinly on what leans.
	float lie = UV2.x * smoothstep(0.35, 0.85, faces_up);
	float drift = fine * 0.45 + broad * 0.55;
	float cover = lie > 0.0 ? smoothstep(drift - 0.12, drift + 0.16, lie * 1.25 - 0.12) : 0.0;
	roughness = clamp(roughness - UV2.y * 0.5, 0.05, 1.0);
	vec2 lies_at = at.xz / ash_tile_m;
	vec2 lies_dx = dFdx(lies_at);
	vec2 lies_dy = dFdy(lies_at);
	if (cover > 0.0) {
		float grains = dot(to_linear(textureGrad(ash_photo, lies_at, lies_dx, lies_dy).rgb), LUMA) / ash_photo_mean;
		vec3 ash = ash_color * mix(1.0, grains, ash_contrast) * (0.86 + 0.28 * broad);
		vec2 lean = (textureGrad(ash_relief, lies_at, lies_dx, lies_dy).xy * 2.0 - 1.0) * ash_relief_strength;
		// Mapped straight down: the photo's right is +X, its up is -Z.
		vec3 leans = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * vec3(lean.x, 0.0, -lean.y);
		albedo = mix(albedo, ash, cover);
		roughness = mix(roughness, mix(0.85, 1.0, textureGrad(ash_rough, lies_at, lies_dx, lies_dy).g), cover);
		relief = mix(relief, vec2(dot(leans, TANGENT), dot(leans, BINORMAL)), cover);
	}
	bright *= 1.0 - cover;
	occlusion = mix(occlusion, 1.0, cover);

	if (wave_m > 0.0) {
		float seen = 1.0 - smoothstep(0.15, 0.5, fwidth(m.x) / wave_m);
		float turn = m.x * TAU / wave_m;
		relief.x -= cos(turn) * wave_depth_m * 0.5 * TAU / wave_m * seen;
		occlusion *= mix(1.0, 0.72 + 0.28 * sin(turn), 0.6 * seen);
	}

	relief *= mix(0.35, 1.0, detail);
	vec3 bent = normalize(vec3(relief, 1.0));
	NORMAL = normalize(TANGENT * bent.x + BINORMAL * bent.y + NORMAL * bent.z);
	ALBEDO = from_linear(clamp(albedo, vec3(0.012), vec3(0.8)));
	ROUGHNESS = clamp(roughness, 0.05, 1.0);
	METALLIC = bright;
	SPECULAR = specular_share;
	AO = occlusion;
	AO_LIGHT_AFFECT = 0.25;
}
