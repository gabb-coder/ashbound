shader_type spatial;
// Stones that lie about by the thousand, let into the ground: the photo of
// scenery_surface.gdshader laid on from three sides, and the ground's own dust
// on their feet, without which each looks set down there a moment ago. An
// instance says of itself what it says there, and its mesh stands on y = 0.
//
// It reads seven textures a pixel.

group_uniforms photo;
/** Surface albedo (sRGB photo). */
uniform sampler2D surface_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
/** Surface normal map, OpenGL convention (+Y up). */
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
/** Size of one photo on the surface, metres: small enough that a stone as large as a hand has pits and grain. */
uniform float tile_m = 0.8;
/** Linear gain on the photo's albedo. */
uniform vec3 albedo_gain = vec3(1.0);
/** Share of the photo's colour kept (0 = grey). */
uniform float saturation : hint_range(0.0, 1.0) = 0.12;
/** Share of the photo's light and dark kept (0 = its mean alone). */
uniform float photo_contrast : hint_range(0.0, 1.0) = 0.8;
/** The brightest the photo may be beside its average: takes away pale veins. */
uniform float photo_ceiling = 1.5;
/** Mean linear albedo of the photo. */
uniform vec3 photo_mean = vec3(0.0156, 0.012, 0.0091);
/** Roughness where the photo is brightest and where it is darkest. */
uniform float roughness_low : hint_range(0.0, 1.0) = 0.62;
uniform float roughness_high : hint_range(0.0, 1.0) = 1.0;
/** Strength of the photographed relief: it breaks up the few flat faces a stone has. */
uniform float normal_strength = 1.5;
uniform float specular_share : hint_range(0.0, 1.0) = 0.4;
/** Peak brightness change from one stone to the next, from the photo itself seen much larger. */
uniform float broad_tone = 0.35;

group_uniforms weather;
/** Ash and dust on what faces up, linear. */
uniform vec3 ash_color = vec3(0.12, 0.111, 0.1);
/** How far a surface may lean and still hold all its ash, and lose the last of it: the upward part of its normal. */
uniform float ash_full = 0.92;
uniform float ash_none = 0.45;
/** The sooty earth that rain has thrown up its foot, linear. */
uniform vec3 soil_color = vec3(0.075, 0.068, 0.06);
/** How high over the ground that goes, metres, and how much of the stone it hides at the ground. */
uniform float soil_up_m = 0.045;
uniform float soil_share : hint_range(0.0, 1.0) = 0.7;

group_uniforms reach;
/** Each stone is drawn from this far off the eye... */
uniform float drawn_from = 0.0;
/** ...to this far, metres across the ground; 0 = however far. */
uniform float drawn_to = 0.0;
/** Over the last metres before drawn_to it shrinks away into its foot; 0 = it is gone at once. */
uniform float shrink_m = 0.0;
/** What came late grows up out of the ground: how far each batch has, by the number less 1 in INSTANCE_CUSTOM.z. 0 there is no batch. */
uniform vec4 grown = vec4(1.0);

// Where the camera is, x and z in scene space (TerrainView).
global uniform vec2 terrain_eye;
global uniform vec3 world_origin_offset;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
const float BROAD_SCALE = 7.0;
// After so many photos everything laid on by place begins again, so that the
// numbers stay small far from the canonical origin.
const float WRAP = 35.0;
// How soon one side's photo gives way to the next.
const float SIDE_SHARPNESS = 4.0;

varying vec3 at;
varying vec3 faces;
varying float ash_share;
varying float height_m;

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
	height_m = VERTEX.y * length(MODEL_MATRIX[1].xyz);
	// Only here does MODEL_MATRIX tell one instance from the next.
	if (drawn_to > 0.0) {
		float away = distance(MODEL_MATRIX[3].xz, terrain_eye);
		float left = away < drawn_from || away >= drawn_to ? 0.0 : 1.0;
		if (shrink_m > 0.0) {
			left *= clamp((drawn_to - away) / shrink_m, 0.0, 1.0);
		}
		int batch = int(INSTANCE_CUSTOM.z + 0.5);
		if (batch > 0) {
			left *= grown[batch - 1];
		}
		VERTEX *= left;
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz
			+ mod(world_origin_offset, vec3(tile_m * WRAP));
	faces = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	ash_share = UV2.x * (1.0 - INSTANCE_CUSTOM.x);
}

void fragment() {
	vec3 facing = normalize(faces);
	vec3 side = pow(abs(facing), vec3(SIDE_SHARPNESS));
	side /= side.x + side.y + side.z;
	vec3 where = at / tile_m;
	vec3 photo = to_linear(texture(surface_albedo, where.zy).rgb) * side.x
			+ to_linear(texture(surface_albedo, where.xz).rgb) * side.y
			+ to_linear(texture(surface_albedo, where.xy).rgb) * side.z;
	vec2 from_x = texture(surface_normal, where.zy).xy * 2.0 - 1.0;
	vec2 from_y = texture(surface_normal, where.xz).xy * 2.0 - 1.0;
	vec2 from_z = texture(surface_normal, where.xy).xy * 2.0 - 1.0;
	// A photo's up is toward smaller V.
	vec3 lean = vec3(0.0, -from_x.y, from_x.x) * side.x
			+ vec3(from_y.x, 0.0, -from_y.y) * side.y
			+ vec3(from_z.x, -from_z.y, 0.0) * side.z;
	vec2 broad_uv = (at.xz + at.yy * vec2(0.6, 0.4)) / (tile_m * BROAD_SCALE);

	float value = dot(photo, LUMA);
	float mean = dot(photo_mean, LUMA);
	float ceiling = min(1.0, photo_ceiling * mean / max(value, 0.0001));
	photo *= ceiling;
	value *= ceiling;
	float broad = dot(to_linear(texture(surface_albedo, broad_uv).rgb), LUMA) / mean;
	broad = clamp(broad, 0.0, 2.0) - 1.0;
	float grain = clamp(value / mean, 0.0, 2.0) * 0.5;

	vec3 albedo = mix(photo_mean, mix(vec3(value), photo, saturation), photo_contrast) * albedo_gain;
	albedo *= COLOR.rgb * (1.0 + broad_tone * broad);
	float roughness = mix(roughness_high, roughness_low, grain);

	// Dust lies thickest in the hollows of the photo.
	float hollow = grain * 0.6 + (broad * 0.5 + 0.5) * 0.4;
	float lie = ash_share * smoothstep(ash_none, ash_full, facing.y);
	float cover = lie > 0.0 ? smoothstep(hollow - 0.15, hollow + 0.2, lie * 1.3 - 0.1) : 0.0;
	albedo = mix(albedo, ash_color * (0.8 + 0.4 * grain), cover);

	// Earth clings to the foot, higher here than there.
	float up = height_m / soil_up_m + (grain + broad * 0.5 - 0.5) * 0.7;
	float soil = soil_share * (1.0 - smoothstep(0.0, 1.0, up));
	albedo = mix(albedo, soil_color * (0.7 + 0.6 * grain), soil);
	roughness = mix(roughness, 0.96, max(cover, soil));

	vec3 bent = normalize(facing + lean * normal_strength * (1.0 - 0.5 * cover));
	NORMAL = normalize(mat3(VIEW_MATRIX) * bent);
	ALBEDO = from_linear(clamp(albedo, vec3(0.008), vec3(0.8)));
	ROUGHNESS = roughness;
	SPECULAR = specular_share;
}
