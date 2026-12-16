class_name StrideBob
extends RefCounted
## The shape of a walking bob, as functions of stride phase. A foot lands
## each time the phase passes a multiple of PI (see MovementState), so the
## bob is tied to the steps taken and stops when the body stops.


## Up-and-down part, -1 to 1: lowest as each foot lands, highest mid-step.
static func vertical(phase: float) -> float:
	return -cos(2.0 * phase)


## Side-to-side part, -1 to 1: one full swing per pair of steps, leaning
## over each foot in turn.
static func lateral(phase: float) -> float:
	return sin(phase)
