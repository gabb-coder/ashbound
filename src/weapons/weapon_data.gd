class_name WeaponData
extends Resource
## Tuning for one weapon. Angles are in degrees, times in seconds, distances
## in metres.

## Stable name used to refer to this weapon over the network.
@export var id: StringName = &""
@export var display_name: String = "Weapon"

@export_group("Firing")
## Damage per hit before hit-zone multipliers. Applied by the host.
@export var damage: float = 20.0
@export var rounds_per_minute: float = 600.0
## Fires for as long as the trigger is held.
@export var automatic: bool = true
## How steadily the weapon is held: what scatters its shots.
@export var spread: SpreadSettings

@export_group("Ballistics")
## Speed of the round as it leaves the barrel, m/s.
@export var muzzle_velocity: float = 880.0
## Air drag: the share of its speed a round loses per metre flown, 1/m.
@export var drag: float = 0.0015
## Downward pull on the round, m/s^2.
@export var gravity: float = 9.81
## Distance at which a round crosses the line of sight again, m. The barrel
## is tilted up to suit; 0 leaves it level with the sights.
@export var zero_range: float = 100.0
## Distance flown after which a round is spent, m.
@export var max_range: float = 400.0
## One round in this many is a tracer, drawn in flight; 0 for none.
@export var tracer_every: int = 3
## Mass of the round, g. With its speed, how hard it pushes what it hits.
@export var round_mass_grams: float = 4.0

@export_group("Ammo")
@export var magazine_size: int = 30
@export var reserve_ammo: int = 90
@export var reload_seconds: float = 1.8

@export_group("Handling")
## Seconds to raise the weapon from the hip to the eye, or lower it again.
@export var aim_seconds: float = 0.22
## How much the view magnifies when fully aimed: 1 is none.
@export var aim_zoom: float = 1.25
## Seconds to bring the weapon back up after sprinting or climbing. It
## cannot fire until then.
@export var ready_seconds: float = 0.2

@export_group("Recoil")
## The weapon's recoil, shot by shot.
@export var recoil: RecoilPattern

@export_group("Sound")
@export var sounds: WeaponSounds


func seconds_per_shot() -> float:
	return 60.0 / rounds_per_minute


## Momentum of a round at `speed` m/s, in kg m/s.
func round_momentum(speed: float) -> float:
	return round_mass_grams * 0.001 * speed
