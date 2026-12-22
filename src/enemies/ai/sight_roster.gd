class_name SightRoster
extends RefCounted
## The players every monster's Sight checks in one physics frame, gathered
## once for all of them rather than by each monster's every look: each body
## in the players group that its PlayerHealth does not hold DEAD, with its
## peer, condition, whether it is protected, the movement state it shows,
## where its feet are (local and canonical) and its yaw, all at one index; and the peers held DEAD,
## whom each Sight forgets. Gathered afresh on each physics frame, and
## whenever the scene tree, the PlayerHealth asked or the world origin is
## another than the last gathering's. Read the arrays; never change them.

static var players: Array[Player] = []
static var peers: PackedInt64Array = PackedInt64Array()
static var conditions: Array[PlayerCondition.Kind] = []
## Whether its PlayerHealth holds each protected (PlayerHealth.is_protected).
static var protections: Array[bool] = []
static var states: Array[MovementState] = []
## Feet, local and canonical.
static var feet: PackedVector3Array = PackedVector3Array()
static var world_feet: PackedVector3Array = PackedVector3Array()
## Yaws, radians.
static var yaws: PackedFloat32Array = PackedFloat32Array()
static var dead: PackedInt64Array = PackedInt64Array()

## What the last gathering was for: its physics frame, the tree's and the
## PlayerHealth's instance ids, and the world origin.
static var _frame: int = -1
static var _tree_id: int = 0
static var _health_id: int = 0
static var _origin: Vector3i = Vector3i.ZERO


## Makes the arrays hold the players in `tree` now, by `health`'s word.
static func gather(tree: SceneTree, health: PlayerHealth) -> void:
	var frame: int = Engine.get_physics_frames()
	var same_world: bool = tree.get_instance_id() == _tree_id and WorldOrigin.offset == _origin
	if frame == _frame and same_world and health.get_instance_id() == _health_id:
		return
	_frame = frame
	_tree_id = tree.get_instance_id()
	_health_id = health.get_instance_id()
	_origin = WorldOrigin.offset
	# New arrays, so a look still reading the last ones is not disturbed.
	players = []
	peers = PackedInt64Array()
	conditions = []
	protections = []
	states = []
	feet = PackedVector3Array()
	world_feet = PackedVector3Array()
	yaws = PackedFloat32Array()
	dead = PackedInt64Array()
	for node: Node in tree.get_nodes_in_group(Player.GROUP):
		var player: Player = node as Player
		if player == null or not player.is_inside_tree():
			continue
		var peer: int = player.get_multiplayer_authority()
		var condition: PlayerCondition.Kind = health.get_condition(peer)
		if condition == PlayerCondition.Kind.DEAD:
			dead.append(peer)
			continue
		var at: Vector3 = player.global_position
		players.append(player)
		peers.append(peer)
		conditions.append(condition)
		protections.append(health.is_protected(peer))
		states.append(player.get_movement_state())
		feet.append(at)
		world_feet.append(WorldOrigin.to_world(at))
		yaws.append(player.get_yaw())
