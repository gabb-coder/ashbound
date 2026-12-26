class_name SceneryLineRules
extends Resource
## How the quarries' ropeways and tramways cross the open land: how close the
## net of them is, what state they are in. Distances are metres, slopes metres
## of rise for each metre across.
##
## Every peer works them out for itself: raise SceneryPlan.VERSION with these.

@export_group("The net")
## There is a works at about every so many metres, up to `stray` of that off
## its place. Every other row of them, from east to west, is one long ropeway
## towards the yard; from the others a tramway leads to the next row, and all
## along the middle one into the yard.
@export var works_every: float = 384.0
@export_range(0.0, 0.3) var stray: float = 0.13
## Share of the works between the ropeways from which a tramway leads away
## from the yard too, so that hardly any land is without one.
@export_range(0.0, 1.0) var branch_share: float = 0.9

@export_group("Ropeway")
## From tower to tower.
@export var span_least: float = 50.0
@export var span_most: float = 76.0
## Where a tower may not stand it is moved along the line by so much at a
## time, so many times to either side.
@export var shift: float = 5.0
@export var shifts: int = 3
## How high the rope lies on a tower: low on a crest, high in a hollow.
@export var tower_least: float = 9.0
@export var tower_most: float = 14.0
## No tower stands where the ground is steeper.
@export var tower_slope: float = 0.6
## How far a rope sags over 100 m, and half as thick as it and the one that
## hauls are.
@export var sag_of_100: float = 5.6
@export var rope_thick: float = 0.026
@export var haul_thick: float = 0.014
## A rope that would hang lower over the ground than this has come down.
@export var clear_under: float = 2.1
## Shares of the towers that lean, are broken off and lie on the ground; and
## how far one leans at most, degrees.
@export_range(0.0, 1.0) var leaning_share: float = 0.2
@export_range(0.0, 1.0) var broken_share: float = 0.07
@export_range(0.0, 1.0) var fallen_share: float = 0.1
@export var lean_most: float = 7.0
## Share of the ropes that have parted though both towers stand.
@export_range(0.0, 1.0) var parted_share: float = 0.12
## How far from the foot of a tower a fallen rope touches the ground.
@export var falls_out: float = 13.0
## Share of the works on a ropeway with a frame for its wheels.
@export_range(0.0, 1.0) var station_share: float = 0.5
## Trays for each rope from tower to tower, on average, and how high over the
## ground one still hangs.
@export var trays_a_span: float = 0.7
@export var tray_clear: float = 2.4

@export_group("Tramway")
## Steeper than this no track lies; steeper than the second it is torn up.
@export var track_slope: float = 0.4
@export var track_slope_whole: float = 0.27
## Shares of a line that are torn, have lost their rails, or lie under ash;
## each for so many lengths of track (4 m) in a row.
@export_range(0.0, 1.0) var torn_share: float = 0.14
@export_range(0.0, 1.0) var bare_share: float = 0.1
@export_range(0.0, 1.0) var buried_share: float = 0.12
@export var run_least: int = 3
@export var run_most: int = 14
## A line runs straight past a hollow at best so deep, and no viaduct is
## longer: metres from the deck to the lowest ground, and bays of 8 m.
@export var viaduct_least: float = 6.0
@export var viaduct_most: float = 14.0
@export var viaduct_bays: int = 16
## Arches that have fallen, from one to so many side by side.
@export var fallen_arches: int = 2
## A dip on the straight that is so deep has a low bridge, of so many bays at
## most.
@export var bridge_least: float = 2.6
@export var bridge_most: float = 5.0
@export var bridge_bays: int = 7
## How far the straight goes on beyond the viaduct at either end.
@export var straight_more: float = 56.0
## Rows of wagons on a line, how many in a row, and the slope a wagon still
## stands on.
@export var trains_least: int = 3
@export var trains_most: int = 5
@export var wagons_most: int = 6
@export var wagon_slope: float = 0.1
@export_range(0.0, 1.0) var derailed_share: float = 0.3
## Share of the lines with a water stand.
@export_range(0.0, 1.0) var water_share: float = 0.7

@export_group("Look")
@export var burn_least: float = 0.1
@export var burn_most: float = 0.55
