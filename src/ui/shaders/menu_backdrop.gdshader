shader_type canvas_item;
// Covers the game behind a menu: blurs it and darkens it, most strongly on
// the side the menu's text sits on.
//
// The Compatibility renderer, which the browser version uses, hands this
// shader a black picture of the game (Godot 4.4.1; why was not found). There
// the game shows through the shade instead: sharp, and so shaded more.

#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
#endif
// Mipmap level sampled; higher is blurrier.
uniform float blur : hint_range(0.0, 6.0) = 3.2;
uniform vec4 shade : source_color = vec4(0.025, 0.018, 0.022, 1.0);
// How much of the shade is mixed in everywhere.
uniform float darken : hint_range(0.0, 1.0) = 0.38;
// The same where the game cannot be blurred.
uniform float sharp_darken : hint_range(0.0, 1.0) = 0.62;
// How much more is mixed in at the left edge.
uniform float side_darken : hint_range(0.0, 1.0) = 0.55;
// Share of the width, from the left, over which the extra shade fades out.
uniform float side_reach : hint_range(0.0, 1.0) = 0.7;
// Overall strength, for fading the backdrop in.
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float side = (1.0 - smoothstep(0.0, side_reach, UV.x)) * side_darken;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	COLOR = vec4(shade.rgb, clamp(sharp_darken + side, 0.0, 1.0) * amount);
#else
	vec3 scene = textureLod(screen, SCREEN_UV, blur * amount).rgb;
	COLOR = vec4(mix(scene, shade.rgb, clamp(darken + side, 0.0, 1.0) * amount), 1.0);
#endif
}
