shader_type spatial;
// Scorched ground: two photographed CC0 sets (ash soil and cinder grit) blended
// by aperiodic macro noise, split by soot cracks whose floors hold embers, and
// glowing hot ground round the vents (the vents' real light sources).
//
// Precision with a floating origin: the varying carries the small scene-space
// position and the integer origin offset is added in the fragment shader in
// two exact ways:
//  - textures tile, so they use mod(offset, uv_wrap_m); uv_wrap_m is a whole
//    number of every tile, so a wrap lands on the same texel;
//  - macro noise and cracks hash integer lattice cells (world_lattice).

global uniform vec3 world_origin_offset;

group_uniforms ash_layer;
/** Ash soil albedo (sRGB texture, CC0 forest_ground_04, regraded below). */
uniform sampler2D ash_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
/** Ash soil normal map, OpenGL convention (+Y up). */
uniform sampler2D ash_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
/** Packed R = ambient occlusion, G = roughness, B = metal (unused). */
uniform sampler2D ash_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** Size of one ash tile on the ground, metres (photographed at 3.15 m). */
uniform float ash_tile_m = 3.2;
/** Size of the rotated second ash sample, metres. */
uniform float ash_macro_tile_m = 5.12;
/** Share of the photo's colour kept when regrading it toward grey ash (0 = grey). */
uniform float ash_saturation : hint_range(0.0, 1.0) = 0.3;
/** Linear tint applied after the regrade. */
uniform vec3 ash_tint = vec3(1.0, 0.97, 0.93);

group_uniforms grit_layer;
/** Cinder grit albedo (sRGB texture, CC0 Gravel024). */
uniform sampler2D grit_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
/** Cinder grit normal map, OpenGL convention. */
uniform sampler2D grit_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
/** Cinder grit roughness (grey). */
uniform sampler2D grit_roughness : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** Size of one grit tile, metres (photographed at 1.5 m). */
uniform float grit_tile_m = 1.6;
/** Linear tint of the grit. */
uniform vec3 grit_tint = vec3(0.9, 0.85, 0.8);
/** Share of the ground covered by grit (0..1). */
uniform float grit_coverage : hint_range(0.0, 1.0) = 0.35;

group_uniforms macro;
/** Every tile size above divides this, metres; textures wrap the origin offset by it. */
uniform float uv_wrap_m = 1024.0;
/** Lattice sizes of the brightness noise, metres (whole numbers). */
uniform vec3 macro_cells_m = vec3(23.0, 97.0, 389.0);
/** Peak brightness change from the macro noise (0.15 = +-15 %). */
uniform float macro_brightness = 0.15;
/** Albedo multiplier of soot patches. */
uniform float soot_darkening = 0.55;
/** Share of the ground under soot. */
uniform float soot_coverage : hint_range(0.0, 1.0) = 0.3;

group_uniforms cracks;
/** Crack lattice cell, metres (whole number keeps it exact). */
uniform float crack_cell_m = 4.0;
/** Half width of a crack, metres. */
uniform float crack_width = 0.045;
/** Linear albedo of the soot in the crack floors. */
uniform vec3 crack_albedo = vec3(0.035, 0.033, 0.032);
/** Share of sun and sky light that reaches a crack floor between its walls (1 = all). */
uniform float crack_occlusion : hint_range(0.0, 1.0) = 0.3;
/** Ember colour (sRGB, blackbody at about 1300 K). */
uniform vec3 ember_color : source_color = vec3(1.0, 0.26, 0.0);
/** Ember radiance, light units (1 = 4403 cd/m2): 1200 K is about 0.03, 1300 K about 0.15. */
uniform float ember_energy = 0.12;
/** Share of the cracks whose floors hold embers. */
uniform float ember_coverage : hint_range(0.0, 1.0) = 0.2;

group_uniforms hot_ground;
/** Glowing patches: canonical x, canonical z, radius (m), energy on hot_color (1.9 is about 1400 K). */
uniform vec4 hot_spots[8];
/** How many entries of hot_spots are used. */
uniform int hot_spot_count = 0;
/** Colour of the glowing ground (sRGB). */
uniform vec3 hot_color : source_color = vec3(1.0, 0.36, 0.0);

group_uniforms filtering;
/** Pixel footprint (metres per pixel, as a share of a tile) where fine detail starts to fade. */
uniform float detail_fade_start = 0.02;
/** Footprint share where fine detail is gone. */
uniform float detail_fade_end = 0.12;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
// Rotation by atan(3/4): maps whole numbers of the wrap onto whole numbers of tiles.
const mat2 ROT_3_4_5 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
// Largest reach of a hot spot's ragged edge, in radii: 0.75 + 0.25 * 1 + 0.2 * 0.5.
const float RAGGED_MAX = 1.1;

varying vec3 scene_position;

void vertex() {
	scene_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#include "res://src/world/shaders/world_lattice.gdshaderinc"

// Tangent-space normal (OpenGL map) to world space on ground mapped along +X and +Z.
vec3 unpack_normal(vec4 texel) {
	vec2 xy = texel.xy * 2.0 - 1.0;
	return vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy))));
}

void fragment() {
	vec2 local_xz = scene_position.xz;
	vec2 offset_xz = world_origin_offset.xz;
	vec2 wrapped = local_xz + mod(offset_xz, vec2(uv_wrap_m));
	// Ground covered by one pixel, metres: drives the fade of fine detail, so it
	// follows zoom and screen size rather than distance.
	float fx = length(dFdx(local_xz));
	float fy = length(dFdy(local_xz));
	float footprint = sqrt(fx * fy);
	float footprint_minor = min(fx, fy);

	vec2 uv_ash = wrapped / ash_tile_m;
	vec2 uv_ash_macro = (ROT_3_4_5 * wrapped) / ash_macro_tile_m;
	vec2 uv_grit = wrapped / grit_tile_m;

	// Macro fields (aperiodic).
	float n1 = lattice_noise(local_xz, offset_xz, macro_cells_m.x, 1);
	float n2 = lattice_noise(local_xz, offset_xz, macro_cells_m.y, 2);
	float n3 = lattice_noise(local_xz, offset_xz, macro_cells_m.z, 3);
	float macro = n1 * 0.25 + n2 * 0.35 + n3 * 0.4;

	// Ash: two samples at different size and angle, blended by a noise field.
	vec3 ash_a = texture(ash_albedo, uv_ash).rgb;
	vec3 ash_b = texture(ash_albedo, uv_ash_macro).rgb;
	vec3 arm_a = texture(ash_arm, uv_ash).rgb;
	vec3 arm_b = texture(ash_arm, uv_ash_macro).rgb;
	float mix_ab = smoothstep(0.35, 0.65, n1 + (arm_a.r - arm_b.r) * 0.5);
	vec3 ash = mix(ash_a, ash_b, mix_ab);
	vec3 arm = mix(arm_a, arm_b, mix_ab);
	// The macro sample's tangent frame is turned by ROT_3_4_5; turn its normal
	// back into the frame of the other samples before blending.
	vec3 n_ash_macro = unpack_normal(texture(ash_normal, uv_ash_macro));
	n_ash_macro.xy = ROT_3_4_5 * n_ash_macro.xy;
	vec3 n_ash = normalize(mix(unpack_normal(texture(ash_normal, uv_ash)), n_ash_macro, mix_ab));
	ash = mix(vec3(dot(ash, LUMA)), ash, ash_saturation) * ash_tint;
	float rough_ash = arm.g;

	// Grit, height-blended into the ash through the ash cavities.
	vec3 grit = texture(grit_albedo, uv_grit).rgb * grit_tint;
	vec3 n_grit = unpack_normal(texture(grit_normal, uv_grit));
	float rough_grit = clamp(0.62 + (texture(grit_roughness, uv_grit).r - 0.345) * 1.5, 0.6, 0.95);
	float grit_mask = n3 * 0.6 + n2 * 0.4;
	float w_grit = smoothstep(1.0 - grit_coverage - 0.08, 1.0 - grit_coverage + 0.08, grit_mask + (0.86 - arm.r) * 0.6);

	vec3 albedo = mix(ash, grit, w_grit);
	float roughness = mix(rough_ash, rough_grit, w_grit);
	vec3 n_ts = normalize(mix(n_ash, n_grit, w_grit));

	// Soot patches and broad brightness change.
	float soot = smoothstep(1.0 - soot_coverage - 0.1, 1.0 - soot_coverage + 0.1, n2 * 0.55 + n1 * 0.45);
	albedo *= mix(1.0, soot_darkening, soot);
	albedo *= 1.0 + macro_brightness * (2.0 * macro - 1.0);
	roughness = clamp(roughness + soot * 0.04 + (n1 - 0.5) * 0.06, 0.0, 1.0);

	// Cracks with ember floors.
	float crack_fade = 1.0 - smoothstep(crack_width, crack_width * 4.0, footprint_minor);
	vec2 field = vec2(8.0, 0.0);
	if (crack_fade > 0.0) {
		vec2 warp = (lattice_noise2(local_xz, offset_xz, 2.0, 4) - 0.5) * 0.5
				+ (lattice_noise2(local_xz, offset_xz, 1.0, 6) - 0.5) * 0.15;
		field = crack_field(local_xz, offset_xz, crack_cell_m, warp);
	}
	float border = field.x * crack_cell_m;
	float soften = fwidth(border) + 0.004;
	float width = crack_width * smoothstep(0.25, 0.55, n2 * 0.7 + n1 * 0.3);
	float crack = (1.0 - smoothstep(width, width + soften, border)) * crack_fade * step(0.002, width);
	float patch = smoothstep(1.0 - ember_coverage, 1.0 - ember_coverage + 0.15, n3 * 0.5 + n2 * 0.5);
	albedo = mix(albedo, crack_albedo, crack);
	roughness = mix(roughness, 0.97, crack);
	// Soot fills the crack floor: none of the stones' relief shows through it.
	n_ts = normalize(mix(n_ts, vec3(0.0, 0.0, 1.0), crack));
	vec3 emission = ember_color * ember_energy * patch * crack * step(0.5, field.y);

	// Hot ground round the vents: soot-dark, rough, glowing most along the cracks.
	// The ragged edge reaches at most RAGGED_MAX radii, so the noise behind it is
	// only paid for near a vent.
	float heat = 0.0;
	float nearest_r = RAGGED_MAX;
	for (int i = 0; i < hot_spot_count; i++) {
		vec4 h = hot_spots[i];
		nearest_r = min(nearest_r, length(local_xz - (h.xy - offset_xz)) / h.z);
	}
	if (nearest_r < RAGGED_MAX) {
		float ragged = 0.75 + 0.25 * n1 + 0.2 * (lattice_noise(local_xz, offset_xz, 1.0, 8) - 0.5);
		for (int i = 0; i < hot_spot_count; i++) {
			vec4 h = hot_spots[i];
			float r = length(local_xz - (h.xy - offset_xz)) / h.z;
			float body = 1.0 - smoothstep(0.0, ragged, r);
			heat = max(heat, h.w * body * body);
		}
	}
	albedo = mix(albedo, crack_albedo, clamp(heat, 0.0, 1.0) * 0.7);
	roughness = mix(roughness, 0.95, clamp(heat, 0.0, 1.0));
	emission += hot_color * heat * mix(0.55, 1.0, crack);
	EMISSION = emission;

	// Fine detail fades with the pixel footprint, toward the mip-mean normal.
	float detail = 1.0 - smoothstep(detail_fade_start * grit_tile_m, detail_fade_end * ash_tile_m, footprint);
	n_ts = normalize(mix(vec3(0.0, 0.0, 1.0), n_ts, detail));
	// Planar projection along world Y, bent around the geometric normal (fine up to
	// about 30 degrees of slope; steeper terrain needs triplanar).
	vec3 n_geo = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 n_world = normalize(vec3(n_ts.x, 0.0, -n_ts.y) + n_geo * n_ts.z);

	ALBEDO = albedo;
	ROUGHNESS = roughness;
	SPECULAR = 0.35;
	AO = mix(1.0, arm.r, 0.6 * detail * (1.0 - w_grit)) * mix(1.0, crack_occlusion, crack);
	// The low sun reaches a crack floor only past its walls: there the occlusion
	// takes direct light too, elsewhere it is sky light only.
	AO_LIGHT_AFFECT = crack;
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
}
