shader_type spatial;
render_mode cull_disabled, specular_disabled;
// The dead plants that cover the ground: grass, bracken, heather, stalks and
// what of them lies flat. Cards by the thousand, cut out of one painted
// picture (tools/models/paint_plants.py), so there is one texture to read and
// nothing else: they lie over each other many times on half the screen.
//
// The meshes (tools/models/ground_cover.py) say for each corner:
//   UV     where in the picture
//   UV2.x  how much ash is caked on there (0 = none)
//   UV2.y  how far up the plant it is: what stands far up bends in the wind
//   NORMAL how the whole patch takes light there, not the card
//   COLOR  tint
// An instance adds what ScatterKit describes. How burnt it is only darkens it.

group_uniforms picture;
/** The painted plants, sRGB, cut out by alpha. */
uniform sampler2D plants : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
/** Linear gain on the picture's colours. */
uniform vec3 albedo_gain = vec3(1.0);
/** Where the picture is cut near by, and from `far_m` on: the picture shrinks there until a blade is less than a dot, and has to be cut more kindly or all of it would be gone. */
uniform float cut_near : hint_range(0.0, 1.0) = 0.45;
uniform float cut_far : hint_range(0.0, 1.0) = 0.16;
uniform float far_m = 34.0;

group_uniforms light;
/** Share of the light on its other side that a dead leaf lets through. */
uniform float shine_through : hint_range(0.0, 1.0) = 0.55;
/** How much darker a patch is that is as burnt as any. */
uniform float burnt_share : hint_range(0.0, 1.0) = 0.35;
/** The ash of the ground outside, linear. */
uniform vec3 ash_color = vec3(0.115, 0.107, 0.098);

group_uniforms reach;
/** Each patch is drawn from this far off the eye... */
uniform float drawn_from = 0.0;
/** ...to this far, metres across the ground; 0 = however far. */
uniform float drawn_to = 0.0;
/** Over the last metres before drawn_to a patch sinks into the ground; 0 = it is gone at once. */
uniform float shrink_m = 0.0;
/** What came late grows up out of the ground: how far each batch has, by the number less 1 in INSTANCE_CUSTOM.z. 0 there is no batch. */
uniform vec4 grown = vec4(1.0);
/** The first patches end at this share of drawn_to already, the others one after the other: so there is no line where the grass ends. ScatterRing asks the material for it, so it has to say. */
uniform float thins_from : hint_range(0.0, 1.0) = 0.45;

group_uniforms wind;
/** Which way the wind blows, x and z (GustSettings.toward). */
uniform vec2 wind_toward = vec2(0.97, 0.24);
/** How far the top of a plant goes with the hardest wind, and how far it trembles, metres. */
uniform float bend_m = 0.11;
uniform float tremble_m = 0.022;
/** How fast it trembles, radians a second. */
uniform float tremble_rate = 7.0;

// Where the camera is, x and z in scene space (TerrainView).
global uniform vec2 terrain_eye;
// How hard it blows now, 0 to 1, at eight places along the wind (BentPlants).
global uniform vec4 gusts_before_eye;
global uniform vec4 gusts_behind_eye;

// As BentPlants.SPACING, metres.
const float GUST_SPACING = 16.0;

varying float ash_share;
varying float cut;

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

float gust_at(vec2 from_eye) {
	float gusts[8] = float[](gusts_before_eye.x, gusts_before_eye.y, gusts_before_eye.z, gusts_before_eye.w,
			gusts_behind_eye.x, gusts_behind_eye.y, gusts_behind_eye.z, gusts_behind_eye.w);
	float there = clamp(dot(from_eye, normalize(wind_toward)) / GUST_SPACING + 3.5, 0.0, 6.999);
	int before = int(there);
	return mix(gusts[before], gusts[before + 1], fract(there));
}

void vertex() {
	float away = distance(MODEL_MATRIX[3].xz, terrain_eye);
	if (drawn_to > 0.0) {
		float left = away < drawn_from || away >= drawn_to ? 0.0 : 1.0;
		if (shrink_m > 0.0) {
			float ends = drawn_to * mix(thins_from, 1.0, INSTANCE_CUSTOM.y);
			left *= clamp((ends - away) / shrink_m, 0.0, 1.0);
		}
		int batch = int(INSTANCE_CUSTOM.z + 0.5);
		if (batch > 0) {
			left *= grown[batch - 1];
		}
		VERTEX *= left;
	}
	if (UV2.y > 0.0) {
		// A blade that goes to the side also comes down a little.
		float up = UV2.y * UV2.y;
		float gust = gust_at(MODEL_MATRIX[3].xz - terrain_eye);
		float phase = dot(MODEL_MATRIX[3].xz + VERTEX.xz, vec2(1.7, 2.3));
		float off = up * gust * (bend_m + tremble_m * sin(TIME * tremble_rate + phase));
		vec3 pushed = vec3(wind_toward.x, -0.35, wind_toward.y) * off;
		// Into the instance's own frame, which is turned and scaled evenly.
		VERTEX += (pushed * mat3(MODEL_MATRIX)) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	}
	cut = mix(cut_near, cut_far, clamp(away / far_m, 0.0, 1.0));
	ash_share = UV2.x * (1.0 - INSTANCE_CUSTOM.x);
	COLOR.rgb *= 1.0 - burnt_share * COLOR.a;
}

void fragment() {
	vec4 seen = texture(plants, UV);
	if (seen.a < cut) {
		discard;
	}
	vec3 albedo = to_linear(seen.rgb) * albedo_gain * COLOR.rgb;
	albedo = mix(albedo, ash_color, ash_share * 0.75);
	// The engine turns the normal of a face that is seen from behind. A patch
	// has no behind.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = from_linear(clamp(albedo, vec3(0.008), vec3(0.8)));
	BACKLIGHT = albedo * shine_through;
	ROUGHNESS = 0.92;
}
