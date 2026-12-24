class_name PrinterStrip
extends Control
## The small printer on the player's forearm: the story's lines, typed out
## one at a time at the foot of the screen, each with a tick for every few
## letters. When a line began, and so how much of it is out, is the host's
## word on the session clock. A line that was over before this peer heard of
## it is not printed.
##
## Nobody can read it behind the menu, or behind the black a chapter opens on,
## which stays longer where the ground is slow to come, or the one that falls as
## the host leaves. It stands still meanwhile, and what comes waits; then everything is printed in turn. Once the
## chapter's end card is up, nothing is made up for any more.

const TICK_SOUND: String = "res://src/audio/sets/printer_tick.tres"

@export_group("Printing")
@export var letters_per_second: float = 34.0
@export var letters_per_tick: int = 3
@export_range(0.0, 1.0) var tick_loudness: float = 0.6

@export_group("Coming and going")
@export var fade_in_seconds: float = 0.18
@export var fade_out_seconds: float = 0.45
## How far below its place the strip comes in from, px.
@export var feed_distance: float = 14.0

@export_group("Plate")
@export var plate_color: Color = UiPalette.SOOT
## How much of the plate's width is solid before it fades away.
@export_range(0.0, 1.0) var plate_solid_share: float = 0.86
@export var accent_color: Color = UiPalette.EMBER
@export var accent_width: float = 4.0
## Under the last row of letters, px.
@export var bottom_margin: float = 12.0
## The print head: a bar after the last letter while more are to come, px.
@export var head_size: Vector2 = Vector2(12.0, 24.0)

## The black a chapter opens on; null where there is none.
var opening_card: OpeningCard
## The dark that falls as the host leaves; null where there is none.
var host_left_card: HostLeftCard

var _line: StoryLine
var _print: LinePrint
## When the line began, s on the session clock.
var _starts_at: float = 0.0
var _letters: int = 0
## Lines that wait their turn on this strip, first come first.
var _held: Array[StoryLine] = []
## How old each of them was when it came, s.
var _held_ages: Array[float] = []
## The strip was stopped, and is behind what the host says until it is empty.
var _is_behind: bool = false
var _tick: SoundSet

@onready var _body: Control = %Body
@onready var _speaker: Label = %Speaker
@onready var _text: Label = %Text


func _ready() -> void:
	if ResourceLoader.exists(TICK_SOUND):
		_tick = load(TICK_SOUND)
	EventBus.story_line_started.connect(_on_story_line_started)
	_body.draw.connect(_draw_plate)
	hide()


func _process(delta: float) -> void:
	if _is_at_the_end():
		_held.clear()
		_held_ages.clear()
	elif _is_covered():
		if _line != null:
			_starts_at += delta
			_is_behind = true
		return
	if _line == null and not _held.is_empty():
		_print_line(_held.pop_front(), _held_ages.pop_front())
	elif _line != null:
		_show_at(NetManager.session_time() - _starts_at)
	_is_behind = _is_behind and (_line != null or not _held.is_empty())


## The line on the strip, or null.
func get_line() -> StoryLine:
	return _line


## As much of it as is out.
func get_printed_text() -> String:
	return _print.text.left(_letters) if _line != null else ""


func _on_story_line_started(line_id: StringName, starts_at: float) -> void:
	var chapter: ChapterData = StoryHud.current_chapter()
	var line: StoryLine = chapter.get_line(line_id) if chapter != null else null
	if line == null:
		push_warning("No line %s to print" % line_id)
		return
	var age: float = NetManager.session_time() - starts_at
	if age >= line.hold_seconds:
		return
	if not _is_at_the_end() and (_is_covered() or _is_behind):
		_is_behind = true
		_held.append(line)
		_held_ages.append(age)
		return
	_print_line(line, age)


func _is_covered() -> bool:
	return (
		GameState.menu_open
		or (opening_card != null and opening_card.visible)
		or (host_left_card != null and host_left_card.is_dark())
	)


func _is_at_the_end() -> bool:
	return Story.state.flag(StoryState.STEP) == EndCard.LAST_STEP


## Starts on `line` as if it had begun `age` seconds ago.
func _print_line(line: StoryLine, age: float) -> void:
	_line = line
	_starts_at = NetManager.session_time() - age
	_print = LinePrint.new(line.text, letters_per_second, letters_per_tick)
	# What came out before this peer heard of it makes no sound now.
	_letters = _print.letters_at(age)
	_speaker.text = line.speaker
	_text.text = line.text
	_fit_plate()
	_show_at(age)


## The plate is as high as the line needs, and stands on the strip's foot.
func _fit_plate() -> void:
	_text.size.y = _text.get_minimum_size().y
	_body.size.y = _text.position.y + _text.size.y + bottom_margin


func _show_at(age: float) -> void:
	var hold: float = _line.hold_seconds - fade_in_seconds
	if CardFade.is_over(age, fade_in_seconds, hold, fade_out_seconds):
		_line = null
		hide()
		return
	visible = age >= 0.0
	_body.modulate.a = CardFade.level(age, fade_in_seconds, hold, fade_out_seconds)
	var fed: float = smoothstep(0.0, fade_in_seconds, age)
	_body.position.y = size.y - _body.size.y + feed_distance * (1.0 - fed)
	var letters: int = _print.letters_at(age)
	if _print.ticks_between(_letters, letters):
		_make_tick()
	_letters = letters
	_text.visible_characters = letters
	_body.queue_redraw()


## In the player's own ears: it is strapped to them, and nobody else hears it.
func _make_tick() -> void:
	var peer_id: int = NetManager.local_player_id()
	Sounds.make(
		_tick, GameState.get_player_position(peer_id), tick_loudness, peer_id, "the printer strip"
	)


func _draw_plate() -> void:
	var full: Rect2 = Rect2(Vector2.ZERO, _body.size)
	var clear: Color = Color(plate_color, 0.0)
	var solid_to: float = full.size.x * plate_solid_share
	_body.draw_rect(Rect2(0.0, 0.0, solid_to, full.size.y), plate_color)
	_body.draw_polygon(
		PackedVector2Array(
			[
				Vector2(solid_to, 0.0),
				Vector2(full.size.x, 0.0),
				full.size,
				Vector2(solid_to, full.size.y),
			]
		),
		PackedColorArray([plate_color, clear, clear, plate_color])
	)
	_body.draw_rect(Rect2(0.0, 0.0, accent_width, full.size.y), accent_color)
	if _line != null and _letters < _print.text.length():
		_draw_head()


func _draw_head() -> void:
	var next: Rect2 = _text.get_character_bounds(_letters)
	var at: Vector2 = _text.position + next.position
	at.y += (next.size.y - head_size.y) * 0.5
	_body.draw_rect(Rect2(at, head_size), accent_color)
