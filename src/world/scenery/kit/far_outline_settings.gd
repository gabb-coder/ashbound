class_name FarOutlineSettings
extends Resource
## How the plain boxes of a place become a few larger ones that have its outline
## (FarOutline). A dot of the screen is half a metre wide at the 400 m from
## which it is seen so.

## Boxes become one in rounds, until they are few enough triangles: in each those
## that add no more than this, m2.
@export var rounds: PackedFloat32Array = [0.02, 0.1, 0.25, 0.5, 0.9, 1.5, 2.4, 3.6]
## And never more than this share of all there is to see of the place.
@export_range(0.0, 1.0) var adds: float = 0.02
## Only what is so near may become one, m.
@export var near: float = 1.0
## Boxes may be one if that adds, seen from the front, the side and above, no more
## than this share of what it covers then, and so many square metres.
@export_range(0.0, 1.0) var fills: float = 0.35
@export var fills_m2: float = 0.1
## And if the one is no darker than the other by more than this share.
@export_range(0.0, 1.0) var tints_apart: float = 0.2
## A post, rail or limb is no thicker than this, m, and so many times as long
## as it is thick.
@export var bar_thick: float = 0.6
@export var bar_long: float = 2.0
## Two of them are one if they lean apart by no more than this, degrees, and lie
## this near each other, m: one going on where the other ends, and side by side.
@export var bar_leans: float = 10.0
@export var bar_gap: float = 0.17
@export var bar_beside: float = 0.12
## A corner of a gable may go if it is no larger than this, m2.
@export var corner_m2: float = 0.1
## The boxes of one piece are a gable if they fill at least this share of the
## outline round them.
@export_range(0.0, 1.0) var gable_filled: float = 0.75
## How much sooner than the lowest the highest are taken, for as much to see: so
## many times more.
@export var height_counts: float = 1.0
## What is left out may cover this share of all there is to see. If it would be
## more the place gets more triangles, up to so many times what it should have
## very far off; nearer it never does.
@export_range(0.0, 1.0) var leaves: float = 0.05
@export var most_times: float = 1.5
