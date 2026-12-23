class_name DragTryCard
extends CanvasLayer
## The try-out's cards: what to do, a pause, and how it ended; and the one
## line of help under the crosshair while it runs. While a card is up the
## mouse is free and the game takes no input.

signal chosen(choice: Choice)

enum Choice { START, CARRY_ON, AGAIN, LEAVE }
enum Card { NONE, START, PAUSE, END, SHOT, SHOT_AFTER, TOO_FAR }

const TITLES: Dictionary[Card, String] = {
	Card.START: "STAND STILL",
	Card.PAUSE: "PAUSED",
	Card.END: "THAT WAS IT",
	Card.SHOT: "YOU SHOT IT",
	Card.SHOT_AFTER: "YOU SHOT IT",
	Card.TOO_FAR: "IT LET YOU GO",
}
const TEXTS: Dictionary[Card, String] = {
	Card.START: (
		"This is a rough try-out of one minute from later in the story.\n\n"
		+ "You are alone on the ash at dusk, in a thick padded coat. "
		+ "Something will come out of the haze.\n\n"
		+ "Let it. Stand still for three seconds: do not walk, aim or shoot. "
		+ "You may look around. The coat keeps you from being hurt.\n\n"
		+ "If you run or shoot, it breaks off, circles and tries again.\n\n"
		+ "It is best with sound, and headphones."
	),
	Card.PAUSE: "It is still out there: the world does not stop while this is open.",
	Card.END: (
		"It took you by the coat and brought you to the light, and told the others where "
		+ "you are.\n\n"
		+ "One question: was that a good minute? "
		+ "Did it frighten you, and did that turn into something else on the way?\n\n"
		+ "If you never ran or shot, try that too."
	),
	Card.SHOT: (
		"It came for you and you shot it, so there is nobody to take you to the light.\n\n"
		+ "Try again, and this time let it come: stand still, do not aim, do not shoot."
	),
	Card.SHOT_AFTER: (
		"It had brought you to the light and told the others where you are. "
		+ "Then you shot it, and it left.\n\n"
		+ "One question: did you mean to? Was it still something to be afraid of?"
	),
	Card.TOO_FAR: (
		"You ran until the lamp was out of sight, and it does not follow that far.\n\n"
		+ "Try again, and this time let it come: stand still, do not aim, do not shoot."
	),
}
const FADE_SECONDS: float = 0.45
const HINT_FADE_RATE: float = 4.0

var card: Card = Card.NONE
var _fade: Tween
var _hint: String = ""

@onready var _shade: ColorRect = %Shade
@onready var _panel: Control = %Panel
@onready var _title: Label = %Title
@onready var _text: Label = %Text
@onready var _first: Button = %First
@onready var _again: Button = %Again
@onready var _leave: Button = %Leave
@onready var _hint_label: Label = %Hint


func _ready() -> void:
	_first.pressed.connect(_on_first_pressed)
	_again.pressed.connect(func() -> void: chosen.emit(Choice.AGAIN))
	_leave.pressed.connect(func() -> void: chosen.emit(Choice.LEAVE))
	_hint_label.modulate.a = 0.0


func _process(delta: float) -> void:
	var wanted: float = 1.0 if _hint == _hint_label.text and _hint != "" and card == Card.NONE else 0.0
	var alpha: float = _hint_label.modulate.a
	alpha = lerpf(alpha, wanted, 1.0 - exp(-HINT_FADE_RATE * delta))
	_hint_label.modulate.a = alpha
	# A new line waits for the old one to have gone.
	if _hint != _hint_label.text and alpha < 0.05:
		_hint_label.text = _hint


func show_card(which: Card) -> void:
	card = which
	GameState.menu_open = which != Card.NONE
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_parallel()
	_fade.tween_property(_shade, ^"color:a", 0.0 if which == Card.NONE else 0.62, FADE_SECONDS)
	_fade.tween_property(_panel, ^"modulate:a", 0.0 if which == Card.NONE else 1.0, FADE_SECONDS)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	if which == Card.NONE:
		_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.chain().tween_property(_panel, ^"visible", false, 0.0)
		return
	_panel.visible = true
	_title.text = TITLES[which]
	_text.text = TEXTS[which]
	_first.visible = which == Card.START or which == Card.PAUSE
	_first.text = "START" if which == Card.START else "CARRY ON"
	_again.visible = which != Card.START
	(_first if _first.visible else _again).grab_focus()


## The line of help; empty for none.
func hint(text: String) -> void:
	_hint = text


func _on_first_pressed() -> void:
	chosen.emit(Choice.START if card == Card.START else Choice.CARRY_ON)
