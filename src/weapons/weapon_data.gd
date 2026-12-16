class_name WeaponData
extends Resource
## Tuning for one weapon. Angles are in degrees, times in seconds.

## Stable name used to refer to this weapon over the network.
@export var id: StringName = &""
@export var display_name: String = "Weapon"

@export_group("Firing")
## Damage per hit before hit-zone multipliers. Applied by the host.
@export var damage: float = 20.0
@export var rounds_per_minute: float = 600.0
## Fires for as long as the trigger is held.
@export var automatic: bool = true
@export var max_range: float = 200.0
## Half-angle of the cone shots scatter within.
@export var spread_degrees: float = 0.3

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
## How far each shot pushes the view upward.
@export var recoil_pitch_degrees: float = 0.6
## Largest sideways push per shot; the direction is random.
@export var recoil_yaw_degrees: float = 0.25
## How fast a kick is applied to the view, in degrees per second.
@export var recoil_snap_speed: float = 40.0
## Share of each kick the view settles back by afterwards (0 to 1).
@export_range(0.0, 1.0) var recoil_recovery: float = 0.5
## How fast the view settles back, in degrees per second.
@export var recoil_recovery_speed: float = 6.0


func seconds_per_shot() -> float:
	return 60.0 / rounds_per_minute
