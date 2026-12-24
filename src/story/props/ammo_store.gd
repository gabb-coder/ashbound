class_name AmmoStore
extends RefCounted
## Taking ammunition from something in the story that has it to give: the
## crew's sledge, the box dropped on the ledge. As much as one can carry, as
## often as one likes, with free hands.


## One magazine goes into its pouch in this time, s.
const MAGAZINE_SECONDS: float = 0.65


## Has `hold` give ammunition under the name `id`, taking `seconds`, with
## `sound` for each magazine that is taken.
static func open(hold: Holdable, id: StringName, seconds: float, sound: SoundSet) -> void:
	hold.id = id
	hold.prompt = "Take ammunition"
	hold.seconds = seconds
	hold.is_open_to = func(peer_id: int) -> bool: return Story.carried_by(peer_id) == &""
	hold.completed.connect(
		func(peer_ids: PackedInt32Array) -> void: _hand_out(hold, peer_ids)
	)
	HoldSound.put_on(hold, sound, "taking ammunition", MAGAZINE_SECONDS)


## Every peer is told, and each fills up its own player's weapon.
static func _hand_out(hold: Holdable, peer_ids: PackedInt32Array) -> void:
	for node: Node in hold.get_tree().get_nodes_in_group(Player.GROUP):
		var player: Player = node as Player
		if player == null or not player.is_local():
			continue
		if peer_ids.has(player.get_multiplayer_authority()) and player.has_method(&"refill_weapon"):
			player.call(&"refill_weapon")
