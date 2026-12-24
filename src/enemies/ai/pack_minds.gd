class_name PackMinds
extends Node
## What a MonsterPacks' monsters share on the host: the Hearing that hands
## each of them the sounds it hears, and one PackCoordinator per den, which
## hands out slots and attack tokens and keeps the pack's howl. It is the
## MonsterPacks' child "Minds", made before any monster, so each physics tick
## it runs before every monster thinks.
##
## Each tick on the host it tells every den's coordinator where each of its
## members is and what it is doing (update_member), so all of them are up to
## date before any brain asks for a slot or a token, and notes each den's
## leader (leader_of). A monster that leaves
## the container (despawned, freed, or the container going) is taken out of
## its den's coordinator; a dead one goes on its next update. A player its
## EnemySync forgets is forgotten by every coordinator, logged only while
## EnemySync.debug is on.
##
## Monsters with no den (den -1) share a coordinator of their own. At a place
## of the story (MonsterPacks.site_nav) everything is one pack, though each
## has a den to itself: they take turns and keep apart like any other. Its time
## counts towards MonsterBrain.think_usec.

## The key of a place's one pack among the coordinators.
const SITE_PACK: int = -2

## The sounds its monsters hear.
var hearing: Hearing

var _packs: MonsterPacks
## The EnemySync whose forgetting it follows while in the tree.
var _forgetting: EnemySync
var _coordinators: Dictionary[int, PackCoordinator] = {}
## The monsters in the container, kept as they come and go, their ids and
## their dens' coordinators.
var _members: Array[Monster] = []
var _ids: PackedInt64Array = PackedInt64Array()
var _member_coordinators: Array[PackCoordinator] = []
## Each den's leader as of this tick: its living member with the lowest id,
## of those that have not given up.
var _leaders: Dictionary[int, Monster] = {}


func _init() -> void:
	hearing = Hearing.new()
	hearing.name = "Hearing"
	add_child(hearing)
	hearing.listen_for(members)


func _enter_tree() -> void:
	_packs = get_parent() as MonsterPacks
	if _packs == null:
		return
	take_archetype(_packs.archetype)
	_members.clear()
	_ids.clear()
	_member_coordinators.clear()
	for child: Node in _packs.get_children():
		_on_child_entered(child)
	_packs.child_entered_tree.connect(_on_child_entered)
	_packs.child_exiting_tree.connect(_on_child_exiting)
	_forgetting = _sync()
	_forgetting.peer_forgotten.connect(forget_peer)


func _exit_tree() -> void:
	if _packs != null:
		_packs.child_entered_tree.disconnect(_on_child_entered)
		_packs.child_exiting_tree.disconnect(_on_child_exiting)
	if is_instance_valid(_forgetting) and _forgetting.peer_forgotten.is_connected(forget_peer):
		_forgetting.peer_forgotten.disconnect(forget_peer)
	_forgetting = null
	_coordinators.clear()
	_members.clear()
	_ids.clear()
	_member_coordinators.clear()
	_leaders.clear()


func _physics_process(_delta: float) -> void:
	if _packs == null or not NetRole.is_host(self):
		return
	var started: int = Time.get_ticks_usec()
	var now: float = _lag().pose_stamp()
	var origin: Vector3 = WorldOrigin.to_world(Vector3.ZERO)
	_leaders.clear()
	var leader_ids: Dictionary[int, int] = {}
	for index: int in _members.size():
		var monster: Monster = _members[index]
		var motor: MonsterMotor = monster.motor
		if motor == null:
			continue
		var id: int = _ids[index]
		var den: int = monster.den_index
		var state: int = monster.state
		var at: Vector3 = monster.global_position + origin
		_member_coordinators[index].update_member(id, at, motor.facing, state, now)
		if monster.has_given_up():
			continue
		if state != MonsterStateId.Id.DEAD and id < leader_ids.get(den, id + 1):
			leader_ids[den] = id
			_leaders[den] = monster
	MonsterBrain.think_usec += Time.get_ticks_usec() - started


## Every monster in the container (Hearing listens for them). Kept here:
## read it, never change it.
func members() -> Array[Monster]:
	return _members


## Den `den_index`'s leader as of this tick, on the host: its living member
## with the lowest id that has not given up (nobody follows one home); null
## before the first tick or when there is none.
func leader_of(den_index: int) -> Monster:
	var leader: Monster = _leaders.get(den_index)
	return leader if is_instance_valid(leader) else null


## Den `den_index`'s coordinator, made the first time it is asked for.
func coordinator_for(den_index: int) -> PackCoordinator:
	var pack: int = SITE_PACK if _packs != null and _packs.site_nav != null else den_index
	if not _coordinators.has(pack):
		var archetype: MonsterArchetype = _packs.archetype if _packs != null else null
		_coordinators[pack] = PackCoordinator.new(archetype)
	return _coordinators[pack]


## What lives here is now `archetype`: its hearing, and the packs that form
## from now on, go by that.
func take_archetype(archetype: MonsterArchetype) -> void:
	hearing.settings = archetype.perception
	if _members.is_empty():
		_coordinators.clear()


## Player `peer` has left: no den's pack hunts them any more. While
## EnemySync.debug is on it logs that, with how many tokens on them its
## members still hold (none, once forgotten).
func forget_peer(peer: int) -> void:
	for den_index: int in _coordinators:
		_coordinators[den_index].forget_peer(peer)
	if EnemySync.debug:
		var held: int = 0
		for index: int in _ids.size():
			held += 1 if _member_coordinators[index].token_peer(_ids[index]) == peer else 0
		print("event=forget peer=%d from=pack_coordinator dens=%d tokens=%d" % [
			peer, _coordinators.size(), held
		])


func _on_child_entered(node: Node) -> void:
	var monster: Monster = node as Monster
	if monster != null and not _members.has(monster):
		_members.append(monster)
		_ids.append(monster.get_target_id())
		_member_coordinators.append(coordinator_for(monster.den_index))


func _on_child_exiting(node: Node) -> void:
	var monster: Monster = node as Monster
	if monster == null:
		return
	var index: int = _members.find(monster)
	if index >= 0:
		_member_coordinators[index].remove_member(monster.get_target_id())
		_members.remove_at(index)
		_ids.remove_at(index)
		_member_coordinators.remove_at(index)


func _sync() -> EnemySync:
	return _packs.sync if _packs != null and _packs.sync != null else Combat.enemies


func _lag() -> LagCompensation:
	var sync: EnemySync = _sync()
	return sync.lag_compensation if sync.lag_compensation != null else Combat.lag_compensation
