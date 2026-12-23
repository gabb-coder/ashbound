class_name HoldSettings
extends Resource
## How players hold E on things in the story and carry its lids. Distances
## are metres, times seconds. What one thing takes is on its Holdable; how
## fast a body carries is in PlayerMovementSettings.

@export_group("Finding")
## Furthest off the middle of the view a thing may be to be offered, degrees.
@export_range(0.0, 180.0, 0.1, "degrees") var look_angle_degrees: float = 60.0
## How much further than its reach a player may drift from what they are
## holding before they let go of it, m. While they hold it they may look
## anywhere.
@export var keep_slack: float = 0.25
## How often a player who holds E asks again while the host has not taken it
## up, s.
@export var ask_again_seconds: float = 1.0

@export_group("Judging")
## How much further than its reach the host lets a player be from a thing, m.
## Where it last heard they were is up to a few updates old.
@export var reach_margin: float = 1.0

@export_group("Carrying")
## E pressed for no longer than this puts a carried lid down, even where
## holding it would do something else, s.
@export var tap_seconds: float = 0.25
## How far ahead of the feet a lid is put down, m.
@export var put_down_distance: float = 0.8
## How much room a lid needs past its middle, m: with less, a wall ahead
## brings it closer to the feet.
@export var put_down_room: float = 0.45
## Most the ground ahead may lie above or below the feet, m: past a bigger
## drop the lid is put down at the feet instead.
@export var put_down_step: float = 0.5
