class_name AcreFeel
extends Resource
## The numbers of Chapter 2 that belong to nothing built for it: the marks
## that lead up to whoever wakes.

@export_group("Marks of being dragged")
## How long the mark is that ends where somebody wakes, m.
@export var mark_length: float = 9.0
## No mark is drawn that would be shorter than this, m.
@export var mark_least: float = 2.0
## It ends this far short of their feet, m.
@export var mark_short: float = 0.4
## How many are kept: the oldest goes when there is one more.
@export var marks_kept: int = 4
## It passes the Standing Men and what else stands there at this distance, m.
@export var mark_clear: float = 1.0
## How far it is turned at a time to find such a way, degrees.
@export var mark_turn: float = 15.0
