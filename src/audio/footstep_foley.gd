class_name FootstepFoley
extends RefCounted
## Works out what a body's feet did on a step, and how loudly, from its
## MovementState: the same record the camera's bob and the figure's legs
## read, so a footfall is heard on the step it is seen. A downed body drags
## itself along instead of stepping, and is heard meeting the ground as its
## posture reaches it: on the ground, or, for a body put down in the air,
## when it lands, which is then that fall rather than a landing on its feet.
## One that works itself loose from between solids scrapes along them.
##
## Holds no reference to the scene.

enum Kind { FOOTFALL, JUMP, LANDING, SLIDE, CRAWL, FALL, WEDGE }

var _settings: FoleySettings
## Footfalls the body had made when last looked at; -1 before the first look.
var _steps_seen: int = -1
var _was_on_floor: bool = true
var _stance: PlayerStance.Kind = PlayerStance.Kind.STAND
## How far down the body was when last looked at; -1 before the first look,
## so a body already down when first seen makes no sound of falling.
var _downed_seen: float = -1.0
## A fall whose posture has reached the ground while the body was in the
## air, heard when it lands.
var _fall_pending: bool = false
## How far into the slide under way it was last heard, m.
var _scraped_at: float = 0.0
## How far out from between solids it was, and where it was last heard, m.
var _eased_seen: float = 0.0
var _eased_at: float = 0.0


func _init(settings: FoleySettings) -> void:
	_settings = settings


## What the feet did since the last call. Call once for each step of
## `state`.
func update(state: MovementState) -> Array[Footwork]:
	var done: Array[Footwork] = []
	var arrived: bool = _stance == PlayerStance.Kind.VAULT and state.stance != _stance
	# A fall under way, not a body put straight down (a spawn or one seen
	# already lying there).
	var contact: float = _settings.downed_contact_share
	if _downed_seen > 0.0 and _downed_seen < contact and state.downed_amount >= contact:
		_fall_pending = true
	_downed_seen = state.downed_amount
	var lying: bool = state.downed_amount >= contact
	if state.landing_speed >= _settings.quiet_landing_speed:
		if lying and not _fall_pending:
			done.append(Footwork.new(Kind.FALL, landing_loudness(state.landing_speed)))
		elif not lying:
			done.append(Footwork.new(Kind.LANDING, landing_loudness(state.landing_speed)))
	elif _steps_seen >= 0 and state.on_floor and (state.step_count > _steps_seen or arrived):
		if state.stance == PlayerStance.Kind.DOWNED:
			done.append(Footwork.new(Kind.CRAWL, _settings.crawl_loudness))
		else:
			done.append(Footwork.new(Kind.FOOTFALL, footfall_loudness(state)))
	if _fall_pending and state.on_floor:
		_fall_pending = false
		done.append(Footwork.new(Kind.FALL, _settings.fall_loudness))
	if _was_on_floor and not state.on_floor and state.velocity.y >= _settings.jump_min_speed:
		done.append(Footwork.new(Kind.JUMP, _settings.jump_loudness))
	if _is_scrape_due(state):
		_scraped_at = state.slid
		var speed: float = state.velocity.length()
		done.append(Footwork.new(Kind.SLIDE, clampf(speed / _settings.slide_full_speed, 0.0, 1.0)))
	if _is_wedge_scrape_due(state):
		_eased_at = state.eased
		done.append(Footwork.new(Kind.WEDGE, _settings.wedge_scrape_loudness))
	_eased_seen = state.eased
	_steps_seen = state.step_count
	_was_on_floor = state.on_floor
	_stance = state.stance
	return done


## A slide is heard as it starts and then every so far along the ground.
func _is_scrape_due(state: MovementState) -> bool:
	if state.stance != PlayerStance.Kind.SLIDE:
		return false
	var begins: bool = _stance != PlayerStance.Kind.SLIDE
	return begins or state.slid - _scraped_at >= _settings.slide_scrape_distance


## Working loose is heard as it starts and then every so far on the way, too.
func _is_wedge_scrape_due(state: MovementState) -> bool:
	if state.eased <= 0.0:
		return false
	var begins: bool = state.eased < _eased_seen or _eased_seen <= 0.0
	return begins or state.eased - _eased_at >= _settings.wedge_scrape_distance


## Loudness of a footfall for a body moving as `state` says: louder the
## nearer a sprint, quieter the lower the crouch.
func footfall_loudness(state: MovementState) -> float:
	var gait: float = lerpf(_settings.walk_loudness, _settings.sprint_loudness, state.sprint_share)
	return gait * lerpf(1.0, _settings.crouch_scale, state.crouch_amount)


## Loudness of meeting the ground at `speed` m/s downward.
func landing_loudness(speed: float) -> float:
	var hardness: float = inverse_lerp(
		_settings.soft_landing_speed, _settings.hard_landing_speed, speed
	)
	return lerpf(_settings.soft_landing_loudness, 1.0, clampf(hardness, 0.0, 1.0))


## One thing the feet did.
class Footwork:
	extends RefCounted
	var kind: Kind
	## 0 to 1.
	var loudness: float

	func _init(what: Kind, how_loud: float) -> void:
		kind = what
		loudness = how_loud
