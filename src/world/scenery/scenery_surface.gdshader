shader_type spatial;
// What all scenery is made of, near and far, joined or by the thousand: one
// photographed CC0 surface, tinted, burnt where it burnt, with ash on whatever
// faces up. One set of photos and no noise of its own: it has to be cheap, for
// it covers half the screen.
//
// The meshes say for each corner what it has seen, as FarmMesh writes it:
//   UV    metres along the piece, so that grain follows a beam
//   UV2.x how much ash can lie there (0 = none)
//   UV2.y how much smoother than the rest it is worn (0 to 1)
//   COLOR tint; its alpha is how burnt it is (0 to 1)
// An instance of a MultiMesh adds what ScatterKit describes: its colour
// multiplies COLOR, INSTANCE_CUSTOM.x takes ash away, INSTANCE_CUSTOM.y is a
// number of its own that lays the photo on somewhere else.
//
// It reads four textures a pixel by UV and seven laid on from three sides.

#include "res://src/world/scenery/sinking.gdshaderinc"

group_uniforms photo;
/** Surface albedo (sRGB photo). */
uniform sampler2D surface_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
/** Surface normal map, OpenGL convention (+Y up). */
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
/** Roughness in G (an ARM map, or a grey one). Not read where the photo is laid on from three sides: there the pale veins and worn edges are the smoother parts. */
uniform sampler2D surface_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** Size of one photo on the surface, metres. For masonry this is its scale: the photographed stones grow with it. */
uniform float tile_m = 1.5;
/** Lays the photo on from three sides, by where the surface is in the world, instead of by UV: for rock, whose shape has no grain. Not for anything that moves. */
uniform bool triplanar = false;
/** Linear gain on the photo's albedo. */
uniform vec3 albedo_gain = vec3(1.0);
/** Share of the photo's colour kept (0 = grey). */
uniform float saturation : hint_range(0.0, 1.0) = 1.0;
/** Share of the photo's light and dark kept (0 = its mean alone). */
uniform float photo_contrast : hint_range(0.0, 1.0) = 1.0;
/** The brightest the photo may be beside its average: takes away pale veins, which repeat to the eye like nothing else in it. */
uniform float photo_ceiling = 8.0;
/** Mean linear albedo of the photo. */
uniform vec3 photo_mean = vec3(0.15);
/** Roughness where the photo's is 0 and where it is 1. */
uniform float roughness_low : hint_range(0.0, 1.0) = 0.5;
uniform float roughness_high : hint_range(0.0, 1.0) = 1.0;
/** Strength of the photographed relief. */
uniform float normal_strength = 1.0;
uniform float specular_share : hint_range(0.0, 1.0) = 0.4;
/** Metalness of the bare, bright parts of the photo; its coloured parts are rust. */
uniform float metal_share : hint_range(0.0, 1.0) = 0.0;
/** Peak brightness change over some metres, from the photo itself seen much larger; it hides that the photo repeats. */
uniform float broad_tone = 0.35;

group_uniforms weather;
/** The ash of the ground outside, linear. */
uniform vec3 ash_color = vec3(0.088, 0.081, 0.073);
/** How far a surface may lean and still hold all its ash, and lose the last of it: the upward part of its normal. */
uniform float ash_full = 0.85;
uniform float ash_none = 0.4;
/** What is left of wood where it burnt through. Under so low a sun an upright face gets five times the light the ground does: anything paler than coal really is would look like dry wood. */
uniform vec3 char_color = vec3(0.0135, 0.0128, 0.0124);
/** How far the plates of the coal stand out from the cracks between them (0 = one flat black). */
uniform float char_relief : hint_range(0.0, 1.0) = 0.65;
/** What is left on coal of specular_share. Soot is dull: a sheen as strong as wood's would outshine its own colour. */
uniform float char_sheen : hint_range(0.0, 1.0) = 0.3;
/** What heat takes from a surface before it burns, a factor on its colour. */
uniform vec3 scorch_color = vec3(0.42, 0.36, 0.31);

group_uniforms reach;
/** Each thing (each instance) is drawn from this far off the eye... */
uniform float drawn_from = 0.0;
/** ...to this far, metres across the ground; 0 = however far. */
uniform float drawn_to = 0.0;
/** Over the last metres before drawn_to it goes down into its foot (sinking.gdshaderinc); 0 = it is gone at once. */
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
// How soon one side's photo gives way to the next where rock turns.
const float SIDE_SHARPNESS = 4.0;
// Coal is as dark as its tint where that is below 1 / DEEP.
const float DEEP = 4.0;
// How many photos along and down one instance may be from another.
const vec2 APART = vec2(7.31, 11.17);

varying vec3 at;
varying vec3 faces;
varying float ash_share;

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
		VERTEX = sunk(VERTEX, left, INSTANCE_CUSTOM.w, mat3(MODEL_MATRIX));
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz
			+ mod(world_origin_offset, vec3(tile_m * WRAP));
	faces = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	ash_share = UV2.x * (1.0 - INSTANCE_CUSTOM.x);
	UV += INSTANCE_CUSTOM.y * APART * tile_m;
}

void fragment() {
	vec3 photo;
	float rough;
	vec2 relief = vec2(0.0);
	vec3 bent = NORMAL;
	vec2 broad_uv;
	if (triplanar) {
		vec3 side = pow(abs(normalize(faces)), vec3(SIDE_SHARPNESS));
		side /= side.x + side.y + side.z;
		vec3 where = at / tile_m;
		photo = texture(surface_albedo, where.zy).rgb * side.x
				+ texture(surface_albedo, where.xz).rgb * side.y
				+ texture(surface_albedo, where.xy).rgb * side.z;
		vec2 from_x = texture(surface_normal, where.zy).xy * 2.0 - 1.0;
		vec2 from_y = texture(surface_normal, where.xz).xy * 2.0 - 1.0;
		vec2 from_z = texture(surface_normal, where.xy).xy * 2.0 - 1.0;
		// A photo's up is toward smaller V.
		vec3 lean = vec3(0.0, -from_x.y, from_x.x) * side.x
				+ vec3(from_y.x, 0.0, -from_y.y) * side.y
				+ vec3(from_z.x, -from_z.y, 0.0) * side.z;
		bent = mat3(VIEW_MATRIX) * normalize(normalize(faces) + lean * normal_strength);
		broad_uv = (at.xz + at.yy * vec2(0.6, 0.4)) / (tile_m * BROAD_SCALE);
	} else {
		vec2 uv = UV / tile_m;
		photo = texture(surface_albedo, uv).rgb;
		rough = texture(surface_rough, uv).g;
		relief = (texture(surface_normal, uv).xy * 2.0 - 1.0) * normal_strength;
		broad_uv = uv / BROAD_SCALE;
	}
	photo = to_linear(photo);
	float value = dot(photo, LUMA);
	float mean = dot(photo_mean, LUMA);
	float ceiling = min(1.0, photo_ceiling * mean / max(value, 0.0001));
	photo *= ceiling;
	value *= ceiling;
	float most = max(photo.r, max(photo.g, photo.b));
	float coloured = (most - min(photo.r, min(photo.g, photo.b))) / max(most, 0.001);
	float broad = dot(to_linear(texture(surface_albedo, broad_uv).rgb), LUMA) / mean;
	broad = clamp(broad, 0.0, 2.0) - 1.0;
	float grain = clamp(value / mean, 0.0, 2.0) * 0.5;
	if (triplanar) {
		rough = 1.0 - 0.6 * grain;
	}

	vec3 albedo = mix(photo_mean, mix(vec3(value), photo, saturation), photo_contrast) * albedo_gain;
	albedo *= COLOR.rgb * (1.0 + broad_tone * broad);
	float roughness = mix(roughness_low, roughness_high, rough);
	float bright = metal_share * (1.0 - smoothstep(0.18, 0.5, coloured));

	// The hollows of the photo burn last, so that a burnt edge is ragged.
	float burn = COLOR.a * 1.2;
	float bite = grain * 0.6 + (broad * 0.5 + 0.5) * 0.4;
	float scorch = burn > 0.0 ? smoothstep(bite - 0.4, bite, burn) : 0.0;
	float coal = burn > 0.0 ? smoothstep(bite, bite + 0.18, burn) : 0.0;
	albedo *= mix(vec3(1.0), scorch_color, scorch);
	// Coal is a little smoother on its plates and dead black between them.
	// A tint darker than any wood's says that light hardly gets there.
	albedo = mix(albedo, char_color * min(1.0, dot(COLOR.rgb, LUMA) * DEEP)
			* mix(1.0, 2.6 * grain * grain + 0.35, char_relief), coal);
	roughness = clamp(mix(roughness, 0.97 - 0.2 * grain, coal) - UV2.y * 0.5, 0.05, 1.0);
	bright *= 1.0 - coal;

	// Ash lies on what faces up, thickest in the hollows, thinly on what leans.
	float lie = ash_share * smoothstep(ash_none, ash_full, faces.y);
	float cover = lie > 0.0 ? smoothstep(bite - 0.15, bite + 0.2, lie * 1.3 - 0.1) : 0.0;
	albedo = mix(albedo, ash_color * (0.8 + 0.4 * grain), cover);
	roughness = mix(roughness, 0.96, cover);
	bright *= 1.0 - cover;

	if (triplanar) {
		NORMAL = normalize(mix(bent, mat3(VIEW_MATRIX) * normalize(faces), cover * 0.6));
	} else {
		relief *= 1.0 - cover * 0.6;
		NORMAL = normalize(TANGENT * relief.x + BINORMAL * relief.y + NORMAL);
	}
	ALBEDO = from_linear(clamp(albedo, vec3(0.008), vec3(0.8)));
	ROUGHNESS = roughness;
	METALLIC = bright;
	SPECULAR = specular_share * mix(1.0, char_sheen, coal);
}
