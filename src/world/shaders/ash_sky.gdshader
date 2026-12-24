shader_type sky;
// Smoke-hazed low-sun sky. Radiance is in Godot light units: a sky of radiance 1
// lights a white surface like a directional light of energy 1 at normal
// incidence (1 unit = 4403 cd/m2 at the design point, the horizontal global
// illuminance over pi). The fitted sky above the horizon scales with the sun's
// normal irradiance Ls = LIGHT0_ENERGY * luminance(LIGHT0_COLOR), so its ratio to
// the sun is fixed by the haze model. The haze at the horizon is not: it is the
// Environment's fog colour, an absolute radiance (as the depth fog is), and it
// matches the fitted sky only at the design sun. Change the sun's energy and the
// fog's light energy together.
// The haze terms are a per-channel Perez model fitted to a Monte Carlo run:
// brown-carbon smoke, AOD 0.25 at 550 nm, Angstrom 1.8, sun 11.55 degrees up.
// The haze group is written by Atmosphere (src/world/atmosphere.gd) from the
// Environment's fog, so the horizon matches the depth fog with no seam.

group_uniforms fitted_sky;
/** Perez horizon term A per channel (dimensionless; negative brightens the horizon). */
uniform vec3 perez_a = vec3(-1.0997, -1.3422, -3.1747);
/** Perez horizon falloff B per channel (dimensionless). */
uniform vec3 perez_b = vec3(-0.3392, -0.6771, -1.9012);
/** Perez circumsolar term C per channel (dimensionless). */
uniform vec3 perez_c = vec3(15.2061, 11.0567, 6.0484);
/** Perez circumsolar falloff D (per radian), shared by the channels. */
uniform float perez_d = -2.4824;
/** Perez backscatter term E per channel (dimensionless). */
uniform vec3 perez_e = vec3(0.2457, 0.2898, 0.2612);
/** Sky radiance per unit of the sun's normal irradiance (linear RGB, light units). */
uniform vec3 perez_scale = vec3(0.47701, 0.40682, 0.38189);

group_uniforms haze;
/** Linear haze colour away from the sun, light units: Environment fog_light_color (linear) x fog_light_energy. Set by Atmosphere. */
uniform vec3 fog_color_linear = vec3(0.9497, 0.7524, 0.5998);
/** Environment.fog_sun_scatter (sunlight scattered forward by the haze). Set by Atmosphere. */
uniform float fog_sun_scatter = 0.9408;
/** Environment.fog_density: haze extinction at the viewer's height, 1/m. Set by Atmosphere. */
uniform float haze_extinction = 0.0013;
/** Elevation over which the sky hands over from the haze to the fitted sky, radians (0.07 = 4 deg). */
uniform float horizon_band = 0.07;

group_uniforms ground;
/** Mean linear albedo of the terrain seen below the horizon. */
uniform vec3 ground_albedo = vec3(0.09, 0.08, 0.07);
/** Eye height above the terrain for the ground below the horizon in the radiance
    cubemap (ambient light and reflections), metres. */
uniform float ground_view_height = 1.7;
/** Haze height used for the visible background below the horizon, metres: large
    enough that the band just under the horizon is all haze from up to ~60 m high,
    so the edge of the loaded ground never shows as a dark line. */
uniform float background_haze_height = 30.0;
/** Sky irradiance on flat ground per unit sun normal irradiance (from the same fit). */
uniform vec3 sky_irradiance_ratio = vec3(0.4291, 0.4406, 0.4639);

group_uniforms sun_disc;
/** Linear limb darkening coefficient of the disc (dimensionless). */
uniform float limb_darkening = 0.6;
/** Upper limit on the disc radiance, light units (stays below half-float overflow). */
uniform float disc_radiance_max = 4000.0;

group_uniforms sun_glow;
/** What Compatibility leaves out round the sun, seen only: the ambient light has none of it. The share it gets of the haze's forward scatter near the horizon (1 = as in the other renderers). */
uniform float haze_glow_share : hint_range(0.0, 1.0) = 0.0;
/** The halo a low sun has in dust: radiance per unit of its irradiance, taking the sky's place at the sun and falling by e over the reach, radians. Mixed, not added: what is added to a sky this bright only turns white. */
uniform float sun_halo = 0.0;
uniform float sun_halo_reach = 0.13;
/** The bloom of its disc, added: radiance per unit of its irradiance, and the angle at which it has fallen by e, radians. */
uniform float sun_bloom = 0.0;
uniform float sun_bloom_reach = 0.045;

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

vec3 perez(float cos_theta, float gamma, float cos_gamma) {
	vec3 horizon = 1.0 + perez_a * exp(perez_b / max(cos_theta, 0.01));
	vec3 circumsolar = 1.0 + perez_c * exp(perez_d * gamma) + perez_e * cos_gamma * cos_gamma;
	return horizon * circumsolar;
}

void sky() {
	vec3 sun_irradiance = vec3(0.0);
	vec3 sun_dir = vec3(0.0, 1.0, 0.0);
	if (LIGHT0_ENABLED) {
		sun_irradiance = LIGHT0_ENERGY * LIGHT0_COLOR;
		sun_dir = LIGHT0_DIRECTION;
	}
	float ls = dot(sun_irradiance, LUMA);
	float cos_gamma = clamp(dot(EYEDIR, sun_dir), -1.0, 1.0);
	float gamma = atan(length(cross(EYEDIR, sun_dir)), cos_gamma);
	// The scene's fog colour: fog_light_color plus sun scatter (the engine gives
	// directional energy to geometry with a factor of pi).
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility leaves a shadow-casting sun out of the fog's sun scatter
	// (rasterizer_scene_gles3.cpp:1482), so its fog colour is fog_light_color only.
	// A Look may ask for some of the glow back (haze_glow_share).
	float scatter_share = AT_CUBEMAP_PASS ? 0.0 : haze_glow_share;
#else
	const float scatter_share = 1.0;
#endif
	vec3 haze = fog_color_linear
			+ sun_irradiance * PI * pow(max(cos_gamma, 0.0), 8.0) * fog_sun_scatter * scatter_share;
	vec3 color;
	if (EYEDIR.y >= 0.0) {
		vec3 fitted = ls * perez_scale * perez(EYEDIR.y, gamma, cos_gamma);
		color = mix(fitted, haze, exp(-EYEDIR.y / horizon_band));
	} else {
		// Flat terrain lit by sun and sky, seen through the haze from ground_view_height.
		float haze_height = AT_CUBEMAP_PASS ? ground_view_height : background_haze_height;
		float t_ground = exp(-haze_extinction * haze_height / max(-EYEDIR.y, 1e-5));
		vec3 ground_irradiance = sun_irradiance * max(sun_dir.y, 0.0) + ls * sky_irradiance_ratio;
		color = mix(haze, ground_albedo * ground_irradiance, t_ground);
	}
	if (!AT_CUBEMAP_PASS && LIGHT0_ENABLED && LIGHT0_SIZE > 0.0) {
		// LIGHT0_SIZE is tan(angular diameter); the disc carries the sun's own irradiance.
		float radius = 0.5 * LIGHT0_SIZE;
		if (gamma < radius * 1.1) {
			float r = min(gamma / radius, 1.0);
			float limb = 1.0 - limb_darkening * (1.0 - sqrt(1.0 - r * r));
			float peak = max(max(sun_irradiance.r, sun_irradiance.g), max(sun_irradiance.b, 1e-4));
			float gain = min(PI / (PI * radius * radius), disc_radiance_max / peak);
			color += sun_irradiance * gain * limb * (1.0 - smoothstep(radius * 0.9, radius * 1.1, gamma));
		}
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (!AT_CUBEMAP_PASS) {
		// Its LIGHT0_COLOR is sRGB as it stands.
		vec3 sun_warm = LIGHT0_ENERGY * pow(LIGHT0_COLOR, vec3(2.2)) * float(LIGHT0_ENABLED);
		float halo = sun_halo > 0.0 ? exp(-gamma / sun_halo_reach) : 0.0;
		color = mix(color, sun_warm * sun_halo, halo);
		color += sun_warm * sun_bloom * exp(-pow(gamma / sun_bloom_reach, 4.0));
	}
	// Compatibility reads a sky's colour as sRGB and turns it into linear light
	// itself (gles3/shaders/sky.glsl), for the radiance map too. Given linear
	// light it draws the haze too red and the sky light too dark.
	color = max(1.055 * pow(color, vec3(1.0 / 2.4)) - 0.055, vec3(0.0));
#endif
	COLOR = color;
}
