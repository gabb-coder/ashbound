class_name PackTokens
extends RefCounted
## Who in a pack may wind up an attack, on whom: the coordinator's attack
## tokens. A member asks while it wants one; once a tick (the first call with
## a new `now`) the asks of the tick before are settled together, flankers
## first, then the nearest, so who asked first in a tick never matters.
##
## A token is granted only while the quarry is ALIVE and unprotected, the
## member sees it, is within token_max_distance and is past its
## attack_cooldown, the quarry has fewer than max_attackers_per_target
## holders and none still to wind up, windup_gap has passed since its last
## windup start, and the pack has fewer than max_windups windups going, a
## token still to be used counting as one. So windups on one quarry start at
## least windup_gap apart, and never more than max_windups wind up at once,
## however the holders time them. A token unused after token_timeout lapses;
## one not yet used is taken back once its quarry is not open to attack or
## its holder is further than token_max_distance from it. A used token is
## given back as its holder leaves WINDUP and STRIKE (or by the brain, at
## RECOVER or STAGGER entry), and its attack_cooldown runs from then, unless
## a stagger cut the attack short before its STRIKE: an attack that never
## struck leaves the cooldown as it was, so a monster staggered in every
## windup still gets to strike within its stagger immunity.
## Pure: canonical metres, yaws in radians, session seconds.

signal granted(id: int, peer: int, at: float)
signal windup(id: int, peer: int, at: float)
signal released(id: int, peer: int, at: float, used: bool)

## One member's token.
class Token:
	extends RefCounted
	var peer: int = 0
	var granted_at: float = 0.0
	## When its windup began, session s; NAN until it does.
	var windup_at: float = NAN
	## Whether its attack got as far as its STRIKE.
	var struck: bool = false

	func _init(on: int, at: float) -> void:
		peer = on
		granted_at = at

	func started() -> bool:
		return not is_nan(windup_at)

## One member's ask in the tick being collected, with what settling it
## works out.
class Ask:
	extends RefCounted
	var peer: int = 0
	var info: Dictionary = {}
	var distance: float = INF
	var flanking: bool = false

	func _init(on: int, with_info: Dictionary) -> void:
		peer = on
		info = with_info

var archetype: MonsterArchetype

## The whole pack's members, shared with the coordinator.
var _members: Dictionary[int, PackMember]
var _tokens: Dictionary[int, Token] = {}
var _asks: Dictionary[int, Ask] = {}
## Per quarry, when its last windup on a token began, session s.
var _last_windup: Dictionary[int, float] = {}
## The tick being collected, session s.
var _now: float = NAN


func _init(pack_archetype: MonsterArchetype, members: Dictionary[int, PackMember]) -> void:
	archetype = pack_archetype
	_members = members


## Moves on to the tick at `now`: lapses tokens unused for token_timeout,
## then settles the asks of the tick before. Nothing happens for the same
## `now` twice.
func advance(now: float) -> void:
	if now == _now:
		return
	_now = now
	for id: int in _tokens.keys():
		var token: Token = _tokens[id]
		if not token.started() and now - token.granted_at >= archetype.token_timeout:
			release(id, now)
	_settle(now)
	_asks.clear()


## Member `id` wants a token on `peer`, as it sees things in `info` (see
## PackCoordinator.request_token). True while it holds that token.
func ask(id: int, peer: int, info: Dictionary, now: float) -> bool:
	var token: Token = _tokens.get(id)
	if token != null:
		if token.peer == peer and not _taken_back(id, token, info):
			return true
		release(id, now)
	_asks[id] = Ask.new(peer, info)
	return false


## Takes member `id`'s token back, if it has one, at `now`; `cut_short` when
## a stagger ends its attack (no cooldown unless it had struck).
func release(id: int, now: float, cut_short: bool = false) -> void:
	var token: Token = _tokens.get(id)
	if token == null:
		return
	_tokens.erase(id)
	var used: bool = token.started()
	var cools: bool = used and (token.struck or not cut_short)
	if cools and _members.has(id):
		_members[id].attack_ended_at = now
	released.emit(id, token.peer, now, used)


## Follows member `id`'s latest state at `now`: entering WINDUP on an unused
## token starts that windup; STRIKE after it is the attack striking; leaving
## WINDUP and STRIKE after it ends the attack.
func follow_state(id: int, now: float) -> void:
	var token: Token = _tokens.get(id)
	if token == null:
		return
	var state: int = _members[id].state
	if not token.started():
		if state == MonsterStateId.Id.WINDUP:
			token.windup_at = now
			_last_windup[token.peer] = now
			windup.emit(id, token.peer, now)
	elif state == MonsterStateId.Id.STRIKE:
		token.struck = true
	elif state != MonsterStateId.Id.WINDUP:
		release(id, now)


## The peer member `id` holds a token on; 0 for none.
func peer_of(id: int) -> int:
	var token: Token = _tokens.get(id)
	return token.peer if token != null else 0


## Everything on player `peer` goes: tokens, asks and windup times.
func forget_peer(peer: int) -> void:
	for id: int in _tokens.keys():
		if _tokens[id].peer == peer:
			release(id, _members[id].updated_at if _members.has(id) else _now)
	for id: int in _asks.keys():
		if _asks[id].peer == peer:
			_asks.erase(id)
	_last_windup.erase(peer)


func _settle(now: float) -> void:
	var candidates: Array[int] = []
	for id: int in _asks:
		if _eligible(id, _asks[id], now):
			candidates.append(id)
	candidates.sort_custom(_before)
	for id: int in candidates:
		var peer: int = _asks[id].peer
		if _room_on(peer, now):
			_tokens[id] = Token.new(peer, now)
			granted.emit(id, peer, now)


func _eligible(id: int, asked: Ask, now: float) -> bool:
	var member: PackMember = _members.get(id)
	if member == null or member.peer != asked.peer or _tokens.has(id):
		return false
	if not _open(asked.info) or not bool(asked.info.get(PackCoordinator.SIGHT, false)):
		return false
	if now - member.attack_ended_at < archetype.attack_cooldown:
		return false
	asked.distance = _distance(member, asked.info)
	asked.flanking = _flanking(member, asked.info)
	return asked.distance <= archetype.token_max_distance


## Whether one more token on `peer` keeps every limit.
func _room_on(peer: int, now: float) -> bool:
	var holders: int = 0
	for token: Token in _tokens.values():
		if token.peer == peer:
			holders += 1
			if not token.started():
				return false
	if holders >= archetype.max_attackers_per_target:
		return false
	if now - _last_windup.get(peer, -INF) < archetype.windup_gap:
		return false
	return _windups() < archetype.max_windups


## Members winding up, and tokens still to be used, across the pack.
func _windups() -> int:
	var count: int = 0
	for id: int in _members:
		var token: Token = _tokens.get(id)
		var waiting: bool = token != null and not token.started()
		if _members[id].state == MonsterStateId.Id.WINDUP or waiting:
			count += 1
	return count


func _taken_back(id: int, token: Token, info: Dictionary) -> bool:
	if token.started():
		return false
	var far: bool = _distance(_members[id], info) > archetype.token_max_distance
	return far or not _open(info)


func _before(a: int, b: int) -> bool:
	var first: Ask = _asks[a]
	var second: Ask = _asks[b]
	if first.flanking != second.flanking:
		return first.flanking
	if not is_equal_approx(first.distance, second.distance):
		return first.distance < second.distance
	return a < b


static func _open(info: Dictionary) -> bool:
	var alive: bool = info.get(PackCoordinator.ALIVE, false)
	var shielded: bool = info.get(PackCoordinator.PROTECTED, true)
	return alive and not shielded


static func _distance(member: PackMember, info: Dictionary) -> float:
	var quarry: Vector3 = info.get(PackCoordinator.POSITION, Vector3.INF)
	if not quarry.is_finite() or not member.position.is_finite():
		return INF
	return Vector2(member.position.x - quarry.x, member.position.z - quarry.z).length()


## Outside the quarry's view cone, flank_angle wide, round where it faces.
func _flanking(member: PackMember, info: Dictionary) -> bool:
	var quarry: Vector3 = info.get(PackCoordinator.POSITION, Vector3.INF)
	var facing: float = PackSlots.facing_of(info, NAN)
	var out: Vector3 = member.position - quarry
	out.y = 0.0
	if not is_finite(facing) or not out.is_finite() or out.is_zero_approx():
		return false
	return MonsterMotor.forward_of(facing).angle_to(out) > deg_to_rad(archetype.flank_angle) * 0.5
