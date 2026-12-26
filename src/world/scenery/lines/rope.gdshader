shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled,
	skip_vertex_transform;

// A rope as a ribbon that always shows its broad side: never thinner than
// about a pixel, or it would come and go in dots from afar; what it lacks in
// thickness it makes up by being fainter. Its instance is HangingRope.frame():
// x along the straight line between its ends, y as much as it sags.

uniform vec3 rope_color : source_color = vec3(0.17, 0.145, 0.125);
// Half its least width, in pixels.
uniform float least_pixels = 0.62;
// How much of the faintness counts: 1 is a true share of the pixel.
uniform float faintness : hint_range(0.0, 1.0) = 0.35;
uniform float fades_from = 330.0;
uniform float fades_to = 560.0;

varying float across;
varying float half_width;
varying float pixel;
varying float strength;

void vertex() {
	float share = UV.x;
	float thick = INSTANCE_CUSTOM.x;
	vec3 at = (MODELVIEW_MATRIX * vec4(share, -4.0 * share * (1.0 - share), 0.0, 1.0)).xyz;
	vec3 along = (MODELVIEW_MATRIX * vec4(1.0, -4.0 * (1.0 - 2.0 * share), 0.0, 0.0)).xyz;
	vec3 aside = normalize(cross(along, at));
	// The desktop renderer's picture is upside down: there the scale is negative.
	pixel = max(-at.z, 0.05) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	half_width = max(thick, pixel * least_pixels);
	strength = pow(thick / half_width, faintness);
	strength *= 1.0 - smoothstep(fades_from, fades_to, length(at));
	across = UV.y * (half_width + pixel * 0.5);
	vec3 seen = at + aside * across;
	// Seen from the eye already, so the engine must not turn it again
	// (skip_vertex_transform): the fog would take it for a thing miles away.
	VERTEX = seen;
}

void fragment() {
	float off = abs(across);
	ALPHA = strength * clamp((half_width + pixel * 0.5 - off) / pixel, 0.0, 1.0);
	ALBEDO = rope_color;
	ROUGHNESS = 0.75;
	SPECULAR = 0.1;
	// To the eye and a little up, whichever side of the ribbon that is.
	NORMAL = normalize(normalize(-VERTEX) + (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz * 0.25);
}
