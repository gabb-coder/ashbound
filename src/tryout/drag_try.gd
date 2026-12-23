class_name DragTry
extends Node3D
## The drag try-out: one minute from the third chapter, to be judged on
## feel. A flat field at dusk, one player in a padded coat, one fetcher and
## one Standing Man; solo, no story. See docs/story/story_plan.md. Rough, and
## made to be deleted: nothing outside src/tryout uses it, except by path.
##
## Frame budget: as the level, 16.7 ms at 1080p on a mid-range desktop GPU.
## It draws far less than the level does. Not measured on one.

const PLAYER: String = "res://src/player/player.tscn"
const STANDING_MAN: String = "res://src/enemies/target_dummy.tscn"
const HUD: String = "res://src/ui/hud.tscn"
## Parts of the HUD that say nothing here.
const UNUSED_HUD: Array[NodePath] = [^"Root/Compass", ^"Root/SquadList", ^"Root/KillFeed"]
const HINT_WATCH: String = "Something is out there. Listen."
const HINT_STILL: String = "Stand still. Lower your weapon. Let it come."
const HINT_AWAY: String = "Walk away from the lamp, out into the dark."
const HINT_WARY: String = "You scared it off. Stand still and it will come back."
const HINT_FAR: String = "You are too far out. Go back to the lamp."
const HINT_UP: String = "Move to get up"
## Still this long with it near, and the help goes away; it is working.
const HINT_ENOUGH: float = 0.4
const MOVE_ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"jump"
]

@export var settings: HaulSettings
@export var sounds: HaulSounds
## Where you start, looking away from the lamp, which stands at the middle.
@export var start_at: Vector3 = Vector3(0.0, 0.0, 30.0)

var hauler: Hauler
var rider: HauledPlayer
var player: Player
var monster: Monster
var groove: DragGroove

var _over_for: float = 0.0
var _is_over: bool = false

@onready var card: DragTryCard = $Card
@onready var _field: DuskField = $Field
@onready var _hud: CanvasLayer = $HUD


func _ready() -> void:
	for path: NodePath in UNUSED_HUD:
		(_hud.get_node(path) as CanvasItem).modulate.a = 0.0
	var lamp: Node3D = (load(STANDING_MAN) as PackedScene).instantiate()
	# It faces where you will be lying.
	lamp.rotation.y = PI
	add_child(lamp)
	# Nobody's target here.
	(lamp.find_child("HealthBar", true, false) as VisualInstance3D).layers = 0
	groove = DragGroove.new()
	add_child(groove)
	player = (load(PLAYER) as PackedScene).instantiate()
	player.name = str(NetManager.HOST_PEER_ID)
	player.set_multiplayer_authority(NetManager.HOST_PEER_ID)
	player.position = start_at
	player.rotation.y = PI
	add_child(player)
	player.place(WorldOrigin.to_world(start_at))
	rider = HauledPlayer.new(player, settings)
	add_child(rider)
	add_child(CoatedLegs.new(rider))
	_add_hauler()
	card.chosen.connect(_on_chosen)
	if OS.has_feature("web"):
		var pointer: BrowserPointer = BrowserPointer.new()
		pointer.mouse_lost.connect(_pause)
		add_child(pointer)
	card.show_card(DragTryCard.Card.START)


func _exit_tree() -> void:
	GameState.menu_open = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not card.card == DragTryCard.Card.START:
		if card.card == DragTryCard.Card.NONE:
			_pause()
		elif card.card == DragTryCard.Card.PAUSE and not OS.has_feature("web"):
			card.show_card(DragTryCard.Card.NONE)
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not hauler.is_awake:
		return
	var haul: Haul = hauler.haul()
	if hauler.phase == Hauler.Phase.HAULING and haul != null and haul.has_grip:
		groove.trail(rider.body.feet, haul.pull.speed)
	else:
		groove.stop()
	_hud.visible = rider.is_free()
	card.hint(_help())
	_step_ending(delta)


func _add_hauler() -> void:
	monster = HaulerBody.make(settings, sounds.grip, sounds.sigh)
	monster.position = start_at + Vector3(4.0, 0.0, settings.first_seen)
	add_child(monster)
	HaulerFace.put_on(monster.get_node(^"Figure") as MonsterFigure)
	monster.motor.facing = 0.0
	hauler = Hauler.new(
		monster, player, rider, settings, sounds, Vector3.ZERO, _field.vent_at
	)
	add_child(hauler)


## What to say under the crosshair.
func _help() -> String:
	if hauler.phase == Hauler.Phase.SEATED:
		var is_time: bool = hauler.seated_for() > settings.look_back_after
		return HINT_UP if is_time and rider.mode == HauledPlayer.Mode.LYING else ""
	if not rider.is_free():
		return ""
	if _from_the_lamp() > settings.far_out:
		return HINT_FAR
	match hauler.phase:
		Hauler.Phase.WATCHING:
			return HINT_WATCH if hauler.phase_seconds < settings.watch_seconds else ""
		Hauler.Phase.CIRCLING:
			if hauler.is_by_the_lamp():
				return HINT_AWAY
			if hauler.is_wary():
				return HINT_WARY
			return HINT_STILL if hauler.stillness.held_for < HINT_ENOUGH else ""
	return ""


func _step_ending(delta: float) -> void:
	if _is_over:
		return
	match hauler.phase:
		Hauler.Phase.SEATED:
			if rider.mode == HauledPlayer.Mode.LYING and hauler.seated_for() > 0.0 and _wants_up():
				rider.rise()
			if hauler.seated_for() > settings.end_after:
				_end(DragTryCard.Card.END)
		Hauler.Phase.DEAD, Hauler.Phase.LEAVING:
			_over_for += delta
			if _over_for > settings.shot_card_after:
				var after: bool = hauler.has_brought_you()
				_end(DragTryCard.Card.SHOT_AFTER if after else DragTryCard.Card.SHOT)
	if not _is_over and rider.is_free() and _from_the_lamp() > settings.too_far_out:
		hauler.leave()
		_end(DragTryCard.Card.TOO_FAR)


## How far off the lamp you are, m; it stands at the middle.
func _from_the_lamp() -> float:
	return Vector2(player.global_position.x, player.global_position.z).length()


func _wants_up() -> bool:
	if GameState.menu_open:
		return false
	return MOVE_ACTIONS.any(func(action: StringName) -> bool: return Input.is_action_pressed(action))


func _end(which: DragTryCard.Card) -> void:
	_is_over = true
	card.show_card(which)


func _pause() -> void:
	if card.card == DragTryCard.Card.NONE:
		card.show_card(DragTryCard.Card.PAUSE)


func _on_chosen(choice: DragTryCard.Choice) -> void:
	match choice:
		DragTryCard.Choice.START:
			card.show_card(DragTryCard.Card.NONE)
			hauler.is_awake = true
		DragTryCard.Choice.CARRY_ON:
			card.show_card(DragTryCard.Card.NONE)
		DragTryCard.Choice.AGAIN:
			TryOut.enter(get_tree())
		DragTryCard.Choice.LEAVE:
			TryOut.leave(get_tree())
