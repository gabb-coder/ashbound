class_name RemoteMovement
extends RefCounted
## Rebuilds what another peer's body is doing from the updates it sends, as
## the same MovementState the local player's motor fills. The figure, the
## weapon and sounds then read one kind of record for every player.
##
## Holds no reference to the scene.

var state: MovementState = MovementState.new()
var stance: PlayerStance

var _settings: PlayerMovementSettings
var _was_on_floor: bool = true
## Downward speed on the latest step spent in the air, in m/s.
var _fall_speed: float = 0.0


func _init(settings: PlayerMovementSettings) -> void:
	_settings = settings
	stance = PlayerStance.new(settings)


## Advances by `delta` seconds. `velocity` is how the drawn body is moving in
## m/s; `flags` are PlayerStateFlags from the same moment.
func update(velocity: Vector3, flags: int, delta: float) -> void:
	var on_floor: bool = PlayerStateFlags.is_on_floor(flags)
	stance.follow(PlayerStateFlags.stance_of(flags), delta)
	state.velocity = velocity
	state.on_floor = on_floor
	state.stance = stance.kind
	state.advance_slide(delta)
	var is_loosening: bool = PlayerStateFlags.is_working_loose(flags)
	state.eased = state.eased + velocity.length() * delta if is_loosening else 0.0
	state.crouch_amount = stance.get_crouch_amount()
	state.downed_amount = stance.get_downed_amount()
	var speed: float = state.get_horizontal_speed()
	state.sprint_share = clampf(
		inverse_lerp(_settings.walk_speed, _settings.sprint_speed, speed), 0.0, 1.0
	)

	state.landing_speed = _fall_speed if on_floor and not _was_on_floor else 0.0
	_fall_speed = 0.0 if on_floor else maxf(-velocity.y, 0.0)
	_was_on_floor = on_floor

	if on_floor and not _is_carried() and not is_loosening:
		state.advance_stride(speed * delta, speed, _settings)
	# Remote bodies are advanced once per drawn frame, so there is nothing to
	# draw between steps.
	state.hold_stride()


## Starts the stride afresh and forgets any fall under way, for a body that
## has just reappeared somewhere else (a respawn or a correction): the jump
## makes no footfall and no landing.
func reset_stride() -> void:
	state.stride_phase = 0.0
	state.previous_stride_phase = 0.0
	state.step_count = 0
	state.landing_speed = 0.0
	_fall_speed = 0.0
	_was_on_floor = true


## True while the body is sprinting fast enough to have lowered its weapon,
## climbing, or down. The same rule the local player uses.
func is_weapon_lowered() -> bool:
	var running: bool = stance.kind == PlayerStance.Kind.SPRINT and state.sprint_share > 0.0
	var not_upright: bool = (
		stance.kind == PlayerStance.Kind.VAULT or stance.kind == PlayerStance.Kind.DOWNED
	)
	return running or not_upright


## Sliding and climbing move the body without steps.
func _is_carried() -> bool:
	return stance.kind == PlayerStance.Kind.SLIDE or stance.kind == PlayerStance.Kind.VAULT
