// Scorched ground, shared by the arena's floor (ash_ground) and the open
// world's (terrain_tile): two photographed CC0 sets (ash soil and cinder grit)
// blended by aperiodic macro noise. What has happened to it lies on top:
//  - stony patches, where the soil has blown out from between the stones;
//  - baked patches, split by soot cracks whose floors hold embers;
//  - pale ash that the wind has laid in streaks, most of it on lee slopes;
//  - ways worn by carts, with two ruts.
//
// Where the stones lie is known to scripts too (GroundPatches), so that what is
// scattered over the ground can lie there with them.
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
/** Share of the ground covered by grit (0..1), outside the stony patches. */
uniform float grit_coverage : hint_range(0.0, 1.0) = 0.35;
/** How much brighter grit is on the open ground, where wind and sun have bleached it: beside pale ash it would look wet otherwise. */
uniform float grit_bleaching = 1.3;
/** Values of the stones' noise from which there are some, and from which there are all. The same as GroundPatches.STONY. */
uniform vec2 stony_range = vec2(0.44, 0.60);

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
/** Peak change of brightness and of warmth of the open ground at each scale: hundreds of metres, tens of metres, a few metres. */
uniform vec3 mottle_brightness = vec3(0.10, 0.14, 0.12);
uniform vec3 mottle_warmth = vec3(0.07, 0.06, 0.03);
/** Lattice size of the smallest of the three, metres (whole number). */
uniform float mottle_cell_m = 3.0;

group_uniforms cracks;
/** Crack lattice cell, metres (whole number keeps it exact). Set by TerrainView: another in each of three free worlds, so that not all are split along the same lines. */
uniform float crack_cell_m = 4.0;
/** Half width of a crack where the ground is scorched, metres. */
uniform float crack_width = 0.045;
/** Share of that width that cracks in the open have at their widest: there the soil has only dried and split. From there they run out to nothing within a few metres: whole on all sides of every cell they would be a net drawn on the ground. */
uniform float crack_open_share = 0.45;
/** Values of the mottles' noise where they have run out, and where they are widest. */
uniform vec2 crack_runs_out = vec2(0.40, 0.80);
/** Values of the baked patches' noise from which there are cracks, and from which they are whole. */
uniform vec2 baked_range = vec2(0.62, 0.76);
/** How far the soil's own relief frays the edge of a crack in the open, metres from a stone's top to its foot. */
uniform float crack_fray_m = 0.08;
/** How far a crack in the open turns aside for the stones in its way, metres: ground splits round them, in short straight bits. Half of it where it is scorched, for heat splits the stones too. */
uniform float crack_jag_m = 0.10;
/** Share of the wide bends of the scorched ground's cracks that those in the open have. */
uniform float crack_open_bend : hint_range(0.0, 1.0) = 0.4;
/** How far beside a crack its lip crumbles, metres. */
uniform float crack_lip_m = 0.16;
/** How much darker the lip is (0 = not at all). */
uniform float crack_lip_darkening : hint_range(0.0, 1.0) = 0.35;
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

group_uniforms drifts;
/** Colour of ash the wind has laid down (sRGB): finer and paler than the soil. */
uniform vec3 drift_color : source_color = vec3(0.452, 0.434, 0.412);
/** Values of the drifts' field from which there is a dusting, and from which it hides the soil. */
uniform vec2 drift_range = vec2(0.53, 0.68);
/** How much a lee slope adds to that field, per metre of fall in each metre. */
uniform float drift_lee = 0.6;
/** Length and breadth of a streak, metres; at least five whole times as long as it is broad looks blown. */
uniform vec2 drift_streak_m = vec2(16.0, 4.0);
/** Waves of the ripples in uv_wrap_m, along x and z (whole numbers): 0.3 m apart, square to the wind. */
uniform vec2 ripple_waves = vec2(3277.0, 956.0);
/** Slope of a ripple's sides. */
uniform float ripple_slope = 0.07;

group_uniforms ways;
/** Worn ways: canonical x and z of both ends of each straight piece, metres. Set by WornGround, like the next two. */
uniform vec4 ways[64];
/** How worn each is at its two ends, 0 to 1. */
uniform vec2 way_wear[64];
uniform int way_count = 0;
/** Half the width of the trodden strip, metres. */
uniform float way_half_m = 1.7;
/** Half a cart's track, metres. */
uniform float rut_half_m = 0.68;
/** Half the width of a rut's floor, and how far out its sides reach, metres. */
uniform vec2 rut_width_m = vec2(0.05, 0.19);
/** Depth of a rut, metres. */
uniform float rut_depth_m = 0.04;
/** How much brighter trodden ground is, and how much darker the damp floor of a rut. */
uniform float way_brightness = 1.22;
uniform float rut_brightness = 0.55;
/** How far a way strays from its straight pieces, metres: over a few metres, and over one. */
uniform vec2 way_stray_m = vec2(0.9, 0.22);

group_uniforms filtering;
/** Pixel footprint (metres per pixel, as a share of a tile) where fine detail starts to fade. */
uniform float detail_fade_start = 0.02;
/** Footprint share where fine detail is gone. */
uniform float detail_fade_end = 0.12;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
// Rotation by atan(3/4): maps whole numbers of the wrap onto whole numbers of tiles.
const mat2 ROT_3_4_5 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
// Where the wind blows (0.96, 0.28), times 25: whole numbers, so that a turned
// origin offset stays exact.
const vec2 WIND_25 = vec2(24.0, 7.0);
// Furthest from its line that a way shows, metres: strip, ragged edge and stray.
const float WAY_REACH = 4.0;
const float NO_WAY = 1.0e6;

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

// A share of light as a factor for a colour here. Compatibility works in sRGB
// until after this shader (gles3/shaders/scene.glsl).
vec3 as_factor(vec3 share) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return pow(share, vec3(1.0 / 2.2));
#else
	return share;
#endif
}

// From the nearest point of any worn way to local_xz, metres; NO_WAY far off if
// there is none. `wear` is how worn it is there.
vec2 from_way(vec2 local_xz, vec2 offset_xz, out float wear) {
	vec2 nearest = vec2(NO_WAY);
	float nearest_2 = NO_WAY;
	wear = 0.0;
	for (int i = 0; i < way_count; i++) {
		vec2 from_start = local_xz - (ways[i].xy - offset_xz);
		vec2 run = ways[i].zw - ways[i].xy;
		float along = clamp(dot(from_start, run) / dot(run, run), 0.0, 1.0);
		vec2 off = from_start - along * run;
		float off_2 = dot(off, off);
		if (off_2 < nearest_2) {
			nearest_2 = off_2;
			nearest = off;
			wear = mix(way_wear[i].x, way_wear[i].y, along);
		}
	}
	return nearest;
}

// What carts have done to the ground at one point.
struct Wear {
	// Shares of the trodden strip and of a rut's floor.
	float strip;
	float rut;
	// Slope of the ruts' sides, in the frame of the fine relief.
	vec2 lean;
};

// `hollow` is how deep between the stones the point lies: the strip's edge
// follows it. The changes of local_xz per pixel come from outside, since not
// every pixel gets here.
Wear wear_of_ways(vec2 local_xz, vec2 offset_xz, vec2 at_dx, vec2 at_dy, float hollow) {
	Wear worn = Wear(0.0, 0.0, vec2(0.0));
	float kept;
	vec2 off = from_way(local_xz, offset_xz, kept);
	if (dot(off, off) > WAY_REACH * WAY_REACH) {
		return worn;
	}
	// Nobody drives straight: look again from a little beside.
	vec2 wide = lattice_noise2(local_xz, offset_xz, 7.0, 11);
	vec2 narrow = lattice_noise2(local_xz, offset_xz, 2.0, 12);
	off = from_way(local_xz + (wide - 0.5) * way_stray_m.x + (narrow - 0.5) * way_stray_m.y, offset_xz, kept);
	float side = length(off);
	vec2 across = off / max(side, 0.001);
	// Ground one pixel covers across the way: what is narrower than that thins
	// out instead of shimmering.
	float pixel = abs(dot(across, at_dx)) + abs(dot(across, at_dy));
	// Worn deep in one place, blown over in the next.
	kept *= mix(0.45, 1.0, smoothstep(0.2, 0.6, wide.y * 0.7 + narrow.x * 0.3));
	float ragged = (narrow.y - 0.5) * 0.9 + hollow * 1.6;
	worn.strip = kept * (1.0 - smoothstep(way_half_m * 0.6 - pixel, way_half_m * 1.3 + pixel, side + ragged));
	// Stones hold up a rut's sides, so its edge follows them as well.
	float from_rut = side - rut_half_m + (narrow.x - 0.5) * 0.1 + hollow * 0.5;
	float shape = 1.0 - smoothstep(rut_width_m.x, rut_width_m.y + pixel, abs(from_rut));
	float thin = kept * rut_width_m.y / (rut_width_m.y + pixel);
	worn.rut = shape * thin;
	float slope = 6.0 * rut_depth_m / rut_width_m.y * shape * (1.0 - shape) * sign(from_rut) * thin;
	worn.lean = vec2(-across.x, across.y) * slope;
	return worn;
}

// How much of a pattern of `size` metres a pixel that covers `footprint` metres
// can still show, 1 to 0.
float shown(float size, float footprint) {
	return 1.0 - smoothstep(0.15 * size, 0.6 * size, footprint);
}

// The ground at local_xz (scene space), with the origin at offset_xz (canonical,
// whole metres). `cracking` is the share of their width that cracks have here, 1
// for all of it and 0 for no cracks; `wild` how much of what weather does
// to it is there, 0 for ground that was dug and rolled; `scorched` how hot it is
// kept: 1 is cracked all over, and nothing settles on it. `rise` is how steeply
// it climbs toward +x and +z, m per m. For fragment shaders: it needs screen
// derivatives.
AshSurface ash_surface(vec2 local_xz, vec2 offset_xz, float cracking, float wild, float scorched, vec2 rise) {
	vec2 wrapped = local_xz + mod(offset_xz, vec2(uv_wrap_m));
	// Ground covered by one pixel, metres: drives the fade of fine detail, so it
	// follows zoom and screen size rather than distance.
	vec2 at_dx = dFdx(local_xz);
	vec2 at_dy = dFdy(local_xz);
	float fx = length(at_dx);
	float fy = length(at_dy);
	float footprint = sqrt(fx * fy);
	float footprint_minor = min(fx, fy);

	vec2 uv_ash = wrapped / ash_tile_m;
	vec2 uv_ash_macro = (ROT_3_4_5 * wrapped) / ash_macro_tile_m;

	// Macro fields (aperiodic), two on each lattice.
	vec2 tens = lattice_noise2(local_xz, offset_xz, macro_cells_m.x, 1);
	vec2 hundred = lattice_noise2(local_xz, offset_xz, macro_cells_m.y, 2);
	vec2 hundreds = lattice_noise2(local_xz, offset_xz, macro_cells_m.z, 3);
	float n1 = tens.x;
	float n2 = hundred.x;
	float n3 = hundreds.x;
	float macro = n1 * 0.25 + n2 * 0.35 + n3 * 0.4;
	vec2 few = vec2(0.5);
	float few_shown = shown(mottle_cell_m, footprint);
	if (few_shown > 0.0) {
		few = mix(few, lattice_noise2(local_xz, offset_xz, mottle_cell_m, 14), few_shown);
	}
	// Bent in the open: its rows of like stones would show to the horizon.
	vec2 uv_grit = (wrapped + wild * ((tens - 0.5) * 2.4 + (few - 0.5) * 0.5)) / grit_tile_m;
	// The same sum as GroundPatches.stony. Where it is low the soil is baked.
	float stones = 0.5 + 0.5 * (tens.x - tens.y);
	float stony = smoothstep(stony_range.x, stony_range.y, stones) * wild;
	float baked = smoothstep(baked_range.x, baked_range.y, tens.y * 0.55 + hundred.y * 0.45) * (1.0 - 0.6 * stony);

	// Ash: two samples at different size and angle, blended by a noise field.
	vec3 ash_a = texture(ash_albedo, uv_ash).rgb;
	vec3 ash_b = texture(ash_albedo, uv_ash_macro).rgb;
	vec3 arm_a = texture(ash_arm, uv_ash).rgb;
	vec3 arm_b = texture(ash_arm, uv_ash_macro).rgb;
	// Changing over every few metres in the open: one alone shows its repeats
	// from thirty metres on.
	float mix_ab = smoothstep(0.35, 0.65, n1 + wild * (few.x - 0.5) * 1.2 + (arm_a.r - arm_b.r) * 0.5);
	vec3 ash = mix(ash_a, ash_b, mix_ab);
	vec3 arm = mix(arm_a, arm_b, mix_ab);
	// The macro sample's tangent frame is turned by ROT_3_4_5; turn its normal
	// back into the frame of the other samples before blending.
	vec3 n_ash_macro = unpack_normal(texture(ash_normal, uv_ash_macro));
	n_ash_macro.xy = ROT_3_4_5 * n_ash_macro.xy;
	vec3 n_ash = normalize(mix(unpack_normal(texture(ash_normal, uv_ash)), n_ash_macro, mix_ab));
	ash = mix(vec3(dot(ash, LUMA)), ash, ash_saturation) * as_factor(ash_tint);
	float rough_ash = arm.g;
	// How deep between the stones, 0 for the middle; nothing where they are too
	// small to see.
	float hollow = (0.86 - arm.r) * shown(1.0, footprint);

	// Grit, height-blended into the ash through the ash cavities.
	vec3 grit = texture(grit_albedo, uv_grit).rgb * as_factor(grit_tint);
	grit *= mix(vec3(1.0), as_factor(vec3(grit_bleaching)), wild);
	vec3 n_grit = unpack_normal(texture(grit_normal, uv_grit));
	float rough_grit = clamp(0.62 + (texture(grit_roughness, uv_grit).r - 0.345) * 1.5, 0.6, 0.95);
	float grit_mask = n3 * 0.6 + n2 * 0.4 + wild * (0.34 * stony - 0.16 + (few.x - 0.5) * 0.24);
	float grit_edge = 0.08 + 0.06 * wild;
	float w_grit = smoothstep(1.0 - grit_coverage - grit_edge, 1.0 - grit_coverage + grit_edge, grit_mask + (0.86 - arm.r) * 0.6);
	// Grit is one photograph, ash is two: further off the ash shows through it.
	w_grit *= 1.0 - 0.5 * wild * smoothstep(0.02, 0.2, footprint);

	vec3 albedo = mix(ash, grit, w_grit);
	float roughness = mix(rough_ash, rough_grit, w_grit);
	vec3 n_ts = normalize(mix(n_ash, n_grit, w_grit));

	// Soot patches and broad brightness change.
	float sooty = n2 * 0.55 + n1 * 0.45 + wild * ((few.y - 0.5) * 0.22 + hollow * 0.4);
	float soot = smoothstep(1.0 - soot_coverage - 0.1, 1.0 - soot_coverage + 0.1, sooty);
	albedo *= as_factor(vec3(mix(1.0, soot_darkening, soot)));
	albedo *= as_factor(vec3(1.0 + macro_brightness * (2.0 * macro - 1.0)));
	// And at three scales on the open ground, in brightness and in warmth.
	vec3 lighter = 2.0 * vec3(hundreds.y, tens.y, few.x) - 1.0;
	vec3 warmer = 2.0 * vec3(hundred.y, n1, few.y) - 1.0;
	float warmth = dot(warmer, mottle_warmth);
	albedo *= mix(vec3(1.0), as_factor((1.0 + dot(lighter, mottle_brightness)) * vec3(1.0 + warmth, 1.0, 1.0 - warmth)), wild);
	roughness = clamp(roughness + soot * 0.04 + (n1 - 0.5) * 0.06 + wild * (few.x - 0.5) * 0.12, 0.0, 1.0);

	// Where a vent keeps the ground hot no ash lies, and no cart has gone. Over
	// ground that somebody levelled carts have gone since.
	float settled = wild * (1.0 - scorched);
	float driven = 1.0 - scorched;

	// Ways: trodden to dust and pressed flat, and two ruts.
	Wear worn = Wear(0.0, 0.0, vec2(0.0));
	if (way_count > 0) {
		worn = wear_of_ways(local_xz, offset_xz, at_dx, at_dy, hollow);
		worn.strip *= driven;
		worn.rut *= driven;
		worn.lean *= driven;
	}

	// Drifted ash: in streaks along the wind, on the lee of slopes first, and
	// between the stones before it covers them.
	vec2 local_wind = vec2(dot(local_xz, WIND_25), dot(local_xz, vec2(-WIND_25.y, WIND_25.x)));
	vec2 offset_wind = vec2(dot(offset_xz, WIND_25), dot(offset_xz, vec2(-WIND_25.y, WIND_25.x)));
	vec2 streak_scale = vec2(1.0, floor(drift_streak_m.x / drift_streak_m.y));
	vec2 streak = lattice_noise2(local_wind * streak_scale, offset_wind * streak_scale, 25.0 * drift_streak_m.x, 13);
	float lee = clamp(-dot(rise, WIND_25 / 25.0) * drift_lee, -0.12, 0.12);
	float laid = streak.x * 0.5 + (1.0 - tens.y) * 0.25 + hundreds.y * 0.15 + (few.x - 0.5) * 0.12 + 0.06 + lee + hollow * 0.5;
	float drift = smoothstep(drift_range.x, drift_range.y, laid) * settled * (1.0 - 0.85 * worn.strip) * (1.0 - 0.35 * stony);
	albedo = mix(albedo, drift_color * as_factor(vec3(0.88 + 0.24 * streak.y)), drift * 0.85);
	roughness = mix(roughness, 0.95, drift);
	float ripple = sin(6.2831853 * (dot(wrapped, ripple_waves / uv_wrap_m) + 2.0 * streak.y + 1.5 * few.x));
	vec2 ripples = vec2(0.96, -0.28) * ripple * ripple_slope * few.y * shown(0.3, max(fx, fy));
	n_ts = normalize(mix(n_ts, vec3(ripples, 1.0), drift * 0.8));

	vec3 dust = mix(vec3(dot(albedo, LUMA)), albedo, 0.8) * as_factor(vec3(way_brightness));
	albedo = mix(albedo, dust, worn.strip);
	albedo *= mix(vec3(1.0), as_factor(vec3(rut_brightness)), worn.rut);
	roughness = mix(roughness, 0.86, worn.strip * 0.7);
	n_ts = mix(n_ts, vec3(0.0, 0.0, 1.0), 0.5 * worn.strip);
	n_ts = normalize(vec3(n_ts.xy + worn.lean, n_ts.z));

	// Cracks with ember floors. Ground that was never baked is spared the search.
	// Cracks go where a pixel covers more than one of them lengthways too: on
	// flat ground they would break into dashes before the horizon.
	// By its own width each: most of those in the open are far narrower than the
	// widest, and would be long less than a pixel when that goes.
	float open = min(wild, 1.0 - scorched);
	float open_share = crack_open_share * smoothstep(crack_runs_out.x, crack_runs_out.y, few.y) * baked;
	float scorched_share = smoothstep(0.25, 0.55, n2 * 0.7 + n1 * 0.3);
	float width = crack_width * cracking * mix(scorched_share, open_share, open);
	float drawn = max(width, 0.002);
	float crack_fade = (1.0 - smoothstep(drawn, drawn * 4.0, footprint_minor))
			* (1.0 - smoothstep(drawn * 4.0, drawn * 12.0, footprint));
	vec2 field = vec2(8.0, 0.0);
	if (crack_fade * width > 0.0) {
		vec2 kinks = lattice_noise2(local_xz, offset_xz, 1.0, 6);
		vec2 warp = (lattice_noise2(local_xz, offset_xz, 2.0, 4) - 0.5) * 0.5 * mix(1.0, crack_open_bend, open)
				+ (kinks - 0.5) * mix(0.15, 0.25, open)
				+ n_ash.xy * (crack_jag_m / crack_cell_m) * mix(0.5, 1.0, open);
		// In the open here two fingers wide, there closed again.
		width *= mix(1.0, smoothstep(0.30, 0.70, kinks.y), open);
		field = crack_field(local_xz, offset_xz, crack_cell_m, warp);
	}
	float border = field.x * crack_cell_m - open * crack_fray_m * hollow;
	float soften = fwidth(border) + 0.004;
	// Ash fills them and feet close them.
	width *= (1.0 - drift) * (1.0 - worn.strip);
	float is_open = crack_fade * step(0.002, width);
	float crack = (1.0 - smoothstep(width, width + soften, border)) * is_open;
	float patch = smoothstep(1.0 - ember_coverage, 1.0 - ember_coverage + 0.15, n3 * 0.5 + n2 * 0.5);
	float lip_m = crack_lip_m * mix(1.0, crack_open_share, open);
	float lip = (1.0 - smoothstep(width, width + lip_m, border)) * is_open * settled * smoothstep(0.0, 0.5 * crack_width, width);
	albedo *= 1.0 - crack_lip_darkening * lip;
	// Dust has fallen into those in the open, here more, there less, and the
	// narrowest are full of it.
	crack *= 1.0 - open * (1.0 - smoothstep(0.0, 0.4 * crack_width, width) * (1.0 - 0.5 * smoothstep(0.35, 0.8, few.x)));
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
	ground.occlusion = mix(1.0, arm.r, 0.6 * detail * (1.0 - w_grit) * (1.0 - 0.7 * drift)) * mix(1.0, crack_occlusion, crack);
	ground.crack = crack;
	ground.detail = detail;
	ground.broad = n1;
	ground.broader = n2;
	return ground;
}

// Fine relief mapped straight down world Y, bent round the way the ground faces
// (a world-space unit vector). Fine up to about 40 degrees of slope; steeper
// ground needs triplanar mapping.
vec3 bend_relief(vec3 relief, vec3 facing) {
	return normalize(vec3(relief.x, 0.0, -relief.y) + facing * relief.z);
}
