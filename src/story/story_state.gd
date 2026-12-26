class_name StoryState
extends RefCounted
## How far a story has got: names and what each stands at, and nothing about
## who is playing or where anyone is. Pure data, the same on every peer, and
## what a guest is sent on joining. Only the host changes it, through
## /root/Story.
##
## Every key is flat. Known ones: `chapter`, `step`, `checkpoint`;
## `vent.<id>` (LID_*) and `vent.<id>.packed` (0 to 1); `peg` and, in the
## fields, `man.<name>` (up, down), with `man.<name>.packed` for how far one
## has been raised (0 to 1); `note.tag` (unread, read); `coat` (unseen, seen);
## `tin` (silent, rung); `fetcher.<1..20>` (unmet, met, home, killed); the
## counts `knocked.<name>` and `crew.fallen`; and moments on the session clock,
## which end in `.at`. Others may be added freely.

## Raised when the story changes so that an older copy of its state, or a
## peer with an older build, can no longer go on with it.
const CONTENT_VERSION: int = 3

const CHAPTER: StringName = &"chapter"
const STEP: StringName = &"step"
const CHECKPOINT: StringName = &"checkpoint"

## What `vent.<id>` is: nothing on it, a lid on it still to be packed, done.
const LID_OPEN: StringName = &"open"
const LID_SET: StringName = &"set"
const LID_LIDDED: StringName = &"lidded"

## The step each chapter begins with, so that players start in its place.
const FIRST_STEPS: Dictionary[StringName, StringName] = {
	&"ch1": &"walk_in", &"ch2": &"walk_out",
}
const FETCHER_COUNT: int = 20

## Bounds on what is taken in from outside (a message, later a save).
const MAX_KEYS: int = 512
const MAX_NAME_LENGTH: int = 64
const MAX_TEXT_LENGTH: int = 1024
const MAX_COUNT: int = 1_000_000

const MOMENT_ENDING: String = ".at"
const SHARE_ENDING: String = ".packed"
## What each kind of key that holds a name may stand at, by how it starts.
const ALLOWED_NAMES: Dictionary[String, Array] = {
	"vent": [LID_OPEN, LID_SET, LID_LIDDED],
	"fetcher": [&"unmet", &"met", &"home", &"killed"],
	"peg": [&"up", &"down"],
	"man": [&"up", &"down"],
	"note": [&"unread", &"read"],
	"coat": [&"unseen", &"seen"],
	"tin": [&"silent", &"rung"],
}
const COUNT_STARTS: Array[String] = ["knocked", "crew"]

var content_version: int = CONTENT_VERSION
## Goes up by one with every change the host makes, so that a guest sees
## when it has missed one.
var revision: int = 0
var values: Dictionary[StringName, Variant] = {}


## The story at the start of `chapter`, one of FIRST_STEPS.
static func new_story(chapter: StringName) -> StoryState:
	if not FIRST_STEPS.has(chapter):
		push_warning("StoryState.FIRST_STEPS has no first step for chapter %s" % chapter)
	var story: StoryState = StoryState.new()
	story.values = {
		CHAPTER: chapter,
		STEP: FIRST_STEPS.get(chapter, &""),
		CHECKPOINT: &"",
		&"vent.two": LID_OPEN,
		&"vent.five": LID_OPEN,
		&"vent.six": LID_OPEN,
		&"vent.two.packed": 0.0,
		&"vent.five.packed": 0.0,
		&"vent.six.packed": 0.0,
		&"peg": &"up",
		&"knocked.corrie": 0,
		&"knocked.tam": 0,
		&"knocked.peg": 0,
		&"crew.fallen": 0,
	}
	for number: int in range(1, FETCHER_COUNT + 1):
		story.values[StringName("fetcher.%d" % number)] = &"unmet"
	return story


## The state `data` (from to_dictionary) describes, or null when it is not
## one: anything missing, of the wrong type, too large or not a number.
static func from_dictionary(data: Dictionary) -> StoryState:
	var version: Variant = data.get("content_version")
	var at_revision: Variant = data.get("revision")
	var held: Variant = data.get("values")
	if not version is int or not at_revision is int or not held is Dictionary:
		return null
	if version < 0 or at_revision < 0 or not is_sound(held):
		return null
	var story: StoryState = StoryState.new()
	story.content_version = version
	story.revision = at_revision
	story.apply(held)
	return story


func to_dictionary() -> Dictionary:
	return {
		"content_version": content_version,
		"revision": revision,
		"values": values.duplicate(),
	}


func copy() -> StoryState:
	return from_dictionary(to_dictionary())


func get_value(key: StringName, default: Variant = null) -> Variant:
	return values.get(key, default)


## The name `key` stands at, &"" for none.
func flag(key: StringName) -> StringName:
	var value: Variant = values.get(key)
	return StringName(value) if value is StringName or value is String else &""


## The number `key` has reached, 0 for none.
func count(key: StringName) -> int:
	var value: Variant = values.get(key)
	return value if value is int else 0


## Those of `changes` that differ from what is so now.
func differing(changes: Dictionary) -> Dictionary[StringName, Variant]:
	var differ: Dictionary[StringName, Variant] = {}
	for key: Variant in changes:
		var name: StringName = StringName(key)
		if not values.has(name) or not is_same(values[name], changes[key]):
			differ[name] = changes[key]
	return differ


## Takes `changes`, which must be sound (is_sound). The revision is the
## caller's to raise.
func apply(changes: Dictionary) -> void:
	for key: Variant in changes:
		values[StringName(key)] = changes[key]


## Drops every moment: they mean nothing on another clock.
func forget_moments() -> void:
	for key: StringName in values.keys():
		if String(key).ends_with(MOMENT_ENDING):
			values.erase(key)


## Takes a lid that was still being packed off its vent, as whoever has to
## start afresh finds it. How far it was packed stays.
func lift_unfinished_lids() -> void:
	for key: StringName in values:
		if String(key).begins_with("vent.") and flag(key) == LID_SET:
			values[key] = LID_OPEN


## Whether every entry of `changes` is a name of its own with a value it may
## have.
static func is_sound(changes: Dictionary) -> bool:
	if changes.size() > MAX_KEYS:
		return false
	for key: Variant in changes:
		if not _is_name(key) or not _is_value_of(String(key), changes[key]):
			return false
	return true


static func _is_name(key: Variant) -> bool:
	var length: int = String(key).length() if key is StringName or key is String else 0
	return length > 0 and length <= MAX_NAME_LENGTH


static func _is_value_of(key: String, value: Variant) -> bool:
	if key.ends_with(MOMENT_ENDING):
		return value is float and is_finite(value)
	if key.ends_with(SHARE_ENDING):
		return value is float and value >= 0.0 and value <= 1.0
	var parts: PackedStringArray = key.split(".")
	if parts.size() == 2 and COUNT_STARTS.has(parts[0]):
		return value is int and value >= 0 and value <= MAX_COUNT
	if parts.size() <= 2 and ALLOWED_NAMES.has(parts[0]):
		return value is StringName and ALLOWED_NAMES[parts[0]].has(value)
	if [CHAPTER, STEP, CHECKPOINT].has(StringName(key)):
		return value is StringName and value.length() <= MAX_NAME_LENGTH
	return _is_plain(value)


static func _is_plain(value: Variant) -> bool:
	match typeof(value):
		TYPE_BOOL, TYPE_INT:
			return true
		TYPE_FLOAT:
			return is_finite(value)
		TYPE_VECTOR3:
			return (value as Vector3).is_finite()
		TYPE_STRING, TYPE_STRING_NAME:
			return String(value).length() <= MAX_TEXT_LENGTH
	return false
