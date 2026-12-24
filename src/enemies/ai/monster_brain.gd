class_name MonsterBrain
extends Node
## A monster's mind, on the host: each tick it decides what the monster does
## from what its Perception (its child) holds, and nothing else, and does it
## through the monster: drive() to move it (MonsterSteering), set_state() to
## tell every peer. It is the monster's child "Brain".
##
## It thinks only while this peer is the host and the monster is its own (not
## a replica) and not dead, checked every tick: a replica's or a client's
## brain does nothing, and the corpse is monster.gd's. It also waits, the
## monster standing, until its MonsterPacks (the monster's parent) has its
## ground baked: it never walks straight through what it has no way round.
##
## Each tick, in Monster.thinking, it lets Perception sense first, takes in
## the sounds and hits that came (percepts), answers the hits (poise and
## stagger: react_to_hits), runs its state (a MonsterState, src/enemies/ai/
## states), then turns the head towards what the state looks at, or for
## hit_look_seconds towards where a hit came from (MonsterSteering), unless
## the state holds the head itself (WINDUP, STRIKE). A state set by anyone
## else is taken up the next tick; one it has no script for leaves it
## standing.
##
## Its pack (its den's PackCoordinator, the Hearing, the ground) is its
## MonsterPacks'. Points are canonical; state times and the pack's are the
## pose stamp (now()), what it perceived is on Perception's clock.

## Where the Brain sits under a monster.
const PATH: NodePath = ^"Brain"

## How it carries out what the archetype asks.
@export var settings: BrainSettings = preload("res://src/enemies/ai/default_brain.tres")

## Time spent thinking in this process so far, µs: every brain (the body's
## own move in Monster.drive left out), its Perception and every pack's
## minds (PackMinds). The AI cost probe reads it.
static var think_usec: int = 0
## Of that, the time its Perception spent sensing, µs.
static var sense_usec: int = 0
## Time the bodies the brains drove spent moving (Monster.drive), µs.
static var body_usec: int = 0

var monster: Monster
var perception: Perception
## The monster's network id, and where it stood as this tick began
## (canonical): kept so its states need not ask the scene again.
var id: int = 0
var position: Vector3 = Vector3.INF
## The container whose ground, hearing and pack it uses. Left null, the
## monster's parent when that is a MonsterPacks.
var packs: MonsterPacks
## Its den's coordinator, and how it moves; both made when it first thinks.
var coordinator: PackCoordinator
var steering: MonsterSteering
## The sounds and hits taken in this tick, the most pressing first.
var percepts: Array[Percept] = []
## Whether it decides afresh this tick (BrainSettings.decide_hz): its states
## look at what they heed only then, and keep to what they decided between.
var deciding: bool = true
## The player it howls at and hunts; 0 for none.
var quarry: int = 0
## How long it is to dig at what it is looking into, s (DigSettings); 0 when
## that is nothing it digs at.
var digs_for: float = 0.0
## Until when it heeds nothing from beyond the ground it can walk, now().
var shuns_until: float = -INF
## Its den (else where it first thought), and where it lies down when it is
## beaten (INF: somewhere round home), canonical; INF until it thinks.
var home: Vector3 = Vector3.INF
var bed: Vector3 = Vector3.INF
## Its own generator, seeded with the monster's id: pauses, wander and
## search points.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## How far it is from being knocked down, and whether it may be staggered.
var poise: MonsterPoise
## The monster's archetype.
var archetype: MonsterArchetype:
	get:
		return monster.archetype

var _states: Dictionary[int, MonsterState] = {}
var _state: MonsterState
var _state_id: int = -1
## The state it last decided in, and every how many ticks it decides.
var _decided_in: int = -1
var _decide_ticks: int = 1
## now(), taken as it began thinking this tick.
var _now: float = NAN
## Its MonsterPacks, once found, and the tick stamps its monster keeps.
var _container: MonsterPacks
var _lag: LagCompensation


## The Brain of `of_monster`, or null.
static func of(of_monster: Monster) -> MonsterBrain:
	return of_monster.get_node_or_null(PATH) as MonsterBrain


func _ready() -> void:
	monster = get_parent() as Monster
	perception = get_node(^"Perception") as Perception
	_states = StateTable.make()
	poise = MonsterPoise.new(monster.archetype)
	id = monster.get_target_id()
	rng.seed = id
	_decide_ticks = maxi(roundi(Engine.physics_ticks_per_second / settings.decide_hz), 1)
	monster.thinking.connect(think)


## Whether it thinks now: this peer is the host, and the monster is its own
## and not dead.
func is_live() -> bool:
	return (
		NetRole.is_host(self) and not monster.is_replica
		and monster.state != MonsterStateId.Id.DEAD
	)


## One tick of `delta` s: it senses, then decides and acts once the ground is
## baked. Nothing while not is_live(), which its Perception has checked this
## tick (the same check, on the same monster).
func think(delta: float) -> void:
	# Perception senses first; it counts its own time.
	perception.tick(delta)
	if not perception.live:
		return
	var started: int = Time.get_ticks_usec()
	var body_before: int = body_usec
	if _lag == null:
		_lag = monster.motion.lag_compensation
	_now = _lag.pose_stamp()
	if steering == null:
		# Its ground stays baked while it is in the container's tree.
		if _container == null:
			_container = packs if packs != null else monster.get_parent() as MonsterPacks
		if _container != null and _container.baker.is_ready():
			_start(_container)
	if steering != null:
		steering.now = _now
		_decide(delta)
	think_usec += Time.get_ticks_usec() - started - (body_usec - body_before)


## The state it is in, as it runs it; null for none.
func current_state() -> MonsterState:
	return _state


## The host moment, session s, states start at and the pack keeps time by
## (Monster.set_state's pose stamp), as of this tick.
func now() -> float:
	return _now if is_finite(_now) else monster.motion.lag_compensation.pose_stamp()


## Moves on to `next` (a MonsterStateId.Id) with `param` and `aux`, telling
## every peer. The state it leaves is exited, the new one entered.
func go(next: int, param: Vector3 = Vector3.ZERO, aux: int = 0) -> void:
	monster.set_state(next, param, aux)
	_adopt(monster.state)


## Tells every peer the state it stays in has a new `param` and `aux` (ROAM's
## sniffing pauses). The state carries on.
func restate(param: Vector3, aux: int = 0) -> void:
	monster.set_state(_state_id, param, aux)


## Its pack's leader: the living packmate of its den with the lowest id,
## itself included (PackMinds.leader_of).
func pack_leader() -> Monster:
	var leader: Monster = _container.minds.leader_of(monster.den_index)
	return leader if leader != null else monster


## Every monster of its container, itself included. Read it, never change it.
func packmates() -> Array[Monster]:
	return _container.minds.members()


## Its answer to this tick's hits (the HIT percepts, with their amount, zone
## and direction): each takes poise, and a broken poise or a throat hit
## before a windup's commit staggers it (StaggerState.react), unless it gives
## up over them (YieldState.react) or is down on the ground already. Returns
## whether it changed the state, which then skips this tick's state. Hits
## also alert: the calm states look into them.
func react_to_hits() -> bool:
	if YieldState.react(self):
		return true
	return not YieldState.is_down(monster) and StaggerState.react(self)


## Whether there is a single player to face (MonsterPacks.one_player): it
## then gives up sooner.
func faces_one_player() -> bool:
	return _container != null and _container.one_player


## HUNT asks this each tick it holds an attack token on `peer` while attack
## `attack_index` (into the archetype's attacks) reaches them, they are in
## sight and within attack_front_angle of its front. Returns whether the
## attack began (WINDUP, WindupState.begin).
func begin_attack(attack_index: int, peer: int) -> bool:
	return WindupState.begin(self, attack_index, peer)


## The first time it thinks: its den's coordinator, its home, its steering.
func _start(container: MonsterPacks) -> void:
	coordinator = container.minds.coordinator_for(monster.den_index)
	var den: Node3D = container.get_den(monster.den_index)
	home = WorldOrigin.to_world(den.global_position) if den != null else monster.get_world_position()
	bed = DenPacks.bed_of(den)
	steering = MonsterSteering.new(monster, settings, coordinator, container.baker, _state_look)
	steering.home = home


func _decide(delta: float) -> void:
	position = monster.get_world_position()
	steering.at = position
	percepts = perception.take_percepts()
	# A hit that asks the head to turn comes with its HIT percept.
	if not percepts.is_empty():
		var look: Vector3 = perception.take_look_request()
		if look.is_finite():
			steering.look_after_hit(look, now() + settings.hit_look_seconds)
	if monster.state != _state_id:
		_adopt(monster.state)
	deciding = (
		not percepts.is_empty() or _state_id != _decided_in
		or (Engine.get_physics_frames() + id) % _decide_ticks == 0
	)
	_decided_in = _state_id
	steering.fresh = deciding
	var reacted: bool = not percepts.is_empty() and react_to_hits()
	if not reacted and _state != null:
		_state.tick(self, delta)
	if _state == null or not _state.holds_head(self):
		steering.turn_head(delta)


## Takes up `taken` as its state: the one it was in is exited, this entered.
func _adopt(taken: int) -> void:
	if steering != null:
		steering.look_again()
	if _state != null:
		_state.exit(self)
	_state_id = taken
	_state = _states.get(taken)
	if _state != null:
		_state.enter(self)


## What its state looks at, canonical; INF for straight ahead.
func _state_look() -> Vector3:
	return _state.look_target(self) if _state != null else Vector3.INF
