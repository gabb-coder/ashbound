class_name StoryLine
extends Resource
## One line on the forearm printer.

@export var id: StringName = &""
## Who sent it, as printed in front of it.
@export var speaker: String = ""
## At most 14 words.
@export var text: String = ""
## How long it stays on the strip, s.
@export var hold_seconds: float = 4.0
## Prints during a fight, and ahead of ordinary lines. For lines about the
## fight itself.
@export var urgent: bool = false
## A recording of it. None yet.
@export var voice: AudioStream
