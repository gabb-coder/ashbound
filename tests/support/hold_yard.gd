class_name HoldYard
extends Node3D
## Stands in for the story's level in the checks of holding and carrying: a
## HoldJudge, three lids to take, one vent to set a lid on and to pack, and
## ammunition. It does with them what the real props do, all of it taken
## from the story's state, and nothing for the eye.

const AMMO_SOUND: SoundSet = preload("res://src/audio/sets/rifle_mag_in.tres")
const LIDS: Array[StringName] = [&"lid.a", &"lid.b", &"lid.c"]
const VENT: StringName = &"vent.two"
const PACKED: StringName = &"vent.two.packed"
const LID_ON_VENT: StringName = &"vent.two.lid"
const TAKE_SECONDS: float = 0.5
const SET_SECONDS: float = 0.5
const PACK_SECONDS: float = 2.0
const AMMO_SECONDS: float = 0.5
## Where the lids start, the vent is and the ammunition is, from this node,
## m, unless a check puts them elsewhere.
const LID_AT: Vector3 = Vector3(0.0, 0.5, -1.5)
const LID_SPACING: Vector3 = Vector3(3.0, 0.0, 0.0)
const VENT_AT: Vector3 = Vector3(0.0, 0.1, -12.0)
const AMMO_AT: Vector3 = Vector3(-4.0, 0.5, -1.5)

var judge: HoldJudge = HoldJudge.new()
var lids_at: Array[Vector3] = [LID_AT, LID_AT + LID_SPACING, LID_AT + LID_SPACING * 2.0]
var vent_at: Vector3 = VENT_AT
var ammo_at: Vector3 = AMMO_AT
var pack_seconds: float = PACK_SECONDS
## Every `completed` raised here: [hold id, peer ids].
var finished: Array[Array] = []


func _init() -> void:
	name = &"HoldYard"
	judge.name = &"HoldJudge"
	add_child(judge)


func _ready() -> void:
	for index: int in LIDS.size():
		_add_lid(LIDS[index], lids_at[index])
	_add_vent()
	var ammo: Holdable = add_thing(&"ammo", "Take ammunition", AMMO_SECONDS, ammo_at)
	ammo.completed.connect(_on_ammo_taken)
	HoldSound.put_on(ammo, AMMO_SOUND, "taking ammunition", AmmoStore.MAGAZINE_SECONDS)
	EventBus.story_carry_changed.connect(_on_carry_changed)
	for lid: StringName in LIDS:
		var carry: StoryCarry = Story.get_carry(lid)
		if carry != null:
			_on_carry_changed(lid, carry.peer_id, carry.world_position, carry.yaw)


## Something more to hold, `at` from this node.
func add_thing(id: StringName, prompt: String, seconds: float, at: Vector3) -> Holdable:
	var thing: Holdable = Holdable.new()
	thing.id = id
	thing.prompt = prompt
	thing.seconds = seconds
	thing.position = at
	thing.completed.connect(func(peer_ids: PackedInt32Array) -> void:
		finished.append([id, peer_ids]))
	add_child(thing)
	return thing


func get_thing(id: StringName) -> Holdable:
	return Carry.find(get_tree(), id)


func _add_lid(lid: StringName, at: Vector3) -> void:
	var take: Holdable = add_thing(StringName("take." + lid), "Take a lid", TAKE_SECONDS, at)
	take.is_open_to = func(_peer_id: int) -> bool:
		var carry: StoryCarry = Story.get_carry(lid)
		var is_free: bool = carry == null or carry.peer_id == 0
		return is_free and Story.state.flag(LID_ON_VENT) != lid
	take.completed.connect(func(peer_ids: PackedInt32Array) -> void:
		var world_position: Vector3 = WorldOrigin.to_world(take.global_position)
		Story.set_carry(lid, peer_ids[0], world_position, 0.0))


func _add_vent() -> void:
	var set_lid: Holdable = add_thing(&"set.vent.two", "Set the lid", SET_SECONDS, vent_at)
	set_lid.is_open_to = func(_peer_id: int) -> bool:
		return Story.state.flag(VENT) != StoryState.LID_SET
	set_lid.completed.connect(func(peer_ids: PackedInt32Array) -> void:
		var lid: StringName = Story.carried_by(peer_ids[0])
		Story.change({VENT: StoryState.LID_SET, LID_ON_VENT: lid})
		Story.set_carry(lid, 0, WorldOrigin.to_world(set_lid.global_position), 0.0))
	var pack: Holdable = add_thing(&"pack.vent.two", "Pack the rim", pack_seconds, vent_at)
	pack.most_holders = 2
	pack.is_open_to = func(_peer_id: int) -> bool:
		return Story.state.flag(VENT) == StoryState.LID_SET
	pack.progress = func() -> float: return Story.state.get_value(PACKED, 0.0)
	pack.keep_progress = func(share: float) -> void: Story.change({PACKED: share})
	pack.completed.connect(func(_peer_ids: PackedInt32Array) -> void:
		Story.change({VENT: StoryState.LID_LIDDED, PACKED: 1.0}))


func _on_ammo_taken(peer_ids: PackedInt32Array) -> void:
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		var player: Player = node as Player
		if player.is_local() and peer_ids.has(player.get_multiplayer_authority()):
			player.refill_weapon()


func _on_carry_changed(lid: StringName, _peer_id: int, at: Vector3, _yaw: float) -> void:
	var take: Holdable = get_thing(StringName("take." + lid))
	if take != null:
		take.global_position = WorldOrigin.to_local(at) + Vector3.UP * LID_AT.y
