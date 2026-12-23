extends "res://tests/manual/story_net_smoke.gd"
## One peer of the check of what the story puts into the yard. Run it through
## story_yard_smoke.sh.
##
## The host sets a lid on Vent Two and seals it, sets one on Vent Five, hands
## the first guest the third, and has Peg fall her three times. Every peer
## logs what stands in its own yard and what it has heard.

const LISTENED_FOR: Array[StringName] = [
	&"impact_lid", &"vent_choke", &"standing_man_fall", &"stone_fall",
]
const PATCH_TWO: int = 1

var _heard: Dictionary[StringName, int] = {}


func _ready() -> void:
	EventBus.noise_made.connect(func(sound: SoundSet, _at: Vector3, _loud: float, _by: int) -> void:
		_heard[sound.id] = _heard.get(sound.id, 0) + 1
	)
	super()


func _first_changes() -> void:
	_put_on(&"lid.a", &"vent.two", &"lid_two")


func _lose_a_change() -> void:
	_level().get_holdable(&"pack.vent.two").completed.emit([1] as PackedInt32Array)


func _later_changes() -> void:
	_put_on(&"lid.b", &"vent.five", &"lid_five")
	Story.set_carry(&"lid.c", _guests[0], Vector3.ZERO, 0.0)
	var now: float = NetManager.session_time()
	Story.change({
		&"cue.peg_falls": StoryCue.FIRED, &"cue.stone": StoryCue.FIRED, &"cue.stone.at": now,
	})


func _put_on(lid_id: StringName, vent_id: StringName, step: StringName) -> void:
	Story.change({&"step": step})
	for id: String in ["take." + lid_id, "set." + vent_id]:
		_level().get_holdable(StringName(id)).completed.emit([1] as PackedInt32Array)


func _level() -> StoryLevel:
	return get_node("Main/Sandbox/StoryLevelLoader").get_level() as StoryLevel


func _log(event: String) -> void:
	var level: StoryLevel = _level()
	if level == null:
		print("SMOKE label=%s event=%s t=%.2f level=false end" % [_label, event, _now()])
		return
	var ground: CSGBox3D = get_node("Main/Sandbox/Ground")
	var spots: PackedVector4Array = ground.material_override.get_shader_parameter(&"hot_spots")
	var light: OmniLight3D = get_node("Main/Sandbox/Scenery/Vent2/Light")
	var peg: StandingMan = level.get_place(&"peg") as StandingMan
	var head: Node3D = peg.drone.get_figure().get_node("Head")
	print((
		"SMOKE label=%s event=%s t=%.2f level=true light=%.2f heat=%.2f lids=%s peg=%s head=%.1f,%.1f,%.1f"
		+ " hum=%.0f clang=%d choke=%d falls=%d stone=%d end"
	) % [
		_label, event, _now(), light.light_energy, spots[PATCH_TWO].w, _describe_lids(level),
		peg.is_standing(), head.global_position.x, head.global_position.y, head.global_position.z,
		peg.drone.get_hum().pitch_semitones,
		_heard.get(LISTENED_FOR[0], 0), _heard.get(LISTENED_FOR[1], 0),
		_heard.get(LISTENED_FOR[2], 0), _heard.get(LISTENED_FOR[3], 0),
	])


## Where each is, canonical m; "carried" for one in someone's hands.
func _describe_lids(level: StoryLevel) -> String:
	var texts: PackedStringArray = []
	for lid: Lid in level.get_node("Lids").get_children():
		var at: Vector3 = WorldOrigin.to_world(lid.global_position)
		texts.append("%.0f,%.0f" % [at.x, at.z] if lid.visible else "carried")
	return ";".join(texts)
