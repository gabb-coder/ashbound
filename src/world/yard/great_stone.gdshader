shader_type spatial;
// Great cut stone that has stood in the weather for a long time: the works
// yard's towers, its arch, its steps, its flags. One photographed CC0 surface,
// a tint for each stone, and what rain, soot and lichen have done since.
//
// The meshes follow the vertex contract of scenery_surface.gdshader:
//   UV    metres along the stone
//   UV2.x how much ash can lie there (0 = none)
//   COLOR tint; its alpha is how sooted it is (0 to 1)
//
// It reads five textures a pixel. The streaks and the lichen are the same
// photo seen much larger, so they cost no texture of their own.

group_uniforms photo;
/** Surface albedo (sRGB photo). */
uniform sampler2D surface_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
/** Surface normal map, OpenGL convention (+Y up). */
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
/** Roughness in G. */
uniform sampler2D surface_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** Size of one photo on the stone, metres. */
uniform float tile_m = 1.5;
/** Mean linear albedo of the photo. */
uniform vec3 photo_mean = vec3(0.2);
/** Linear gain on the photo's albedo. */
uniform vec3 albedo_gain = vec3(1.0);
/** Share of the photo's colour kept (0 = grey). */
uniform float saturation : hint_range(0.0, 1.0) = 0.5;
/** Share of the photo's light and dark kept (0 = its mean alone). */
uniform float photo_contrast : hint_range(0.0, 1.0) = 0.8;
/** Roughness where the photo's is 0 and where it is 1. */
uniform float roughness_low : hint_range(0.0, 1.0) = 0.5;
uniform float roughness_high : hint_range(0.0, 1.0) = 1.0;
/** Strength of the photographed relief. */
uniform float normal_strength = 1.0;
uniform float specular_share : hint_range(0.0, 1.0) = 0.3;

group_uniforms weather;
/** Width and length of the largest streaks the rain has drawn down upright faces, metres. */
uniform vec2 streak_m = vec2(4.6, 46.0);
/** What a streak takes from the light a stone gives back (0 = nothing). */
uniform float streak_depth : hint_range(0.0, 1.0) = 0.45;
/** Lichen: its colour, linear, and how much of the palest patches it covers. */
uniform vec3 lichen_color = vec3(0.23, 0.22, 0.17);
uniform float lichen_share : hint_range(0.0, 1.0) = 0.35;
/** What soot leaves of a stone's colour. */
uniform vec3 soot_color = vec3(0.16, 0.145, 0.135);
/** The ash of the ground outside, linear. */
uniform vec3 ash_color = vec3(0.088, 0.081, 0.073);
/** How far a surface may lean and still hold all its ash, and lose the last of it: the upward part of its normal. */
uniform float ash_full = 0.9;
uniform float ash_none = 0.5;

global uniform vec3 world_origin_offset;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
// Everything laid on by place begins again after so many metres.
const float WRAP = 184.0;

varying vec3 at;
varying vec3 faces;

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

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + mod(world_origin_offset, vec3(WRAP));
	faces = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = UV / tile_m;
	vec3 photo = to_linear(texture(surface_albedo, uv).rgb);
	vec2 relief = (texture(surface_normal, uv).xy * 2.0 - 1.0) * normal_strength;
	float mean = dot(photo_mean, LUMA);
	float value = dot(photo, LUMA);
	float grain = clamp(value / mean, 0.0, 2.0) * 0.5;

	// Along the wall, whichever way it looks, and up it.
	float along = abs(faces.x) > abs(faces.z) ? at.z : at.x;
	float upright = 1.0 - smoothstep(0.35, 0.75, abs(faces.y));
	float run = dot(to_linear(texture(surface_albedo, vec2(along, at.y) / streak_m).rgb), LUMA) / mean;
	float broad = dot(to_linear(texture(surface_albedo, (at.xz + at.yy) / 23.0).rgb), LUMA) / mean;
	// Dark runs where the photo is dark, and a pale film where it is palest.
	float wet = smoothstep(1.02, 0.62, run) * upright;
	float film = smoothstep(1.15, 1.6, run) * upright;

	vec3 albedo = mix(photo_mean, mix(vec3(value), photo, saturation), photo_contrast) * albedo_gain;
	albedo *= COLOR.rgb * (1.0 + 0.3 * (clamp(broad, 0.4, 1.6) - 1.0));
	albedo *= 1.0 - streak_depth * wet * (0.7 + 0.3 * (1.0 - grain));
	albedo *= 1.0 + 0.22 * film;
	float lichen = smoothstep(1.12, 1.45, broad) * smoothstep(0.42, 0.62, grain) * lichen_share;
	albedo = mix(albedo, lichen_color * (0.6 + 0.8 * grain), lichen * (1.0 - COLOR.a));

	float soot = COLOR.a > 0.0 ? smoothstep(0.0, 1.0, COLOR.a * 1.5 - grain * 0.45) : 0.0;
	albedo *= mix(vec3(1.0), soot_color, soot);
	float roughness = mix(roughness_low, roughness_high, texture(surface_rough, uv).g);
	roughness = mix(roughness, 0.96, soot * 0.7);

	float lie = UV2.x * smoothstep(ash_none, ash_full, faces.y);
	float cover = lie > 0.0 ? smoothstep(grain - 0.2, grain + 0.25, lie * 1.2 - 0.1) : 0.0;
	albedo = mix(albedo, ash_color * (0.8 + 0.4 * grain), cover);
	roughness = mix(roughness, 0.96, cover);

	relief *= 1.0 - cover * 0.6;
	NORMAL = normalize(TANGENT * relief.x + BINORMAL * relief.y + NORMAL);
	ALBEDO = from_linear(clamp(albedo, vec3(0.008), vec3(0.8)));
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular_share;
}
