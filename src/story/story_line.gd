class_name StoryLine
extends Resource
## One line on the forearm printer. How far it has got is kept in the state
## as `line.<id>`, so that a line still waiting when the host leaves is said
## to whoever carries on.

## Called for, and not printed yet.
const WAITING: StringName = &"waiting"
const SAID: StringName = &"said"
const FLAG_PREFIX: String = "line."

@export var id: StringName = &""
## Who sent it, as printed in front of it.
@export var speaker: String = ""
## At most 14 words.
@export var text: String = ""
## How long it stays on the strip, s.
@export var hold_seconds: float = 4.0
## How long nothing ordinary is printed after it, s: for one that is to be
## left alone with.
@export var pause_after: float = 0.0
## Prints during a fight, and ahead of ordinary lines. For lines about the
## fight itself.
@export var urgent: bool = false
## A recording of it. None yet.
@export var voice: AudioStream


## The state's key for how far the line has got.
static func flag_key(line_id: StringName) -> StringName:
	return StringName(FLAG_PREFIX + line_id)


## What the host changes in the state as it has the line printed.
static func said(line_id: StringName) -> Dictionary:
	return {flag_key(line_id): SAID}
