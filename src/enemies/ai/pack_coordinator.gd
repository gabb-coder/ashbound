class_name PackCoordinator
extends RefCounted
## One den's pack as it hunts: which player each member is after, where
## round that player it goes, who may attack, how far apart the members keep
## and when the pack last howled. The host's MonsterPacks keeps one per den.
## Each member's brain tells it, once a tick and before it asks for anything,
## where the member is and what it is doing (update_member); it joins the
## hunt for a player only while it perceives that player itself, and asks
## for its slot and for an attack token. The coordinator hands out roles
## only. It never passes what one member perceives to another: alerts travel
## only as howls the others hear.
##
## Slots: PackSlots lays them out round the quarry and hands them out. A
## member's slot point (slot_point_for) is worked out from that member's own
## memory of its quarry. Projecting it onto the ground and pulling it in
## where the quarry cannot see it are scene work, done by the brain.
##
## Tokens: PackTokens decides who may wind up an attack.
##
## Pure: no scene references and no clock. Every time is passed in (`now`,
## session s: the brain's pose stamps, the same clock for every call),
## positions are canonical metres and yaws radians as Godot's (0 faces −Z,
## positive turns left).

## A token was given to member `id` to attack `peer`, at `at` (session s).
signal token_granted(id: int, peer: int, at: float)
## Member `id` began winding up on its token against `peer`, at `at`.
signal windup_started(id: int, peer: int, at: float)
## Member `id`'s token against `peer` was given back or taken back at `at`;
## `used` when its windup had begun, which starts its attack_cooldown unless
## a stagger cut the attack short before it struck.
signal token_released(id: int, peer: int, at: float, used: bool)

## Keys of a member's view of its quarry (slot_index_for, slot_point_for)
## and of a token request's info (request_token), from its own Perception
## memory. POSITION: canonical feet, drawn while seen, else last seen.
## YAW: the drawn yaw, radians, while seen now; NAN otherwise. VELOCITY:
## canonical m/s, as last seen. TIME: when that memory was made, session s.
const POSITION: StringName = &"position"
const YAW: StringName = &"yaw"
const VELOCITY: StringName = &"velocity"
const TIME: StringName = &"time"
## A token request's info also says whether the quarry is ALIVE and whether
## it is protected (PlayerHealth), and whether the member sees it now.
const ALIVE: StringName = &"alive"
const PROTECTED: StringName = &"protected"
const SIGHT: StringName = &"sight"

const DEFAULT_SETTINGS: PackCoordinatorSettings = preload(
	"res://src/enemies/ai/default_pack_coordinator.tres"
)

var archetype: MonsterArchetype
var settings: PackCoordinatorSettings

var _members: Dictionary[int, PackMember] = {}
## One per player being hunted, by peer id.
var _hunts: Dictionary[int, PackSlots] = {}
var _tokens: PackTokens
var _last_howl: float = -INF
## The latest `now` the tokens were moved on to (update_member).
var _advanced_to: float = NAN


func _init(
	pack_archetype: MonsterArchetype,
	pack_settings: PackCoordinatorSettings = DEFAULT_SETTINGS,
) -> void:
	archetype = pack_archetype
	settings = pack_settings
	_tokens = PackTokens.new(pack_archetype, _members)
	_tokens.granted.connect(token_granted.emit)
	_tokens.windup.connect(windup_started.emit)
	_tokens.released.connect(token_released.emit)


## Member `id` is at `position` (canonical feet) facing `facing` (yaw) in
## `state` (a MonsterStateId.Id) at `now`. Once a tick, before it asks for a
## slot or a token. Entering WINDUP on a token is the windup start the token
## rules count from; leaving WINDUP and STRIKE after it gives the token back
## (RECOVER, STAGGER, or giving the windup up). DEAD removes it.
func update_member(id: int, position: Vector3, facing: float, state: int, now: float) -> void:
	if now != _advanced_to:
		_advanced_to = now
		_tokens.advance(now)
	if state == MonsterStateId.Id.DEAD:
		remove_member(id)
		return
	var member: PackMember = _members.get(id)
	if member == null:
		member = _member(id)
	member.position = position
	member.facing = facing
	member.state = state
	member.updated_at = now
	_tokens.follow_state(id, now)


## Member `id` is gone (dead or despawned): out of its hunt, its token back.
func remove_member(id: int) -> void:
	leave_engagement(id)
	_members.erase(id)


## Member `id` hunts player `peer`, whom it perceives itself, from now on:
## out of any other hunt, and given a slot at its next slot_index_for.
func join_engagement(id: int, peer: int) -> void:
	var member: PackMember = _member(id)
	if member.peer == peer:
		return
	leave_engagement(id)
	member.peer = peer
	if not _hunts.has(peer):
		_hunts[peer] = PackSlots.new(archetype, settings, _members)
	_hunts[peer].add(id)


## Member `id` stops hunting (it lost its quarry): its slot goes, and its
## token, if it has one, comes back.
func leave_engagement(id: int) -> void:
	var member: PackMember = _members.get(id)
	if member == null or member.peer == 0:
		return
	_tokens.release(id, member.updated_at)
	var hunt: PackSlots = _hunts.get(member.peer)
	if hunt != null:
		hunt.remove(id)
		if hunt.is_empty():
			_hunts.erase(member.peer)
	member.peer = 0


## The slot (an index into the archetype's slot_angles) member `id` should
## take round player `peer`, given its own `member_view` of that player (see
## POSITION and the keys after it) at `now`; -1 when it is not hunting
## `peer`, has not told where it is, or no slot is free (a hunt bigger than
## the slots: it holds off). Slots are handed out again when the quarry has
## moved more than reslot_move or turned more than reslot_turn since, at
## most every reslot_interval.
func slot_index_for(id: int, peer: int, member_view: Dictionary, now: float) -> int:
	_tokens.advance(now)
	var member: PackMember = _members.get(id)
	if member == null or member.peer != peer or not member.position.is_finite():
		return -1
	return _hunts[peer].slot_for(id, member_view, now)


## Where member `id`'s slot round `peer` is, canonical, by its own
## `member_view`: at slot_radius from the quarry's position there, at the
## slot's angle from the quarry's drawn yaw while seen, else from its last
## seen heading. INF when it has no slot.
func slot_point_for(id: int, peer: int, member_view: Dictionary) -> Vector3:
	var member: PackMember = _members.get(id)
	if member == null or member.peer != peer:
		return Vector3.INF
	return _hunts[peer].point_for(id, member_view)


## Whether member `id` may wind up an attack on player `peer` now: true while
## it holds that token. Asking puts it forward; tokens are handed out at the
## start of the next tick (the next `now`) among everyone who asked in this
## one, flankers first (outside the quarry's view cone, flank_angle wide),
## then the nearest. A grant needs the quarry ALIVE and unprotected, the
## member seeing it and within token_max_distance, its attack_cooldown over,
## fewer than max_attackers_per_target holders on the quarry and none still
## to wind up, windup_gap since the quarry's last windup start, and fewer
## than max_windups windups across the pack (a token still to be used counts
## as one). A token not used within token_timeout lapses; one not yet used
## is taken back once the quarry is no longer open to attack or the member
## is further than token_max_distance from it. `info` is the member's view
## plus ALIVE, PROTECTED and SIGHT.
func request_token(id: int, peer: int, info: Dictionary, now: float) -> bool:
	_tokens.advance(now)
	var member: PackMember = _members.get(id)
	if member == null or member.peer != peer:
		return false
	return _tokens.ask(id, peer, info, now)


## Member `id` gives its token back at `now`: its brain does at RECOVER and
## STAGGER entry (`cut_short`). Its attack_cooldown runs from here if it had
## wound up, unless a stagger cut the attack short before it struck.
func release_token(id: int, now: float, cut_short: bool = false) -> void:
	_tokens.advance(now)
	_tokens.release(id, now, cut_short)


## Whether member `id` holds a token, and on whom (0 for none).
func token_peer(id: int) -> int:
	return _tokens.peer_of(id)


## Which way member `id` is pushed off packmates closer than
## separation_distance, and how hard: separation_acceleration × (1 − d /
## separation_distance) away from each, across the ground, in all at most
## separation_acceleration, m/s². Its brain adds it to where it wants to go.
func separation(id: int) -> Vector3:
	var member: PackMember = _members.get(id)
	if member == null or not member.position.is_finite():
		return Vector3.ZERO
	var push: Vector3 = Vector3.ZERO
	for other_id: int in _members:
		var other: PackMember = _members[other_id]
		if other_id == id or not other.position.is_finite():
			continue
		var away: Vector3 = member.position - other.position
		away.y = 0.0
		var distance: float = away.length()
		if distance >= archetype.separation_distance:
			continue
		var direction: Vector3 = away / distance if distance > 0.0 else _side_step(member, id, other_id)
		var share: float = 1.0 - distance / archetype.separation_distance
		push += direction * archetype.separation_acceleration * share
	return push.limit_length(archetype.separation_acceleration)


## Player `peer` has left: every hunt, slot, token and windup on them goes.
func forget_peer(peer: int) -> void:
	for id: int in _members:
		if _members[id].peer == peer:
			leave_engagement(id)
	_hunts.erase(peer)
	_tokens.forget_peer(peer)


## Whether the pack may howl at `now`: howl_cooldown since its last howl.
func may_howl(now: float) -> bool:
	return now - _last_howl >= archetype.howl_cooldown


## A member of the pack howled at `now`.
func note_howl(now: float) -> void:
	_last_howl = now


func _member(id: int) -> PackMember:
	if not _members.has(id):
		_members[id] = PackMember.new()
	return _members[id]


## Two members on the very same spot part sideways, each to its own side.
func _side_step(member: PackMember, id: int, other_id: int) -> Vector3:
	var side: float = PI * 0.5 if id > other_id else -PI * 0.5
	return MonsterMotor.forward_of(member.facing + side)
