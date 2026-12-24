class_name EndChoices
extends VBoxContainer
## Where to go from a chapter's end: on to the next one, which only the host
## can say, for everyone; to the menu; or nowhere yet. A guest is told who
## it is waiting for. Which of them there are is StoryChapters' to say.

enum Choice { GO_ON, TO_MENU, STAY }

const GO_ON_FORMAT: String = "GO ON TO %s"
const WAIT_FORMAT: String = "The host decides when to go on to %s."

@onready var _go_on: Button = %GoOn
@onready var _to_menu: Button = %ToMenu
@onready var _stay: Button = %Stay
@onready var _wait: Label = %Wait


## Fits them to who this peer is and what comes after `over`, the chapter
## that has ended.
func fit(over: ChapterData) -> void:
	var may_take_everyone: bool = StoryChapters.next_chapter() != &""
	var next: ChapterData = ChapterData.named(over.next) if over.next != &"" else null
	_go_on.visible = may_take_everyone
	_wait.visible = next != null and not may_take_everyone
	if next != null:
		_go_on.text = GO_ON_FORMAT % next.title.to_upper()
		_wait.text = WAIT_FORMAT % next.title


## Marks the first one there is.
func mark_first() -> void:
	(_go_on if _go_on.visible else _to_menu).grab_focus()


## The one that is marked; the menu when none is.
func marked() -> Choice:
	var owner_of_focus: Control = get_viewport().gui_get_focus_owner()
	if owner_of_focus == _go_on and _go_on.visible:
		return Choice.GO_ON
	return Choice.STAY if owner_of_focus == _stay else Choice.TO_MENU


func button_of(choice: Choice) -> Button:
	match choice:
		Choice.GO_ON:
			return _go_on
		Choice.STAY:
			return _stay
	return _to_menu
