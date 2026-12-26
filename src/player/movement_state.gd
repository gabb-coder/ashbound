class_name MovementState
extends RefCounted
## What the body is doing this physics step. The camera, viewmodel, sounds and
## other peers' figures all read this one record, so they cannot disagree
## about when a foot lands or how hard a landing was.

## One footfall per PI of stride phase; a full left-right cycle is TAU.
const PHASE_PER_STEP: float = PI

var velocity: Vector3 = Vector3.ZERO
var on_floor: bool = true
var stance: PlayerStance.Kind = PlayerStance.Kind.STAND
## 0 standing to 1 fully crouched, eased.
var crouch_amount: float = 0.0
## 0 up to 1 fully down on the ground, eased (PlayerStance.get_downed_amount).
var downed_amount: float = 0.0
## 0 weapon at the hip to 1 at the eye.
var aim_amount: float = 0.0
## Aim amount one physics step earlier, for drawing between steps.
var previous_aim_amount: float = 0.0
## 0 at walking pace or below to 1 at full sprint speed.
var sprint_share: float = 0.0
## Advances with distance walked, so it stops when the body stops.
var stride_phase: float = 0.0
## Stride phase one physics step earlier, for drawing between steps.
var previous_stride_phase: float = 0.0
## Downward speed at touchdown in m/s. Non-zero only on the step the body
## lands.
var landing_speed: float = 0.0
## Footfalls completed since spawning.
var step_count: int = 0
## How far the body has scraped along the ground in the slide under way, m; 0
## while it does not slide.
var slid: float = 0.0
## How far the body has worked itself loose from between solids by now
## (WedgeHold), m; 0 while it does not. It takes no steps meanwhile.
var eased: float = 0.0


func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Moves the stride on by `distance` metres of ground covered at `speed` m/s.
## Faster movement takes longer steps.
func advance_stride(distance: float, speed: float, settings: PlayerMovementSettings) -> void:
	previous_stride_phase = stride_phase
	var step_length: float = (
		settings.stride_base_length + settings.stride_length_per_speed * speed
	)
	stride_phase += distance / step_length * PHASE_PER_STEP
	step_count = floori(stride_phase / PHASE_PER_STEP)


## Leaves the stride where it is for this step.
func hold_stride() -> void:
	previous_stride_phase = stride_phase


## Counts what the slide under way, if any, covers in a step of `delta` s.
## Once `velocity`, `on_floor` and `stance` are those of the step.
func advance_slide(delta: float) -> void:
	if stance != PlayerStance.Kind.SLIDE:
		slid = 0.0
	elif on_floor:
		slid += velocity.length() * delta


## Aim amount part-way between the last two physics steps.
func aim_amount_at(fraction: float) -> float:
	return lerpf(previous_aim_amount, aim_amount, fraction)


## Stride phase part-way between the last two physics steps. `fraction` is 0
## at the earlier step and 1 at the latest.
func stride_phase_at(fraction: float) -> float:
	return lerpf(previous_stride_phase, stride_phase, fraction)
