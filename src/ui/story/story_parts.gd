class_name StoryParts
extends Control
## Everything the story shows on the screen: the printer strip, the order of
## the moment, what E would do, and the cards. Each part listens for itself; this only sees to
## it that two cards never come at once.

@export var printer: PrinterStrip
@export var objective: ObjectiveLine
@export var title_card: TitleCard
@export var opening_card: OpeningCard
@export var end_card: EndCard
@export var host_left_card: HostLeftCard


func _ready() -> void:
	printer.opening_card = opening_card
	printer.host_left_card = host_left_card
	opening_card.begin()
	if Story.host_left_card:
		Story.host_left_card = false
		host_left_card.over.connect(end_card.begin, CONNECT_ONE_SHOT)
		host_left_card.play()
	else:
		# Later: the menu of a scene being put in place may be about to open.
		end_card.begin.call_deferred()
