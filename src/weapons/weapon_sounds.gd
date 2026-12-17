class_name WeaponSounds
extends Resource
## What one weapon sounds like.

## A shot.
@export var fire: SoundSet
## The trigger pulled on an empty weapon with nothing left to load.
@export var dry_fire: SoundSet
## What is heard through a reload, in order.
@export var reload_cues: Array[ReloadCue] = []

@export_group("Rounds in flight")
## One of this weapon's rounds passing close by.
@export var fly_by: SoundSet
## How close a round must pass to be heard, m.
@export var fly_by_distance: float = 6.0
