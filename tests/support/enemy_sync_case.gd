class_name EnemySyncCase
extends ClientCopyCase
## Shared by the tests of EnemySync across a real ENet connection. Each
## client copy gets an EnemySync of its own ("Enemies" under its stand-in
## Combat, where the host's RPCs land) and a MonsterPacks for its copies,
## "Packs", which registers there once a test puts it under the copy's root
## (_register_client_packs). The host's MonsterPacks is in the tree, and so
## registered, from the start. Neither has a level to bake, so neither
## spawns packs of its own.
##
## A host monster and a client's copy of it cannot both live in this one
## process: both would register their id with this process's Combat. So a
## test either reads what the host sends where the client holds it (no
## container registered), or has the host send spawns for ids it has no
## monster of (COPY_ID and on) and watches the client's copies of those.

const ASHMAW: StringName = &"ashmaw"
const DEN: int = 2
## Ids the host has no monster for.
const COPY_ID: int = EnemySync.ID_BASE + 1000000
## Long enough for a reliable RPC to cross, physics ticks.
const RPC_TICKS: int = 60
const EXACT: float = 0.0001

var _client_sync: EnemySync
var _client_packs: MonsterPacks
var _host_packs: MonsterPacks


func _add_client_systems(combat: StubCombat) -> void:
	var sync: EnemySync = EnemySync.new()
	sync.name = "Enemies"
	sync.motion = combat.get_node("Motion")
	sync.lag_compensation = combat.get_node("LagCompensation")
	combat.add_child(sync)


func before_each() -> void:
	await super()
	_client_sync = _client_combat.get_node("Enemies")
	_client_packs = MonsterPacks.new()
	_client_packs.name = "Packs"
	_client_packs.sync = _client_sync
	autofree(_client_packs)
	_host_packs = MonsterPacks.new()
	add_child_autofree(_host_packs)


## The client's container enters its tree and so registers with its
## EnemySync: copies are made there from now on, the held ones at once.
func _register_client_packs() -> void:
	_client_root.add_child(_client_packs)


## Waits, a physics tick at a time, until `done` (-> bool) holds, at most
## `ticks` ticks. Returns whether it did.
func _until(done: Callable, ticks: int = RPC_TICKS) -> bool:
	for tick: int in ticks:
		if done.call():
			return true
		await wait_physics_frames(1)
	return done.call()


## The host sends the client a spawn of `id` at MOVER_AT, with `health`, in
## `state` since `started_at` (session s), as animal `roster_number`.
func _send_copy(
	id: int, health: float, state: int, started_at: float, roster_number: int = 0
) -> void:
	Combat.enemies._spawn.rpc_id(
		_client_id(), id, ASHMAW, DEN, MOVER_AT, MOVER_YAW, health, state, started_at,
		Vector3.ZERO, 0, roster_number,
	)
