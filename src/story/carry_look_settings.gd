class_name CarryLookSettings
extends Resource
## How a lid carried in both hands looks, and where the rifle goes
## meanwhile. Distances are metres, angles degrees, times seconds. All of it
## is cosmetic.

## How long it takes to get the lid up and the rifle out of the way, and the
## rifle back once the lid is put down, s.
@export var seconds: float = 0.45

@export_group("Own View")
## Where the rifle hangs, from where it is held, m: below the picture.
@export var own_rifle_offset: Vector3 = Vector3(0.05, -0.42, 0.15)
## How the rifle turns as it is let hang, degrees: pitch, yaw, roll.
@export var own_rifle_rotation_degrees: Vector3 = Vector3(-35.0, 10.0, 0.0)
## How far below its place the lid comes up from, m.
@export var own_lid_drop: float = 0.4

@export_group("Seen By Others")
## Where the lid is held, from where the back bends, m: against the belly.
@export var lid_offset: Vector3 = Vector3(0.0, -0.08, -0.36)
## The least height of its middle over the feet, m, so that a carrier who
## crouches does not push it into the ground.
@export var lid_least_height: float = 0.52
## How far out it is held then, away from the knees, m for each m that its
## middle is kept up.
@export var lid_push_out: float = 1.0
## How it is turned, degrees: pitch, yaw, roll. However the back leans.
@export var lid_rotation_degrees: Vector3 = Vector3(-8.0, 0.0, 0.0)
## How far below its place the lid comes up from, m.
@export var lid_drop: float = 0.35
## Where the rifle hangs across the back, from where the back bends, m: flat
## against the pack, muzzle down to the left. On top of this comes the turn
## of a lowered weapon (ViewmodelSettings).
@export var rifle_offset: Vector3 = Vector3(0.015, 0.363, 0.25)
## How it is turned there, degrees: pitch, yaw, roll.
@export var rifle_rotation_degrees: Vector3 = Vector3(-41.7, 43.3, 19.1)


static func placed(offset: Vector3, rotation_degrees: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(rotation_degrees * (PI / 180.0)), offset)
