extends Node
## Plays the drag try-out by itself while the engine's movie writer films it
## and records its sound: no player, no graphics card and no speakers needed.
## drag_try_film.sh runs it and cuts the film into a strip to look at.
##
##   --act=let    stands still and is hauled (the default)
##   --act=run    runs as it comes close, then stands still
##   --act=shoot  fires past it as it comes close, then stands still
##   --act=tear   tears loose half-way, then stands still
##   --act=kill   shoots at it until it leaves or falls
##   --side       films from beside the two instead of through your eyes
##   --look       looks round while being hauled: at the animal, at the lamp
##
##   --stills=FOLDER  only draws the frames it keeps, as pictures: many times
##                quicker without a graphics card
##   --warm=2     how many frames are drawn for each: dust needs 30 or so
##   --every=1.0  seconds between pictures, and
##   --from=, --to=  the part of the film they are of
##
## Prints when everything happened, in seconds of film.

const TRY: PackedScene = preload("res://src/tryout/drag_try.tscn")
const CARD_SECONDS: float = 2.0
const END_CARD_SECONDS: float = 2.5
const MOST_SECONDS: float = 110.0
const FILM_FPS: float = 30.0
const RUN_SECONDS: float = 1.6
const SIDE_VIEW: Vector3 = Vector3(-4.2, 1.5, 1.2)
const LOOK_RATE: float = 2.2

var _try: DragTry
var _seconds: float = 0.0
var _act: String = "let"
var _side: bool = false
var _looks: bool = false
var _camera: Camera3D
var _started: bool = false
var _acted_at: float = -1.0
var _ended_at: float = -1.0
var _last: String = ""
var _stills: String = ""
var _every: float = 1.0
var _warm: float = 2.0
var _from: float = 0.0
var _to: float = INF
var _next_still: float = 0.0


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--act="):
			_act = argument.trim_prefix("--act=")
		_side = _side or argument == "--side"
		_looks = _looks or argument == "--look"
		for option: StringName in [&"every", &"from", &"to", &"warm", &"stills"]:
			var flag: String = "--%s=" % option
			if argument.begins_with(flag):
				var value: Variant = argument.trim_prefix(flag)
				set("_" + option, value if option == &"stills" else float(value))
	if _stills != "":
		_next_still = _from
		RenderingServer.frame_post_draw.connect(_keep_still)
		RenderingServer.render_loop_enabled = false
	process_physics_priority = -100
	process_priority = 100
	_keep_time()
	_try = TRY.instantiate()
	add_child(_try)
	_camera = Camera3D.new()
	_camera.fov = 50.0
	add_child(_camera)


## The film runs slower than life on a machine without a graphics card, so
## the session clock is set by the film's own.
func _keep_time() -> void:
	var now: float = NetManager.local_time()
	NetManager.clock.reset()
	NetManager.clock.add_answer(now, _seconds, now)


func _physics_process(delta: float) -> void:
	_seconds += delta
	_keep_time()
	_note()
	if not _started and _seconds > CARD_SECONDS:
		_started = true
		_try.card.chosen.emit(DragTryCard.Choice.START)
	_play()
	if _looks and _try.hauler.phase == Hauler.Phase.HAULING:
		_look_about(delta)
	var ended: bool = _try.card.card in [DragTryCard.Card.END, DragTryCard.Card.SHOT]
	if ended and _ended_at < 0.0:
		_ended_at = _seconds
	if (ended and _seconds > _ended_at + END_CARD_SECONDS) or _seconds > MOST_SECONDS:
		set_physics_process(false)
		print("film: over at %.2f" % _seconds)
		_try.queue_free()
		await get_tree().create_timer(0.25).timeout
		get_tree().quit()


## Draws this frame only if it, or one just after it, is one to keep.
func _process(_delta: float) -> void:
	if _stills != "":
		var early: float = _next_still - _seconds
		RenderingServer.render_loop_enabled = early < _warm / FILM_FPS and _seconds <= _to
	if not _side or not is_instance_valid(_try) or not _started:
		return
	var at: Vector3 = _try.player.global_position
	if not _try.rider.is_free():
		at = _try.rider.drawn()[1]
	_camera.global_position = at + SIDE_VIEW
	_camera.look_at(at + Vector3.UP * 0.4)
	_camera.make_current()


func _keep_still() -> void:
	if _seconds < _next_still or not RenderingServer.render_loop_enabled:
		return
	var picture: Image = get_viewport().get_texture().get_image()
	picture.save_jpg("%s/still_%06.2f.jpg" % [_stills, _seconds], 0.9)
	_next_still += _every


func _play() -> void:
	var hauler: Hauler = _try.hauler
	var close: bool = (
		hauler.phase == Hauler.Phase.CLOSING and _way_to_it().length() < 5.0
	)
	match _act:
		"run":
			if close and _acted_at < 0.0:
				_act_now()
				Input.action_press(&"sprint")
				Input.action_press(&"move_forward")
			elif _acted_at > 0.0 and _seconds > _acted_at + RUN_SECONDS:
				Input.action_release(&"sprint")
				Input.action_release(&"move_forward")
		"shoot":
			if close and _acted_at < 0.0:
				_act_now()
				_try.player.apply_look(Vector2(0.4, 0.0))
				Input.action_press(&"fire")
			elif _acted_at > 0.0 and _seconds > _acted_at + 0.1:
				Input.action_release(&"fire")
		"tear":
			var haul: Haul = hauler.haul()
			if _acted_at < 0.0 and haul != null and haul.has_grip and haul.pull.covered > 9.0:
				_act_now()
				Input.action_press(&"jump")
			elif _acted_at > 0.0 and _seconds > _acted_at + 0.1:
				Input.action_release(&"jump")
		"kill":
			if hauler.phase == Hauler.Phase.CLOSING or _acted_at > 0.0:
				_act_now()
				_aim_at_it()
				if fmod(_seconds, 0.2) < 0.1:
					Input.action_press(&"fire")
				else:
					Input.action_release(&"fire")


func _act_now() -> void:
	_acted_at = _seconds


func _way_to_it() -> Vector3:
	return _try.monster.global_position - _try.player.global_position


func _aim_at_it() -> void:
	var way: Vector3 = _way_to_it() + Vector3.UP * (0.8 - 1.62)
	var yaw: float = angle_difference(_try.player.get_yaw(), atan2(-way.x, -way.z))
	var pitch: float = atan2(way.y, Vector2(way.x, way.z).length()) - _try.player.get_pitch()
	_try.player.apply_look(Vector2(-yaw, -pitch))


## Turns the head to the animal, back, and once over the shoulder at the lamp.
func _look_about(delta: float) -> void:
	var haul: Haul = _try.hauler.haul()
	if not haul.has_grip:
		return
	var covered: float = haul.pull.covered
	var wanted: float = 0.0
	if haul.pull.beat == HaulPull.Beat.LOOK or (covered > 5.0 and covered < 12.0):
		wanted = 0.75
	elif covered > 20.0 and covered < 26.0:
		wanted = 2.0
	# It is on your left when it keeps to the right of the way back.
	var aside: float = angle_difference(_try.rider.drawn()[3], _try.player.global_rotation.y)
	var turn: float = clampf(wanted * haul.side() - aside, -LOOK_RATE * delta, LOOK_RATE * delta)
	_try.player.apply_look(Vector2(-turn, 0.0))


func _note() -> void:
	var hauler: Hauler = _try.hauler
	var now: String = Hauler.Phase.find_key(hauler.phase)
	if hauler.phase == Hauler.Phase.HAULING and hauler.haul() != null and hauler.haul().has_grip:
		now += " " + str(HaulPull.Beat.find_key(hauler.haul().pull.beat))
		now += " " + str(HauledPlayer.Mode.find_key(_try.rider.mode))
	now += " card " + str(DragTryCard.Card.find_key(_try.card.card))
	if now == _last:
		return
	_last = now
	print("film: %6.2f %s, it is %.2f m off, %.1f m from the lamp" % [
		_seconds, now, _way_to_it().length(), _try.player.global_position.length()
	])
