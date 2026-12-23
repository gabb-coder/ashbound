class_name Vent
extends Node3D
## One of the vents that get a lid: what is held here (setting a lid, packing
## its edge) and what the vent looks and sounds like meanwhile, all of it
## taken from the story's state (VentLook), on entering the tree as on every
## change. The light and the glowing ground are free roam's own; the story
## level lends them (take_over) and gets them back as they were.
##
## The lid itself is one of the Lids, which find their way here by the state.
##
## State, for vent `two`: `vent.two` (open, set, lidded), `vent.two.lid`,
## `vent.two.packed` and `vent.two.at`, the moment `vent.two` last changed.

const LID: String = ".lid"
const PACKED: String = ".packed"
const MOMENT: String = ".at"
## Under a lid the light hangs this high instead, m: it only gets out at the
## sides, and a lid hides it from what is above.
const LIGHT_UNDER_LID: float = 0.3
## What the smoke and sparks do when there is this little left of them.
const TOO_FEW: float = 0.03
const NEEDS_LID: String = "Needs a lid"
const NOT_YET: String = "Not this vent yet"

## What the story calls it: `vent.two`.
@export var place_id: StringName = &""
## Its lid may be set in this step only.
@export var step: StringName = &""
## Whether it flares up as it is sealed.
@export var flares: bool = false
## How loud a lid rings here, 0 to 1.
@export_range(0.0, 1.0) var ring_loudness: float = 1.0
## Which way a lid lies on it, degrees.
@export var lid_yaw_degrees: float = 0.0
@export var feel: StoryFeel
@export var choke_sound: SoundSet
@export var flare_sound: SoundSet
@export var pack_sound: SoundSet
@export var drag_sound: SoundSet

var _light: Light3D
## As free roam has it.
var _light_energy: float = 0.0
var _light_height: float = 0.0
var _light_mask: int = 0
var _ground: HotGround
var _patch: int = -1
var _shown: VentLook = VentLook.new()
var _clods_heard: int = 0
## The packing is finished; the word that the vent is sealed follows.
var _is_packed: bool = false

@onready var _set_hold: Holdable = $SetHold
@onready var _pack_hold: Holdable = $PackHold
@onready var _clay: ClayRing = $Clay
@onready var _fire: LoopingSound = $Fire
@onready var _smoke: GPUParticles3D = $Smoke
@onready var _sparks: GPUParticles3D = $Sparks


func _ready() -> void:
	add_to_group(StoryLevel.PLACE_GROUP)
	_make_holds()
	_fire.set_running(true)
	EventBus.story_changed.connect(_on_story_changed)
	EventBus.story_hold_changed.connect(_on_hold_changed)
	settle()


func _exit_tree() -> void:
	if is_instance_valid(_light):
		_light.light_energy = _light_energy
		_light.light_cull_mask = _light_mask
		_light.position.y = _light_height


func _process(delta: float) -> void:
	var target: VentLook = _wanted()
	if _flag() == StoryState.LID_LIDDED:
		_shown = target
	else:
		_shown.ease_to(target, 1.0 - exp(-feel.follow_rate * delta))
	_show()


## `light` and `ground` are what burns here in free roam.
func take_over(light: Light3D, ground: HotGround) -> void:
	_light = light
	if light != null:
		_light_energy = light.light_energy
		_light_height = light.position.y
		_light_mask = light.light_cull_mask
	_ground = ground
	_patch = ground.patch_at(WorldOrigin.to_world(global_position)) if ground != null else -1
	settle()


## Is at once as the story has it, with nothing on the way there.
func settle() -> void:
	_shown = _wanted()
	_show()
	_clods_heard = _clay.get_shown()


func get_look() -> VentLook:
	return _shown


## Where a lid that is on it lies.
func get_lid_transform() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(lid_yaw_degrees)))


func get_holdables() -> Array[Holdable]:
	return [_set_hold, _pack_hold]


## Whether this is the vent whose turn it is, and it is still open.
func is_wanted() -> bool:
	return _is_open() and Story.state.flag(StoryState.STEP) == step


## Why `peer_id`, standing at it, can do nothing here; empty when they can,
## or when there is nothing to say.
func notice_for(peer_id: int) -> String:
	if not _is_open():
		return ""
	if Story.carried_by(peer_id) == &"":
		return NEEDS_LID if is_wanted() else ""
	return "" if is_wanted() else NOT_YET


## How much of the edge is packed now, 0 to 1, also while someone is at it.
func packed_now() -> float:
	if _flag() == StoryState.LID_LIDDED or _is_packed:
		return 1.0
	var kept: float = _packed()
	var hold: StoryHold = Story.get_hold(_pack_hold.id)
	if hold == null:
		return kept
	# What is left of the time says how much is left of the work.
	var left: float = maxf(hold.ends_at - NetManager.session_time(), 0.0)
	return clampf(1.0 - left * hold.peer_ids.size() / feel.pack_seconds, kept, 1.0)


func _make_holds() -> void:
	_set_hold.id = StringName("set." + place_id)
	_set_hold.prompt = "Set the lid"
	_set_hold.seconds = feel.set_seconds
	_set_hold.is_open_to = _may_set
	_set_hold.completed.connect(_on_set)
	_pack_hold.id = StringName("pack." + place_id)
	_pack_hold.prompt = "Pack clay round the lid"
	_pack_hold.seconds = feel.pack_seconds
	_pack_hold.most_holders = feel.most_packers
	_pack_hold.is_open_to = _may_pack
	_pack_hold.progress = _packed
	_pack_hold.keep_progress = func(share: float) -> void:
		Story.change({StringName(place_id + PACKED): clampf(share, 0.0, 1.0)})
	_pack_hold.completed.connect(_on_packed)


func _may_set(peer_id: int) -> bool:
	return is_wanted() and Story.carried_by(peer_id) != &""


func _is_open() -> bool:
	return _flag() != StoryState.LID_SET and _flag() != StoryState.LID_LIDDED


func _may_pack(peer_id: int) -> bool:
	return _flag() == StoryState.LID_SET and Story.carried_by(peer_id) == &""


## Host: the lid `peer_ids` carried is on. It is laid beside the vent, too,
## for when it has to come off; until then the state says where it is.
func _on_set(peer_ids: PackedInt32Array) -> void:
	if not Story.is_host() or peer_ids.is_empty() or not _may_set(peer_ids[0]):
		return
	var lid: StringName = Story.carried_by(peer_ids[0])
	Story.change({
		place_id: StoryState.LID_SET,
		StringName(place_id + LID): lid,
		StringName(place_id + MOMENT): NetManager.session_time(),
	})
	var yaw: float = deg_to_rad(lid_yaw_degrees)
	var beside: Vector3 = global_position + Vector3.BACK.rotated(Vector3.UP, yaw) * feel.lid_beside
	Story.set_carry(lid, 0, WorldOrigin.to_world(beside), yaw)


func _on_packed(_peer_ids: PackedInt32Array) -> void:
	if Story.is_host() and _flag() == StoryState.LID_SET:
		Story.change({
			place_id: StoryState.LID_LIDDED,
			StringName(place_id + PACKED): 1.0,
			StringName(place_id + MOMENT): NetManager.session_time(),
		})


func _flag() -> StringName:
	return Story.state.flag(place_id)


func _packed() -> float:
	return Story.state.get_value(StringName(place_id + PACKED), 0.0)


func _since() -> float:
	return StoryClock.since(StringName(place_id + MOMENT))


func _wanted() -> VentLook:
	var look: VentLook = VentLook.of(_flag(), packed_now(), _since(), flares, feel)
	look.plume = feel.wanted_plume if is_wanted() else 1.0
	return look


func _show() -> void:
	if _ground != null:
		_ground.set_patch(_patch, _shown.heat, _shown.reach)
	if _light != null:
		var is_covered: bool = LidPlace.has_lid(place_id, Story.state)
		_light.light_energy = _light_energy * _shown.light
		_light.light_cull_mask = _light_mask & ~Lid.DRAWING_LAYER if is_covered else _light_mask
		_light.position.y = LIGHT_UNDER_LID if is_covered else _light_height
	_fire.level_db = feel.fire_level_db + _shown.fire_db
	_fire.pitch_semitones = _shown.fire_semitones
	_fire.set_running(_fire.level_db > feel.fire_silent_db)
	_let_out(_smoke, _shown.smoke)
	_smoke.scale = Vector3.ONE * _shown.plume
	_let_out(_sparks, _shown.sparks)
	_clay.show_share(packed_now())
	_hear_clods()


func _let_out(particles: GPUParticles3D, share: float) -> void:
	particles.emitting = share > TOO_FEW
	particles.amount_ratio = clampf(share, TOO_FEW, 1.0)


## Every clod is heard as it is slapped on. Several at once, told of late,
## are not.
func _hear_clods() -> void:
	var shown: int = _clay.get_shown()
	if shown == _clods_heard + 1:
		var at: Vector3 = WorldOrigin.to_world(_clay.get_clod_position(shown - 1))
		Sounds.make(pack_sound, at, 1.0, 0, "packing clay")
	_clods_heard = shown


func _on_story_changed(key: StringName, _value: Variant) -> void:
	if not is_inside_tree():
		return
	if key == place_id:
		_is_packed = false
	if key != place_id or _since() > feel.fresh_seconds or _flag() != StoryState.LID_LIDDED:
		return
	var at: Vector3 = WorldOrigin.to_world(global_position)
	Sounds.make(flare_sound if flares else choke_sound, at, 1.0, 0, "a vent dying")


## The lid scrapes over the ground as it is worked into place.
func _on_hold_changed(
	id: StringName, peer_ids: PackedInt32Array, _from: float, _until: float, completed: bool
) -> void:
	if not is_inside_tree():
		return
	if id == _pack_hold.id and completed:
		_is_packed = _flag() == StoryState.LID_SET
	if id == _set_hold.id and not peer_ids.is_empty() and not completed and _set_hold.may_sound():
		Sounds.make(drag_sound, WorldOrigin.to_world(global_position), 1.0, 0, "a lid dragged")
