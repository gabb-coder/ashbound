// Scorched ground, shared by the arena's floor (ash_ground) and the open
// world's (terrain_tile): two photographed CC0 sets (ash soil and cinder grit)
// blended by aperiodic macro noise, split by soot cracks whose floors hold
// embers.
//
// Precision with a floating origin: callers pass the small scene-space position
// and the integer origin offset apart, and they are added here in two exact
// ways:
//  - textures tile, so they use mod(offset, uv_wrap_m); uv_wrap_m is a whole
//    number of every tile, so a wrap lands on the same texel;
//  - macro noise and cracks hash integer lattice cells (world_lattice).

#include "res://src/world/shaders/world_lattice.gdshaderinc"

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

group_uniforms filtering;
/** Pixel footprint (metres per pixel, as a share of a tile) where fine detail starts to fade. */
uniform float detail_fade_start = 0.02;
/** Footprint share where fine detail is gone. */
uniform float detail_fade_end = 0.12;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
// Rotation by atan(3/4): maps whole numbers of the wrap onto whole numbers of tiles.
const mat2 ROT_3_4_5 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

// What the ground is like at one point. Fine relief is in the frame of the map
// (x east, y north, z out of the ground).
struct AshSurface {
	vec3 albedo;
	float roughness;
	vec3 relief;
	vec3 emission;
	// Share of the sky's light that reaches it.
	float occlusion;
	// 1 on the floor of a crack.
	float crack;
	// How much of the fine relief one pixel can still show, 1 to 0.
	float detail;
	// Macro noise, 0 to 1: over tens of metres, and over a hundred.
	float broad;
	float broader;
};

// Tangent-space normal (OpenGL map) to world space on ground mapped along +X and +Z.
vec3 unpack_normal(vec4 texel) {
	vec2 xy = texel.xy * 2.0 - 1.0;
	return vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy))));
}

// The ground at local_xz (scene space), with the origin at offset_xz (canonical,
// whole metres). `cracking` is the share of their width that cracks have here, 1
// for all of it and 0 for no cracks. For fragment shaders: it needs screen
// derivatives.
AshSurface ash_surface_cracked(vec2 local_xz, vec2 offset_xz, float cracking) {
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
	float width = crack_width * cracking * smoothstep(0.25, 0.55, n2 * 0.7 + n1 * 0.3);
	float crack = (1.0 - smoothstep(width, width + soften, border)) * crack_fade * step(0.002, width);
	float patch = smoothstep(1.0 - ember_coverage, 1.0 - ember_coverage + 0.15, n3 * 0.5 + n2 * 0.5);
	albedo = mix(albedo, crack_albedo, crack);
	roughness = mix(roughness, 0.97, crack);
	// Soot fills the crack floor: none of the stones' relief shows through it.
	n_ts = normalize(mix(n_ts, vec3(0.0, 0.0, 1.0), crack));
	vec3 emission = ember_color * ember_energy * patch * crack * step(0.5, field.y);

	// Fine detail fades with the pixel footprint, toward the mip-mean normal.
	float detail = 1.0 - smoothstep(detail_fade_start * grit_tile_m, detail_fade_end * ash_tile_m, footprint);
	AshSurface ground;
	ground.albedo = albedo;
	ground.roughness = roughness;
	ground.relief = normalize(mix(vec3(0.0, 0.0, 1.0), n_ts, detail));
	ground.emission = emission;
	ground.occlusion = mix(1.0, arm.r, 0.6 * detail * (1.0 - w_grit)) * mix(1.0, crack_occlusion, crack);
	ground.crack = crack;
	ground.detail = detail;
	ground.broad = n1;
	ground.broader = n2;
	return ground;
}

// The same with all its cracks.
AshSurface ash_surface(vec2 local_xz, vec2 offset_xz) {
	return ash_surface_cracked(local_xz, offset_xz, 1.0);
}

// Fine relief mapped straight down world Y, bent round the way the ground faces
// (a world-space unit vector). Fine up to about 40 degrees of slope; steeper
// ground needs triplanar mapping.
vec3 bend_relief(vec3 relief, vec3 facing) {
	return normalize(vec3(relief.x, 0.0, -relief.y) + facing * relief.z);
}
