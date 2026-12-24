class_name EnemySync
extends Node
## Spawns monsters and keeps every peer's copies of them in step
## (/root/Combat/Enemies, authority 1). Combat's last child.
##
## The host spawns each monster under the registered container (the scene's
## MonsterPacks), or under that of a place of the story (MonsterPacks.site_nav),
## which a client has no need of: its copies all go under its own. It tells every peer what it is, where, its health and its
## state. A client makes a replica of it (Monster.is_replica) that
## MotionStream moves from the host's snapshots (mover id = target id) and
## that enters each state the host broadcasts once the client's view reaches
## its start. A late joiner is sent every monster still there, corpses too,
## as it is now. Ids are (1 << 40) + a serial this process counts from 1:
## never a scene target's path hash, which fits in 32 bits, nor used twice.
##
## A client holds spawns that come while no container is registered
## (HeldSpawn) until one is. A client's session starting frees its solo
## monsters; any session ending frees every replica, and the host keeps its
## own. All of it is reliable, every receiver goes through NetManager.links,
## and a spawn of an id already here, or a state or despawn for an id not
## here, is passed over.
##
## The host role is NetRole's: this node's own MultiplayerAPI being the
## server.

## A player left. Every AI part that keeps anything per peer (perception
## memories, pack slots and tokens, pending strikes) forgets them on this.
signal peer_forgotten(peer_id: int)

## Spawned ids are this plus the serial.
const ID_BASE: int = 1 << 40

## The stream and tick stamps monsters use. Combat sets its own before
## adding this node; a test running a client copy sets that copy's.
var motion: MotionStream
var lag_compensation: LagCompensation
## Judges the host's monsters' bites: its child "StrikeJudge", made at ready.
var strike_judge: StrikeJudge
## Prints what the AI forgets and judges, as event= lines (the monsters smoke).
static var debug: bool = false

## The last serial handed out in this process.
static var _serial: int = 0

var _roster: MonsterRoster = MonsterRoster.new()
## Client: spawns held while there is no container, by id.
var _held: Dictionary[int, HeldSpawn] = {}


func _ready() -> void:
	strike_judge = StrikeJudge.new()
	strike_judge.name = "StrikeJudge"
	add_child(strike_judge)
	EventBus.player_joined.connect(catch_up_peer)
	EventBus.session_started.connect(_on_session_started)
	EventBus.session_ended.connect(_on_session_ended.unbind(1))


## Monsters go under `packs` (the scene's MonsterPacks, which calls this as
## it enters the tree) from now on, one container at a time, and every held
## spawn is made there.
func register_container(packs: MonsterPacks) -> void:
	_roster.container = packs
	var held: Dictionary[int, HeldSpawn] = _held.duplicate()
	_held.clear()
	for id: int in held:
		_make_replica(id, held[id])


## `packs`, registered or a place's own, is going (it calls this as it leaves
## the tree): its monsters go with it, on every peer from the host's.
func unregister_container(packs: MonsterPacks) -> void:
	var in_packs: Callable = func(monster: Monster) -> bool: return monster.get_parent() == packs
	for monster: Monster in _roster.monsters().filter(in_packs):
		despawn(monster)
	_roster.release_where(in_packs)
	if packs == _roster.container:
		_roster.container = null


## Host: spawns a monster of `kind` (MonsterKinds) at `world_position` (canonical) facing
## `yaw` (radians) for den `den_index`, and tells every peer. In the story it
## is one certain animal, `roster_number` (Monster.roster_number), and it may
## start hurt, with `health` hp (below 0: all it has). It lives under `packs`;
## left out, the registered container. Returns it, or null when this peer is
## not the host, there is no container or the kind is unknown.
func spawn(
	kind: StringName, den_index: int, world_position: Vector3, yaw: float,
	roster_number: int = 0, health: float = -1.0, packs: MonsterPacks = null,
) -> Monster:
	var under: MonsterPacks = packs if packs != null else get_container()
	if not NetRole.is_host(self) or under == null or not MonsterKinds.has(kind):
		return null
	_serial += 1
	var monster: Monster = MonsterKinds.scene_of(kind).instantiate()
	monster.prepare(ID_BASE + _serial, kind, den_index, false, self)
	monster.roster_number = roster_number
	_roster.add(monster, world_position, yaw, under)
	if health > 0.0:
		monster.damageable.catch_up(health)
	if not multiplayer.get_peers().is_empty():
		_send_spawn(MultiplayerPeer.TARGET_PEER_BROADCAST, monster)
	EventBus.enemy_spawned.emit(monster.get_target_id(), kind, world_position)
	return monster


## Host: `monster` now has `health` hp, on every peer, without a hit.
func set_health(monster: Monster, health: float) -> void:
	var id: int = monster.get_target_id()
	if not NetRole.is_host(self) or _roster.get_monster(id) != monster:
		return
	monster.damageable.set_health(health)
	if not multiplayer.get_peers().is_empty():
		_set_health.rpc(id, health)


## Host: tells every peer that `monster` entered `state` at `started_at`
## (session s) with `param` and `aux`. Monster.set_state calls this.
func broadcast_state(
	monster: Monster, state: int, started_at: float, param: Vector3, aux: int
) -> void:
	var id: int = monster.get_target_id()
	var known: bool = _roster.get_monster(id) == monster
	if NetRole.is_host(self) and known and not multiplayer.get_peers().is_empty():
		_set_state.rpc(id, state, started_at, param, aux)


## Host: takes `monster` away on every peer, as once its corpse has sunk or
## its pack is reset.
func despawn(monster: Monster) -> void:
	if not NetRole.is_host(self):
		return
	var id: int = monster.get_target_id()
	if _roster.get_monster(id) != monster:
		monster.queue_free()
		return
	if not multiplayer.get_peers().is_empty():
		_despawn.rpc(id)
	_roster.release(id)


## Client: the host's damage left monster `target_id`, whose spawn is held
## here, with `health` hp, so its copy is made as it is now.
func hold_health(target_id: int, health: float) -> void:
	if _held.has(target_id):
		_held[target_id].health = health


## Where monsters live on this peer: the registered container, or null.
func get_container() -> MonsterPacks:
	return _roster.container if _roster.has_container() else null


## The monster with target id `id` on this peer, or null.
func get_monster(id: int) -> Monster:
	return _roster.get_monster(id)


## Every monster on this peer: the host's own, or a client's replicas.
func get_monsters() -> Array[Monster]:
	return _roster.monsters()


## Host: sends `peer_id` every monster here now, corpses too, with its
## health and state. Returns how many went: none to this peer itself, and
## none to a peer with no connection (the roster can name a peer just before
## or after its connection exists).
func catch_up_peer(peer_id: int) -> int:
	var connected: bool = multiplayer.get_peers().has(peer_id)
	if not NetRole.is_host(self) or peer_id == multiplayer.get_unique_id() or not connected:
		return 0
	for monster: Monster in _roster.monsters():
		_send_spawn(peer_id, monster)
	return _roster.size()


## Combat calls this when a player leaves.
func forget_peer(peer_id: int) -> void:
	peer_forgotten.emit(peer_id)


## `world_position` is canonical, `yaw` radians, `health` hp, `started_at`
## the host moment the state started, session s, and `roster_number` the
## story animal it is (0: none).
@rpc("authority", "call_remote", "reliable")
func _spawn(
	target_id: int, kind: StringName, den_index: int, world_position: Vector3, yaw: float,
	health: float, state: int, started_at: float, param: Vector3, aux: int, roster_number: int,
) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	var told: HeldSpawn = HeldSpawn.new(
		kind, den_index, world_position, yaw, health, roster_number
	)
	told.states.push(state, started_at, param, aux)
	NetManager.links.deliver(sender, _take_spawn.bind(target_id, told), true)


@rpc("authority", "call_remote", "reliable")
func _despawn(target_id: int) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	NetManager.links.deliver(sender, _take_despawn.bind(target_id), true)


## `started_at` is the host moment the state starts, session s.
@rpc("authority", "call_remote", "reliable")
func _set_state(target_id: int, state: int, started_at: float, param: Vector3, aux: int) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	var take: Callable = _take_state.bind(target_id, state, started_at, param, aux)
	NetManager.links.deliver(sender, take, true)


@rpc("authority", "call_remote", "reliable")
func _set_health(target_id: int, health: float) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	NetManager.links.deliver(sender, _take_health.bind(target_id, health), true)


func _take_spawn(target_id: int, told: HeldSpawn) -> void:
	var known: bool = _roster.has(target_id) or _held.has(target_id)
	if not NetRole.is_host(self) and not known and told.is_sane() and MonsterKinds.has(told.kind):
		_make_replica(target_id, told)


func _take_despawn(target_id: int) -> void:
	if not NetRole.is_host(self):
		_held.erase(target_id)
		_roster.release(target_id)


func _take_state(target_id: int, state: int, started_at: float, param: Vector3, aux: int) -> void:
	if NetRole.is_host(self):
		return
	if _held.has(target_id):
		_held[target_id].states.push(state, started_at, param, aux)
	elif _roster.has(target_id):
		_roster.get_monster(target_id).queue_state(state, started_at, param, aux)


func _take_health(target_id: int, health: float) -> void:
	if NetRole.is_host(self) or not is_finite(health):
		return
	hold_health(target_id, health)
	if _roster.has(target_id):
		_roster.get_monster(target_id).damageable.set_health(health)


## Sends `monster` as it is now to `peer_id`; 0 sends it to every peer.
func _send_spawn(peer_id: int, monster: Monster) -> void:
	_spawn.rpc_id(
		peer_id, monster.get_target_id(), monster.kind, monster.den_index,
		monster.get_world_position(), monster.global_rotation.y, monster.damageable.health,
		monster.state, monster.state_started_at, monster.state_param, monster.state_aux,
		monster.roster_number,
	)


## A client's copy of the host's monster `target_id`, as `held` describes
## it; held instead while there is no container.
func _make_replica(target_id: int, held: HeldSpawn) -> void:
	if not _roster.has_container():
		_held[target_id] = held
		return
	_roster.add_replica(target_id, held, self)
	EventBus.enemy_spawned.emit(target_id, held.kind, held.world_position)


## A client's solo monsters give way to the host's, and spawns held from
## before are stale. The host's own carry on into its session.
func _on_session_started() -> void:
	if multiplayer.is_server():
		return
	_held.clear()
	_roster.make_way(func(monster: Monster) -> bool: return not monster.is_replica)


## Replicas of a session that has gone go with it.
func _on_session_ended() -> void:
	_held.clear()
	_roster.release_where(func(monster: Monster) -> bool: return monster.is_replica)
