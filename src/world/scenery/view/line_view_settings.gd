class_name LineViewSettings
extends Resource
## How far off ropeways and tramways are drawn, and how (LineViews), m.

## As blocks, on the desktop and in a browser.
@export var far_to: float = 1500.0
@export var web_far_to: float = 1500.0
@export var shrink: float = 120.0
## From here on a tower is its largest beams, each stouter than it is.
@export var stout_from: float = 330.0
## The blocks begin so much nearer than the pieces of a chunk end: those come
## and go by how far the middle of all of them is.
@export var chunk_overlap: float = 46.0
## Ropes are drawn so far (rope.gdshader lets them fade before), and gathered
## anew when the eye has moved so far.
@export var ropes_to: float = 560.0
@export var ropes_every: float = 40.0
## Pieces that are made into blocks in one step.
@export var pieces_a_step: int = 6
