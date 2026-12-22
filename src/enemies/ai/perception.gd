class_name Perception
extends Node
## What one monster perceives, on the host: what it sees, what it hears and
## what hits it. Its brain acts only on what this holds (memory_of,
## spotted_peers, focus, take_percepts), never on where players are. It is
## the child "Perception" of the monster's "Brain"; it finds its monster as
## its nearest Monster ancestor.
##
## It senses each tick the monster thinks, before the brain decides: its
## brain (its parent) ticks it first, and without one it is connected to
## Monster.thinking itself. It senses only while this peer is the host and
## the monster is its own and alive, checked every tick. Calling tick() more
## than once in a physics frame does nothing more.
##
## Sight (Sight). It looks sight_rate_hz times a second, on ticks spread by
## the monster's id; awareness rises by Awareness.sight_rate for the time
## since the last look (PlayerMemory). What is too old is forgotten as it
## looks.
##
## Being hit. Each hit_taken is held and dealt with on the next tick, never
## inside the hit: a HIT percept at the monster's position less the round's
## direction × hit_bearing_distance, a request to turn the head that way,
## and hit_awareness for every player it can see within hit_bearing_cone of
## that bearing (Sight.look_along). Poise and staggering are the brain's.
##
## Hearing. A Hearing router delivers what it hears with hear(); that too is
## taken in on the next tick. A player who leaves is forgotten when the
## monster's EnemySync forgets them (peer_forgotten).

## Where Perception sits under a monster.
const PATH: NodePath = ^"Brain/Perception"

## A player it remembers was forgotten (forget_peer), on the host.
signal forgot_peer(peer_id: int)

## The monster this perceives for. Found at ready when left unset.
var monster: Monster
## Whose word decides whether a player is up, down or dead. Left null,
## Combat's.
var health: PlayerHealth
## The monster's archetype's, taken at ready.
var settings: PerceptionSettings
## What it remembers. Read through the methods below.
var memory: PerceptionMemory
## Its eyes. `sight.rays_cast` counts their rays.
var sight: Sight
## Its ear: what it just heard and how it misplaces sounds (for Hearing).
var ear: NoiseEar
## Whether it sensed this tick: is_live() as its tick found it. Its brain
## thinks only then.
var live: bool = false

var _ticked_frame: int = -1
## The monster's network id, which spreads its looks over the ticks.
var _id: int = 0
## Seconds of thinking since the last look, and every how many ticks it
## looks (worked out at its first tick).
var _since_look: float = 0.0
var _look_ticks: int = 0
## Hits taken since the last tick, as HIT percepts without a bearing yet.
var _hits: Array[Percept] = []
## Percepts Hearing delivered since the last tick.
var _heard: Array[Percept] = []
## Where a hit asked the head to turn to, canonical; INF for nowhere.
var _look_request: Vector3 = Vector3.INF
## The tick stamps its monster keeps, once asked for.
var _lag: LagCompensation


## The Perception under `of_monster`, or null.
static func of(of_monster: Monster) -> Perception:
	return of_monster.get_node_or_null(PATH) as Perception


func _ready() -> void:
	if monster == null:
		monster = _find_monster()
	settings = monster.archetype.perception
	memory = PerceptionMemory.new(settings)
	sight = Sight.new(monster, settings, memory, _health)
	_id = monster.get_target_id()
	ear = NoiseEar.new(_id)
	if not get_parent() is MonsterBrain:
		monster.thinking.connect(tick)
	(monster.get_node(^"Damageable") as Damageable).hit_taken.connect(_on_hit_taken)
	var sync: EnemySync = monster.sync if monster.sync != null else Combat.enemies
	sync.peer_forgotten.connect(forget_peer)


## Whether it senses now: this peer is the host, and the monster is its own
## and not dead.
func is_live() -> bool:
	return (
		NetRole.is_host(self) and not monster.is_replica
		and monster.state != MonsterStateId.Id.DEAD
	)


## Takes in what was heard and what hit it since the last tick, and when its
## turn comes looks, then forgets what is too old. Once a physics frame;
## `delta` is the tick's length, s. Its time counts towards
## MonsterBrain.think_usec.
func tick(delta: float) -> void:
	var frame: int = Engine.get_physics_frames()
	if frame == _ticked_frame:
		return
	_ticked_frame = frame
	live = is_live()
	if not live:
		_hits.clear()
		_heard.clear()
		return
	var started: int = Time.get_ticks_usec()
	_since_look += delta
	var look: bool = _is_look_tick(frame)
	if look or not _heard.is_empty() or not _hits.is_empty():
		_sense(look)
	var spent: int = Time.get_ticks_usec() - started
	MonsterBrain.think_usec += spent
	MonsterBrain.sense_usec += spent


## The host's tick stamp it senses by, s on the session clock: every
## percept's and memory's time is on it.
func now() -> float:
	if _lag == null:
		_lag = monster.motion.lag_compensation
	return _lag.stamp()


## Hearing: a sound it heard, taken in on its next tick.
func hear(percept: Percept) -> void:
	if is_live():
		_heard.append(percept)


## Every sound and hit taken in since the last call, the one that matters
## most first (Percept.outranks).
func take_percepts() -> Array[Percept]:
	return memory.take_new()


## What it knows of player `peer`, or null.
func memory_of(peer: int) -> PlayerMemory:
	return memory.get_player(peer)


## The players it has spotted, in peer order.
func spotted_peers() -> Array[int]:
	return memory.spotted()


## What it attends to first now (PerceptionMemory.focus), or null.
func focus() -> Percept:
	return memory.focus(monster.get_world_position(), now())


## Where the latest hit asked the head to turn to, canonical, once; INF
## when no hit has since the last call.
func take_look_request() -> Vector3:
	var request: Vector3 = _look_request
	_look_request = Vector3.INF
	return request


## Forgets player `peer` (it left), and says so; it logs it too while
## EnemySync.debug is on, with whether it still remembers them (it should
## not).
func forget_peer(peer: int) -> void:
	memory.forget(peer)
	forgot_peer.emit(peer)
	if EnemySync.debug:
		print("event=forget peer=%d from=perception monster=%d remembered=%s" % [
			peer, monster.get_target_id(), memory.get_player(peer) != null
		])


## Where its head is, in local space: it sees from here and hears here.
func head_position() -> Vector3:
	return sight.eye_position()


## Rays its sight has cast so far (looks and hits).
func rays_cast() -> int:
	return sight.rays_cast


func _sense(look: bool) -> void:
	var now: float = now()
	for percept: Percept in _heard:
		memory.add(percept)
	_heard.clear()
	if not _hits.is_empty():
		var hits: Array[Percept] = _hits
		_hits = []
		for hit: Percept in hits:
			_take_hit(hit, now)
	if look:
		sight.look(now, _since_look)
		_since_look = 0.0
		memory.expire(now)


func _find_monster() -> Monster:
	var node: Node = get_parent()
	while node != null and not node is Monster:
		node = node.get_parent()
	return node as Monster


func _is_look_tick(frame: int) -> bool:
	if _look_ticks <= 0:
		_look_ticks = maxi(roundi(Engine.physics_ticks_per_second / settings.sight_rate_hz), 1)
	return (frame + _id) % _look_ticks == 0


func _take_hit(hit: Percept, now: float) -> void:
	var back: Vector3 = -hit.direction
	hit.position = monster.get_world_position() + back * settings.hit_bearing_distance
	memory.add(hit)
	if back != Vector3.ZERO:
		_look_request = hit.position
		sight.look_along(back, now)


func _on_hit_taken(amount: float, hit_zone: StringName, direction: Vector3) -> void:
	if not is_live():
		return
	var hit: Percept = Percept.new(Percept.Kind.HIT, Vector3.ZERO, now(), settings.hit_certainty)
	hit.amount = amount
	hit.zone = hit_zone
	hit.direction = direction.normalized()
	hit.met_at = monster.damageable.hit_met_at
	_hits.append(hit)


func _health() -> PlayerHealth:
	return health if health != null else Combat.player_health
