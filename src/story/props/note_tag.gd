class_name NoteTag
extends Node3D
## What hangs on the Standing Man at the end of the drag marks: a brass tag
## with nothing on it that anyone can read yet, ticking against him as it
## swings, and a note. The note can be read (E) as often as one likes. The
## first time is the crew's (`note.tag` = read), and in the step that leads
## to it the story prints it for everybody. Any other time it is printed for
## the reader alone, on their own peer, and nobody else hears of it.

const KEY: StringName = &"note.tag"
const READ: StringName = &"read"
const UNREAD: StringName = &"unread"
const HOLD: StringName = &"read.tag"
## The step in which the story prints it.
const TELLING_STEP: StringName = &"marks"
## What it says, as the printer has it, in order.
const LINES: Array[StringName] = [&"note_walking", &"note_seven"]

@export var read_seconds: float = 1.0
## Between its two lines, printed for one reader, s.
@export var line_gap: float = 5.0
## So long the story has to print it itself before the reader gets it alone,
## s: whoever reads it before its time may have brought its time about.
@export var story_first: float = 1.5
@export var paper_sound: SoundSet
## Who it hangs on; it goes over with him.
@export var marker: FieldMarker

@export_group("Brass tag")
## How it swings in the draught: how far, degrees, and how long one swing
## there and back takes, s (a tag on 9 cm of wire).
@export var swing_degrees: float = 7.0
@export var swing_seconds: float = 0.6
## A gust comes about so often, s, and it knocks against him in it.
@export var gust_seconds: float = 5.5
@export var tick_sound: SoundSet
@export_range(0.0, 1.0) var tick_loudness: float = 0.12

var _age: float = 0.0
var _tag_side: float = 0.0
## Goes up with every reading, so that a new one takes the place of an old.
var _readings: int = 0

@onready var _hold: Holdable = $ReadHold
@onready var _looks: Node3D = $Looks
@onready var _tag: Node3D = $Looks/Tag


func _ready() -> void:
	_hold.id = HOLD
	_hold.prompt = "Read the note"
	_hold.seconds = read_seconds
	_hold.is_open_to = func(_peer_id: int) -> bool: return Story.state.flag(KEY) != &""
	_hold.completed.connect(_on_read)
	if marker != null:
		_hang_on(marker.drone.get_figure())


func _process(delta: float) -> void:
	_age += delta
	var gust: float = maxf(sin(TAU * _age / gust_seconds), 0.0) ** 2
	var swing: float = sin(TAU * _age / swing_seconds) * lerpf(0.12, 1.0, gust)
	_tag.rotation.z = deg_to_rad(swing_degrees) * swing
	# It knocks at the end of a wide swing.
	var side: float = signf(swing) if absf(swing) > 0.8 else 0.0
	if side != 0.0 and side != _tag_side:
		Sounds.make(
			tick_sound, WorldOrigin.to_world(_tag.global_position), tick_loudness * gust, 0,
			"the tag's tick",
		)
	if side != 0.0 or absf(swing) < 0.2:
		_tag_side = side


func _hang_on(figure: Node3D) -> void:
	_looks.owner = null
	remove_child(_looks)
	figure.add_child(_looks)


func _on_read(peer_ids: PackedInt32Array) -> void:
	Sounds.make(paper_sound, WorldOrigin.to_world(_hold.global_position), 1.0, 0, "the note")
	var was_told: bool = (
		Story.state.flag(KEY) == UNREAD and Story.state.flag(StoryState.STEP) == TELLING_STEP
	)
	if Story.is_host() and Story.state.flag(KEY) == UNREAD:
		Story.change({KEY: READ})
	if not was_told and peer_ids.has(NetManager.local_player_id()):
		_print_alone()


## On the reader's own strip, unless the story is printing it there itself.
func _print_alone() -> void:
	_readings += 1
	var reading: int = _readings
	var said_before: int = Story.lines_played.size()
	await get_tree().create_timer(story_first).timeout
	for index: int in LINES.size():
		if not is_inside_tree() or reading != _readings:
			return
		if Story.lines_played.slice(said_before).has(LINES[index]):
			return
		EventBus.story_line_started.emit(LINES[index], NetManager.session_time())
		if index + 1 < LINES.size():
			await get_tree().create_timer(line_gap).timeout
