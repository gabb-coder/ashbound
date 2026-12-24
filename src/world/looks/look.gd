class_name Look
extends Resource
## What light a chapter is played in: the sun, the sky and the haze that
## belong to one height of the sun, and the exposure for them. The numbers
## come from one model together (tools/look/) and are changed together or not
## at all. LookSwitcher puts one in place of the sandbox's own and gives that
## back. Light is in the game's one unit: 1 = 4403 cd/m2.

@export_group("Sun")
## Degrees above the horizon, and degrees west of north (-Z towards -X).
@export var sun_elevation: float = 11.55
@export var sun_azimuth: float = 34.2
@export var sun_color: Color = Color(1.0, 0.7479, 0.4264)
@export var sun_energy: float = 2.626

@export_group("Haze")
## Environment.fog_light_color, at energy 1, and fog_sun_scatter.
@export var haze_color: Color = Color(0.9775, 0.8821, 0.7976)
@export var haze_sun_scatter: float = 0.9408

@export_group("Sky")
## The uniforms of ash_sky.gdshader with these names.
@export var perez_a: Vector3 = Vector3(-1.0997, -1.3422, -3.1747)
@export var perez_b: Vector3 = Vector3(-0.3392, -0.6771, -1.9012)
@export var perez_c: Vector3 = Vector3(15.2061, 11.0567, 6.0484)
@export var perez_d: float = -2.4824
@export var perez_e: Vector3 = Vector3(0.2457, 0.2898, 0.2612)
@export var perez_scale: Vector3 = Vector3(0.47701, 0.40682, 0.38189)
@export var sky_irradiance_ratio: Vector3 = Vector3(0.4291, 0.4406, 0.4639)
@export var horizon_band: float = 0.07

## What the browser's renderer leaves out round the sun, by the same names in
## that shader; nothing of it is drawn at 0.
@export var haze_glow_share: float = 0.0
@export var sun_halo: float = 0.0
@export var sun_halo_reach: float = 0.13
@export var sun_bloom: float = 0.0
@export var sun_bloom_reach: float = 0.045

@export_group("Surfaces")
## Global shader parameters with these names: the share of its highlight that
## the floor of a crack in the ground keeps, and how far (0 to 1) blocks of
## stone are as dark in the browser as on the desktop.
@export var crack_shine: float = 1.0
@export var block_gain_linear: float = 0.0

@export_group("Camera")
## Environment.tonemap_exposure.
@export var exposure: float = 1.0
