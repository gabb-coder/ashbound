shader_type spatial;
// Cast stone and basalt for structures: a photographed CC0 surface laid in
// panels with recessed joints. Everything is mapped in the object's own space
// (box-local metres, dominant-axis projection), so the pattern is fixed to each
// block and never slides when WorldOrigin shifts the scene. Each block gets its
// own texture offset and panel tones from a hash of its canonical position.

#include "res://src/world/shaders/world_lattice.gdshaderinc"

global uniform vec3 world_origin_offset;
/** How far Compatibility is told that it works in sRGB here: at 1 a block is as bright there as in the other renderers, at 0 albedo_gain is laid on the sRGB value, which makes it several times too bright. The Look's. */
global uniform float block_gain_linear;

group_uniforms surface;
/** Surface albedo (sRGB photo). */
uniform sampler2D surface_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
/** Surface normal map, OpenGL convention (+Y up). */
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
/** Packed R = ambient occlusion, G = roughness, B = metal (unused). */
uniform sampler2D surface_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** Size of one texture tile on the surface, metres. */
uniform float tile_m = 2.5;
/** Linear gain on the photo's albedo, to bring it into the material's real range. */
uniform vec3 albedo_gain = vec3(1.0);
/** Share of the photo's colour kept (0 = grey, 1 = as photographed). */
uniform float saturation : hint_range(0.0, 1.0) = 1.0;
/** Highest linear albedo after the gain (fresh snow is about 0.9), so a lifted photo's rare bright texels stay plausible. */
uniform float albedo_max : hint_range(0.0, 1.0) = 0.9;
/** Roughness where the photo's roughness is 0 and where it is 1 (dimensionless). */
uniform float roughness_low : hint_range(0.0, 1.0) = 0.5;
uniform float roughness_high : hint_range(0.0, 1.0) = 1.0;
/** Strength of the photographed normal detail (1 = as published). */
uniform float normal_strength = 1.0;

group_uniforms panels;
/** Panel size, metres. */
uniform float panel_size = 1.0;
/** Half width of the recessed joint between panels, metres (0 = no joints). */
uniform float seam_width = 0.018;
/** Albedo multiplier inside the joints (soot and occlusion in the recess). */
uniform float seam_darkening = 0.4;
/** Tilt of the bevel next to a joint (0 = flat, 1 = 45 degrees). */
uniform float bevel_tilt = 0.35;
/** Peak brightness change between panels (0.1 = +-10 %). */
uniform float panel_tone = 0.1;
/** Peak roughness change between panels (dimensionless). */
uniform float panel_roughness = 0.05;
/** Pixel footprint (metres per pixel) where joints and bevels start to fade out. */
uniform float detail_fade_start = 0.012;
/** Pixel footprint where they are gone. */
uniform float detail_fade_end = 0.05;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

varying vec3 object_position;
varying vec3 object_normal;

void vertex() {
	object_position = VERTEX;
	object_normal = NORMAL;
}

void fragment() {
	// Dominant-axis projection in object space. t_axis is the texture's +u
	// direction and b_axis its "up" (-v), the frame an OpenGL normal map expects.
	vec3 w = abs(object_normal);
	vec2 coord = object_position.xy;
	vec3 t_axis = vec3(1.0, 0.0, 0.0);
	vec3 b_axis = vec3(0.0, -1.0, 0.0);
	if (w.x >= w.y && w.x >= w.z) {
		coord = object_position.zy;
		t_axis = vec3(0.0, 0.0, 1.0);
	} else if (w.y >= w.z) {
		coord = object_position.xz;
		b_axis = vec3(0.0, 0.0, -1.0);
	}

	// A per-block seed from the block's canonical position (whole metres).
	vec3 origin = floor(MODEL_MATRIX[3].xyz + world_origin_offset);
	ivec2 seed_cell = ivec2(int(origin.x) + 7 * int(origin.y), int(origin.z));
	vec2 seed = hash22(seed_cell);

	float footprint = length(fwidth(coord));
	float detail = 1.0 - smoothstep(detail_fade_start, detail_fade_end, footprint);

	vec2 uv = coord / tile_m + seed * 17.0;
	vec3 albedo = texture(surface_albedo, uv).rgb;
	vec3 gain = albedo_gain;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility works in sRGB until after this shader (gles3/shaders/scene.glsl).
	gain = mix(gain, pow(gain, vec3(1.0 / 2.2)), block_gain_linear);
#endif
	albedo = mix(vec3(dot(albedo, LUMA)), albedo, saturation) * gain;
	vec3 arm = texture(surface_arm, uv).rgb;
	vec2 n_xy = texture(surface_normal, uv).xy * 2.0 - 1.0;
	vec3 n_ts = vec3(n_xy * normal_strength, sqrt(max(0.0, 1.0 - dot(n_xy, n_xy))));
	float roughness = mix(roughness_low, roughness_high, arm.g);

	// Panels: tone per panel, recessed joints with a bevel either side.
	vec2 scaled = coord / panel_size;
	vec2 f = fract(scaled);
	ivec2 cell = ivec2(floor(scaled)) + ivec2(seed * 4096.0);
	float tone = hash22(cell).x * 2.0 - 1.0;
	albedo *= 1.0 + panel_tone * tone;
	roughness += panel_roughness * tone;

	vec2 to_edge = min(f, 1.0 - f) * panel_size;
	float edge = min(to_edge.x, to_edge.y);
	float has_seams = step(0.0001, seam_width);
	float soften = fwidth(edge) + 0.002;
	float seam = (1.0 - smoothstep(seam_width, seam_width + soften, edge)) * detail * has_seams;
	float bevel = (1.0 - smoothstep(seam_width, seam_width * 3.0, edge)) * (1.0 - seam) * detail * has_seams;
	// Direction toward the nearest joint, in coord space, turned into the
	// normal map's frame (its y runs against coord.y).
	vec2 toward = to_edge.x < to_edge.y ? vec2(f.x < 0.5 ? -1.0 : 1.0, 0.0) : vec2(0.0, f.y < 0.5 ? -1.0 : 1.0);
	n_ts.xy += vec2(toward.x, -toward.y) * bevel * bevel_tilt;
	albedo *= mix(1.0, seam_darkening, seam);
	roughness = mix(roughness, 0.95, seam);

	vec3 n_object = normalize(t_axis * n_ts.x + b_axis * n_ts.y + normalize(object_normal) * n_ts.z);
	vec3 n_world = normalize(MODEL_NORMAL_MATRIX * n_object);

	ALBEDO = min(albedo, vec3(albedo_max));
	ROUGHNESS = clamp(roughness, 0.0, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	AO = mix(1.0, arm.r, detail) * mix(1.0, 0.5, seam);
	AO_LIGHT_AFFECT = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
}
