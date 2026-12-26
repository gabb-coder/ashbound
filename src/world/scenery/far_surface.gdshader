shader_type spatial;
// What scenery is made of from far off, once a piece of it is a few plain boxes
// (FarLook): the photographed wall where it is stones in mortar, the mean of
// what it is really drawn with where it is anything else, and courses of great
// or of cut stone where a mason laid those. A stack without a joint in it looks
// like a block of flats.
//
// The meshes say for each corner what scenery_surface.gdshader has them say, but
// for one thing: nothing far off is worn smooth, so
//   UV2.y how high a course of cut stone is on it, metres (0 = it has none)
// and there UV is in metres along the face, V down it. Weather, fire and reach
// are as they are in scenery_surface.gdshader, and so are their numbers.
//
// The courses are lines and shades worked out here, each as strong as what of it
// falls on a pixel, so that they thin out and neither shimmer nor pop. What rain
// has drawn down them is the photo great_stone.gdshader has for that, laid on by
// place as it is there: it stays where it was when the one gives way to the other.
//
// It reads five textures a pixel.

#include "res://src/world/scenery/sinking.gdshaderinc"

group_uniforms photo;
/** Surface albedo (sRGB photo). */
uniform sampler2D surface_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
/** Surface normal map, OpenGL convention (+Y up). */
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
/** Size of one photo on the surface, metres. */
uniform float tile_m = 3.0;
/** Linear gain on the photo's albedo. */
uniform vec3 albedo_gain = vec3(1.0);
/** Share of the photo's colour kept (0 = grey). */
uniform float saturation : hint_range(0.0, 1.0) = 1.0;
/** Share of the photo's light and dark kept (0 = its mean alone). */
uniform float photo_contrast : hint_range(0.0, 1.0) = 1.0;
/** Mean linear albedo of the photo. */
uniform vec3 photo_mean = vec3(0.15);
/** Roughness of the darkest and of the palest of the photo. */
uniform vec2 roughness_range = vec2(0.97, 0.83);
uniform float specular_share : hint_range(0.0, 1.0) = 0.4;
/** Peak brightness change over some metres, from the photo itself seen much larger. */
uniform float broad_tone = 0.35;

group_uniforms courses;
/** Length of a stone, in heights of its course. */
uniform float stone_long = 1.7;
/** Width of a joint with the shadow that lies in it and on the edges beside it, metres. */
uniform float joint_m = 0.075;
/** What is left of the light in a joint. */
uniform float joint_light : hint_range(0.0, 1.0) = 0.3;
/** Darkest and palest stone of a wall beside their mean. */
uniform vec2 stone_tones = vec2(0.74, 1.26);
/** The photo that the streaks on great stone are of, and its mean linear albedo. */
uniform sampler2D streak_photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 streak_mean = vec3(0.2);
/** Width and length of the largest streaks, metres. */
uniform vec2 streak_m = vec2(4.6, 46.0);
/** What a streak takes from the light a stone gives back (0 = nothing). */
uniform float streak_depth : hint_range(0.0, 1.0) = 0.45;

group_uniforms weather;
/** The ash of the ground outside, linear. */
uniform vec3 ash_color = vec3(0.088, 0.081, 0.073);
/** How far a surface may lean and still hold all its ash, and lose the last of it: the upward part of its normal. */
uniform float ash_full = 0.85;
uniform float ash_none = 0.4;
/** What is left of wood where it burnt through, and what heat takes from a surface before that. */
uniform vec3 char_color = vec3(0.0135, 0.0128, 0.0124);
uniform vec3 scorch_color = vec3(0.42, 0.36, 0.31);
/** What is left on coal of specular_share. */
uniform float char_sheen : hint_range(0.0, 1.0) = 0.3;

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
// After so many metres everything laid on by place begins again, as on great
// stone, and the largest patches of it are as large.
const float WRAP = 184.0;
const float PATCHES = 23.0;
// Coal is as dark as its tint where that is below 1 / DEEP.
const float DEEP = 4.0;
// How many photos along and down one instance may be from another.
const vec2 APART = vec2(7.31, 11.17);
// Courses and stones are not all of a size: x how much they differ, y how soon
// that comes round again, in courses or stones.
const vec2 UNEVEN_COURSES = vec2(0.13, 2.4);
const vec2 UNEVEN_STONES = vec2(0.12, 2.9);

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

float hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// How much of a pixel `wide` metres across, `off` metres from the middle of a
// joint, the joint covers.
float in_joint(float off, float wide) {
	float half_joint = joint_m * 0.5;
	return clamp(min(off + wide * 0.5, half_joint) - max(off - wide * 0.5, -half_joint), 0.0, wide) / wide;
}

// What cut stones laid in courses `high` metres high do to the light at `where`
// (metres along a face and down it), beside their mean. `wide`: what a pixel
// covers of either.
float laid_stone(vec2 where, vec2 wide, float high) {
	vec2 size = vec2(high * stone_long, high);
	vec2 cell = where / size;
	cell.y += UNEVEN_COURSES.x * sin(cell.y * UNEVEN_COURSES.y);
	float course = floor(cell.y);
	cell.x += hash(vec2(course, 7.0)) * 3.0 + 0.5 * course;
	cell.x += UNEVEN_STONES.x * sin(cell.x * UNEVEN_STONES.y + course);
	vec2 off = (0.5 - abs(fract(cell) - 0.5)) * size;
	vec2 pixel = max(wide, vec2(0.001));
	// Of a pixel that covers a whole stone the joints are always the same share.
	vec2 mean = vec2(joint_m) / size;
	vec2 blurred = smoothstep(0.4, 1.0, pixel / size);
	vec2 joint = mix(vec2(in_joint(off.x, pixel.x), in_joint(off.y, pixel.y)), mean, blurred);
	float open = 1.0 - (1.0 - joint.x) * (1.0 - joint.y);
	float usual = 1.0 - (1.0 - mean.x) * (1.0 - mean.y);
	float tone = mix(stone_tones.x, stone_tones.y, hash(vec2(floor(cell.x), course)));
	tone = mix(tone, 1.0, max(blurred.x, blurred.y) * 0.7);
	return tone * mix(1.0, joint_light, open) / mix(1.0, joint_light, usual);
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
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + mod(world_origin_offset, vec3(WRAP));
	faces = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	ash_share = UV2.x * (1.0 - INSTANCE_CUSTOM.x);
	UV += INSTANCE_CUSTOM.y * APART * tile_m;
}

void fragment() {
	vec2 uv = UV / tile_m;
	float upright = 1.0 - smoothstep(0.35, 0.75, abs(faces.y));
	float is_cut = step(0.001, UV2.y);
	float mean = dot(photo_mean, LUMA);
	// Cut stone shows nothing of the wall's photo.
	vec3 photo = mix(to_linear(texture(surface_albedo, uv).rgb), photo_mean, is_cut);
	vec2 relief = (texture(surface_normal, uv).xy * 2.0 - 1.0) * (1.0 - is_cut);
	float broad = dot(to_linear(texture(surface_albedo, uv / BROAD_SCALE).rgb), LUMA) / mean;
	broad = (clamp(broad, 0.0, 2.0) - 1.0) * (1.0 - is_cut);
	float value = dot(photo, LUMA);
	float grain = clamp(value / mean, 0.0, 2.0) * 0.5;

	vec3 albedo = mix(photo_mean, mix(vec3(value), photo, saturation), photo_contrast) * albedo_gain;
	albedo *= COLOR.rgb * (1.0 + broad_tone * broad);

	// Along the wall, whichever way it looks, and up it: as on great stone.
	float along = abs(faces.x) > abs(faces.z) ? at.z : at.x;
	float streak = dot(streak_mean, LUMA);
	float run = dot(to_linear(texture(streak_photo, vec2(along, at.y) / streak_m).rgb), LUMA) / streak;
	float patches = dot(to_linear(texture(streak_photo, (at.xz + at.yy) / PATCHES).rgb), LUMA) / streak;
	vec2 wide = fwidth(UV);
	if (is_cut > 0.0) {
		albedo *= mix(1.0, laid_stone(UV, wide, UV2.y), upright);
		albedo *= 1.0 + 0.3 * (clamp(patches, 0.4, 1.6) - 1.0);
		albedo *= 1.0 - streak_depth * smoothstep(1.02, 0.62, run) * upright * 0.85;
		albedo *= 1.0 + 0.22 * smoothstep(1.15, 1.6, run) * upright;
	}
	float roughness = mix(roughness_range.x, roughness_range.y, grain);

	float burn = COLOR.a * 1.2;
	float bite = grain * 0.6 + (broad * 0.5 + 0.5) * 0.4;
	float scorch = burn > 0.0 ? smoothstep(bite - 0.4, bite, burn) : 0.0;
	float coal = burn > 0.0 ? smoothstep(bite, bite + 0.18, burn) : 0.0;
	albedo *= mix(vec3(1.0), scorch_color, scorch);
	albedo = mix(albedo, char_color * min(1.0, dot(COLOR.rgb, LUMA) * DEEP), coal);
	roughness = mix(roughness, 0.9, coal);

	float lie = ash_share * smoothstep(ash_none, ash_full, faces.y);
	float cover = lie > 0.0 ? smoothstep(bite - 0.15, bite + 0.2, lie * 1.3 - 0.1) : 0.0;
	albedo = mix(albedo, ash_color * (0.8 + 0.4 * grain), cover);
	roughness = mix(roughness, 0.96, cover);

	relief *= 1.0 - cover * 0.6;
	NORMAL = normalize(TANGENT * relief.x + BINORMAL * relief.y + NORMAL);
	ALBEDO = from_linear(clamp(albedo, vec3(0.008), vec3(0.8)));
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = specular_share * mix(1.0, char_sheen, coal);
}
