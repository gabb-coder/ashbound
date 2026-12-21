class_name PlayerHealthSettings
extends Resource
## How much a player can take, and how going down, bleeding out, being
## revived and respawning are timed. Health is hit points (hp), times are
## seconds on the session clock, distances metres. The host judges with
## these; every peer feels hits with the hurt values.

@export_group("Health")
## Health when full, and after a respawn, hp.
@export var max_health: float = 100.0
## Share of `max_health` a revived player gets back, 0 to 1.
@export_range(0.0, 1.0) var revived_health_share: float = 0.3
## After a revive and after a respawn, damage is ignored for this long, s.
## Covers a whole monster windup, so a player brought back next to one is
## not sent straight back down.
@export var protection_seconds: float = 1.5

@export_group("Down and out")
## How long a downed player has for a revive while a teammate is up, s.
@export var bleed_out_seconds: float = 30.0
## How long a downed player has when nobody else is up, s.
@export var solo_bleed_out_seconds: float = 8.0
## Once nobody is up, every downed player's time is cut to at most this, s.
@export var wipe_bleed_out_seconds: float = 8.0
## How long the dead wait before they respawn, s.
@export var respawn_seconds: float = 8.0
## The first respawn point, canonical world position, m.
@export var respawn_origin: Vector3 = Vector3.ZERO
## Between respawn points: the player at index i in the sorted roster
## respawns at `respawn_origin + i * respawn_spacing`, or at the next point
## if someone stands on that one (`respawn_clearance`), m. As far apart as
## the spawner's slots, though those go by the order players joined in.
@export var respawn_spacing: Vector3 = Vector3(2.0, 0.0, 0.0)
## A respawn point with another player within this of it is passed over,
## since players pass through each other, m. Wider than two bodies (0.4 m
## radius each) and under half `respawn_spacing`, so one player can stand in
## the way of only one point.
@export var respawn_clearance: float = 0.9

@export_group("Revive")
## How long a revive has to be held, s.
@export var revive_seconds: float = 4.0
## How close the reviver has to be, feet to feet, m. Also the radius of the
## revive trigger a downed player carries.
@export var revive_range: float = 2.0
## How much further than `revive_range` the host lets a revive start or go
## on, m: what it last heard of where players are is a little old.
@export var revive_tolerance: float = 0.5

@export_group("Hurt")
## Movement speed scale at the start of a flinch from a hit of
## `hurt_full_damage` or more, 0 to 1. Lighter hits flinch less.
@export_range(0.0, 1.0) var flinch_speed_scale: float = 0.5
## How long a flinch slows the player, s.
@export var flinch_seconds: float = 0.35
## A hit this large or larger gives the full flinch, camera kick, damage
## arc and hurt sound, and the figure others see rocks its furthest, hp.
@export var hurt_full_damage: float = 40.0
## Loudness of the hurt sound for the slightest hit, 0 to 1.
@export_range(0.0, 1.0) var hurt_min_loudness: float = 0.4
## Loudness of the sound of starting a revive, 0 to 1.
@export_range(0.0, 1.0) var revive_loudness: float = 0.7

@export_group("Sounds")
## A player being hit: blow, cloth, exhale. Made by the victim.
@export var hurt_sound: SoundSet
## A revive starting: cloth, gear. Made by the reviver.
@export var revive_sound: SoundSet


## Where the player at roster index `index` respawns, canonical m.
func respawn_point(index: int) -> Vector3:
	return respawn_origin + respawn_spacing * index


## How hard a hit of `amount` hp lands, 0 to 1: 1 from `hurt_full_damage` up.
func hurt_share(amount: float) -> float:
	if hurt_full_damage <= 0.0:
		return 1.0
	return clampf(amount / hurt_full_damage, 0.0, 1.0)


## Loudness of the hurt sound for a hit of `amount` hp, 0 to 1.
func hurt_loudness(amount: float) -> float:
	return clampf(hurt_share(amount), hurt_min_loudness, 1.0)
