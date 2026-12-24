class_name NoteTag
extends Node3D
## What hangs on the Standing Man at the end of the drag marks: a brass tag
## with nothing on it that anyone can read yet, ticking against him as it
## swings, and a note. The note can be read (E) as often as one likes. The
## first time is the crew's (`note.tag` = read), and as soon as the marks have
## led the crew here the story prints it for everybody, with what Pask makes of
## it. In that step it cannot be read: the printer is busy with it.
##
## Before the crew follows the marks to it, and after the story has printed it,
## it is printed for the reader alone, on their own peer, and nobody else hears
## of it. Read in the step of the marks it is left to the story, whose lines
## for it come next (LEADING_STEP). A reader's own copy never takes the
## place of a line of the story's: it waits until the strip has been empty for
## a while, and is given up when the story goes on speaking in the middle of it
## or prints the note itself.

const KEY: StringName = &"note.tag"
const READ: StringName = &"read"
const UNREAD: StringName = &"unread"
const HOLD: StringName = &"read.tag"
## The step in which the story prints it.
const TELLING_STEP: StringName = &"note"
## The step that leads to it, and is over as soon as it is read.
const LEADING_STEP: StringName = &"marks"
## What it says, as the printer has it, in order.
const LINES: Array[StringName] = [&"note_walking", &"note_seven"]
const NOTHING: int = -1

@export var read_seconds: float = 1.0
## Between its two lines, printed for one reader, s.
@export var line_gap: float = 5.0
## So long the story has to print it itself, or to go on with what it is
## saying, before the reader gets it alone, s: whoever reads it may have brought
## its time about.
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
## Which of LINES the reader gets next, or NOTHING, and when, session s.
var _next_line: int = NOTHING
var _due_at: float = 0.0
## When the strip is empty again, session s.
var _free_at: float = -INF
var _is_printing: bool = false

@onready var _hold: Holdable = $ReadHold
@onready var _looks: Node3D = $Looks
@onready var _tag: Node3D = $Looks/Tag


func _ready() -> void:
	_hold.id = HOLD
	_hold.prompt = "Read the note"
	_hold.seconds = read_seconds
	_hold.is_open_to = func(_peer_id: int) -> bool:
		return Story.state.flag(KEY) != &"" and Story.state.flag(StoryState.STEP) != TELLING_STEP
	_hold.completed.connect(_on_read)
	HoldSound.put_on(_hold, paper_sound, "the note")
	EventBus.story_line_started.connect(_on_story_line_started)
	if marker != null:
		_hang_on(marker.drone.get_figure())


func _process(delta: float) -> void:
	if _next_line == 0 and _is_left_to_the_story():
		_next_line = NOTHING
	if _next_line != NOTHING and NetManager.session_time() >= _due_at:
		_print_alone()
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
	if Story.is_host() and Story.state.flag(KEY) == UNREAD:
		Story.change({KEY: READ})
	# Read again while it is still coming, it comes once.
	if _next_line == NOTHING and not _is_left_to_the_story() and peer_ids.has(NetManager.local_player_id()):
		_next_line = 0
		_due_at = maxf(NetManager.session_time(), _free_at) + story_first


func _is_left_to_the_story() -> bool:
	return Story.state.flag(StoryState.STEP) in [LEADING_STEP, TELLING_STEP]


## The next line on the reader's own strip.
func _print_alone() -> void:
	var line: StringName = LINES[_next_line]
	_next_line += 1
	_due_at += line_gap
	if _next_line == LINES.size():
		_next_line = NOTHING
	_is_printing = true
	EventBus.story_line_started.emit(line, NetManager.session_time())
	_is_printing = false


## Something is on the strip now. If it is the story's own, nothing the reader
## has asked for may push it off.
func _on_story_line_started(line_id: StringName, starts_at: float) -> void:
	var chapter: ChapterData = ChapterData.named(Story.state.flag(StoryState.CHAPTER))
	var line: StoryLine = chapter.get_line(line_id) if chapter != null else null
	if line == null:
		return
	_free_at = maxf(_free_at, starts_at + line.hold_seconds)
	if _is_printing:
		return
	if _next_line > 0 or LINES.has(line_id):
		_next_line = NOTHING
	elif _next_line == 0:
		_due_at = maxf(_due_at, _free_at + story_first)
