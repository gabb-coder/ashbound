extends Node3D
## For story_walkthrough.gd: a stand-in for the story's yard, for as long as
## there is no real one (StoryLevel with its props, and HoldJudge). It has
## the same places and Holdables by the same names, does with the story what
## the props are to do as holds are finished, and judges the holds of the one
## player here. Nothing of it is drawn or heard. To be deleted once the real
## level offers get_holdable().

const PLACE_GROUP: StringName = &"story_place"
const SLEDGE: Vector3 = Vector3(-1.0, 0.0, 14.0)
const VENTS: Dictionary[StringName, Vector3] = {
	&"vent.two": Vector3(-7.0, 0.0, -20.0), &"vent.five": Vector3(1.0, 0.0, 11.0),
	&"vent.six": Vector3(-20.0, 0.0, -38.0),
}
const LIDS: Array[StringName] = [&"lid.a", &"lid.b", &"lid.c"]
const VENT_OF_STEP: Dictionary[StringName, StringName] = {
	&"lid_two": &"vent.two", &"lid_five": &"vent.five", &"lid_six": &"vent.six",
}
const TAKE_SECONDS: float = 1.0
const SET_SECONDS: float = 1.5
const PACK_SECONDS: float = 12.0
const AMMO_SECONDS: float = 3.0
## Peg: down this long, then up this long, twice; then down for good, s.
const PEG_DOWN: float = 1.5
const PEG_UP: float = 2.0

var _holdables: Dictionary[StringName, Holdable] = {}


func _ready() -> void:
	_add_place(&"sledge", SLEDGE, Marker3D.new())
	for index: int in LIDS.size():
		_add_lid(LIDS[index], SLEDGE + Vector3(0.4 * index, 0.5, 0.0))
	for vent: StringName in VENTS:
		_add_place(vent, VENTS[vent], Marker3D.new())
		_add_vent(vent)
	var ammo: Holdable = _add(&"ammo", SLEDGE + Vector3(0.0, 0.5, 0.6), AMMO_SECONDS)
	ammo.completed.connect(_refill.unbind(1))
	Story.hold_requested.connect(_on_hold_requested)
	EventBus.story_carry_changed.connect(_on_carry_changed)


func _physics_process(_delta: float) -> void:
	var now: float = NetManager.session_time()
	for id: StringName in _holdables:
		var hold: StoryHold = Story.get_hold(id)
		if hold != null and now >= hold.ends_at:
			Story.set_hold(id, hold.peer_ids, hold.started_at, hold.ends_at, true)
			_holdables[id].completed.emit(hold.peer_ids)


func get_holdable(id: StringName) -> Holdable:
	return _holdables.get(id)


## Stands in for Peg being a StandingMan. `drone` is hers.
func add_peg(drone: Node3D) -> void:
	var peg: Node3D = Peg.new()
	peg.set(&"drone", drone)
	_add_place(&"peg", WorldOrigin.to_world(drone.global_position), peg)


func _add_place(id: StringName, at: Vector3, place: Node3D) -> void:
	place.name = String(id).replace(".", "_")
	place.set_meta(&"place_id", id)
	place.add_to_group(PLACE_GROUP)
	add_child(place)
	place.global_position = WorldOrigin.to_local(at)


func _add(id: StringName, at: Vector3, seconds: float) -> Holdable:
	var holdable: Holdable = Holdable.new()
	holdable.id = id
	holdable.seconds = seconds
	add_child(holdable)
	holdable.global_position = WorldOrigin.to_local(at)
	_holdables[id] = holdable
	return holdable


func _add_lid(lid: StringName, at: Vector3) -> void:
	var take: Holdable = _add(StringName("take." + lid), at, TAKE_SECONDS)
	take.is_open_to = func(peer_id: int) -> bool:
		var carry: StoryCarry = Story.get_carry(lid)
		var is_free: bool = carry == null or carry.peer_id == 0
		return is_free and not _is_on_a_vent(lid) and Story.carried_by(peer_id) == &""
	take.completed.connect(func(peer_ids: PackedInt32Array) -> void:
		Story.set_carry(lid, peer_ids[0], Vector3.ZERO, 0.0)
	)


func _add_vent(vent: StringName) -> void:
	var packed: StringName = StringName(vent + ".packed")
	var put_on: Holdable = _add(StringName("set." + vent), VENTS[vent], SET_SECONDS)
	put_on.is_open_to = func(peer_id: int) -> bool:
		var is_turn: bool = VENT_OF_STEP.get(Story.state.flag(&"step"), &"") == vent
		return is_turn and Story.state.flag(vent) == &"open" and Story.carried_by(peer_id) != &""
	put_on.completed.connect(func(peer_ids: PackedInt32Array) -> void:
		var lid: StringName = Story.carried_by(peer_ids[0])
		Story.set_carry(lid, 0, VENTS[vent], 0.0)
		Story.change({vent: &"set", StringName(vent + ".lid"): lid})
	)
	var pack: Holdable = _add(StringName("pack." + vent), VENTS[vent], PACK_SECONDS)
	pack.is_open_to = func(_peer_id: int) -> bool: return Story.state.flag(vent) == &"set"
	pack.progress = func() -> float: return Story.state.get_value(packed, 0.0)
	pack.keep_progress = func(share: float) -> void: Story.change({packed: share})
	pack.completed.connect(func(_peer_ids: PackedInt32Array) -> void:
		Story.change({vent: &"lidded", packed: 1.0})
	)


func _is_on_a_vent(lid: StringName) -> bool:
	for vent: StringName in VENTS:
		var is_on: bool = Story.state.flag(vent) != &"open"
		if is_on and Story.state.flag(StringName(vent + ".lid")) == lid:
			return true
	return false


func _on_hold_requested(peer_id: int, id: StringName, wants: bool) -> void:
	if id == &"put_down":
		_put_down(peer_id)
		return
	var holdable: Holdable = get_holdable(id)
	var hold: StoryHold = Story.get_hold(id)
	var now: float = NetManager.session_time()
	if holdable == null:
		return
	if not wants and hold != null:
		var share: float = inverse_lerp(hold.started_at, hold.ends_at, now)
		holdable.keep_progress.call(clampf(share, 0.0, 1.0))
		Story.set_hold(id, PackedInt32Array(), 0.0, 0.0, false)
	elif wants and hold == null and _may_hold(peer_id, holdable):
		# Dated back by what is done already.
		var started_at: float = now - float(holdable.progress.call()) * holdable.seconds
		Story.set_hold(id, [peer_id], started_at, started_at + holdable.seconds, false)


func _may_hold(peer_id: int, holdable: Holdable) -> bool:
	var eyes: Vector3 = GameState.get_player_position(peer_id) + Vector3.UP * 1.6
	var at: Vector3 = WorldOrigin.to_world(holdable.global_position)
	return eyes.distance_to(at) <= holdable.reach and holdable.is_open_to.call(peer_id)


func _put_down(peer_id: int) -> void:
	var lid: StringName = Story.carried_by(peer_id)
	if lid != &"":
		Story.set_carry(lid, 0, GameState.get_player_position(peer_id), 0.0)


func _on_carry_changed(lid: StringName, peer_id: int, world_position: Vector3, _yaw: float) -> void:
	if peer_id == 0:
		get_holdable(StringName("take." + lid)).global_position = WorldOrigin.to_local(world_position)


func _refill() -> void:
	for player: Player in get_tree().get_nodes_in_group(Player.GROUP):
		var weapon: Weapon = player.get_node(^"Head/Camera3D/Weapon")
		if weapon.has_method(&"refill"):
			weapon.call(&"refill")
		else:
			weapon.ammo_in_reserve = weapon.data.reserve_ammo


## Falls and rises by the ordinary drone's own way of doing so, from the cue
## on or from the start of a scene that finds it given.
class Peg:
	extends Node3D

	var drone: Node3D

	var _is_falling: bool = false

	func _physics_process(_delta: float) -> void:
		var is_told: bool = Story.state.flag(&"cue.peg_falls") == StoryCue.FIRED
		if is_told and not _is_falling and Story.state.flag(&"peg") != &"down":
			_is_falling = true
			_fall()

	func _fall() -> void:
		var health: Damageable = drone.get_node(^"Damageable")
		for time: int in 3:
			drone.set(&"respawn_seconds", PEG_DOWN if time < 2 else 100000.0)
			Combat.damage_target(health.target_id, health.max_health, &"body", 0)
			if time < 2:
				await get_tree().create_timer(PEG_DOWN + PEG_UP).timeout
		Story.change({&"peg": &"down"})
