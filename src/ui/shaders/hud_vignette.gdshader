shader_type canvas_item;
// Darkens the edges of the screen and adds a little moving grain, so the
// image reads as shot through a lens rather than drawn flat.

uniform vec4 tint : source_color = vec4(0.04, 0.015, 0.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.62;
// Distance from the centre, as a share of the half-diagonal, where the
// darkening starts and where it is strongest.
uniform float inner : hint_range(0.0, 1.5) = 0.45;
uniform float outer : hint_range(0.0, 1.5) = 1.05;
uniform float grain : hint_range(0.0, 0.2) = 0.035;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 centred = (UV - 0.5) * 2.0;
	float edge = smoothstep(inner, outer, length(centred) * 0.7071);
	float noise = hash(FRAGCOORD.xy + fract(TIME) * 61.0) - 0.5;
	COLOR = vec4(tint.rgb + noise * grain, edge * strength + abs(noise) * grain);
}
