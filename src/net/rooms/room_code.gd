class_name RoomCode
extends RefCounted
## The short code friends pass around to find a room: as typed, read aloud
## or carried in a link.

const LENGTH: int = 6
## No 0, 1, I, L or O, which are easily mistaken for each other.
const ALPHABET: String = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"
## The part of a page's address that carries a code.
const QUERY_KEY: String = "room"
## A code in an invite link, wherever that stands in a text.
const LINK_PATTERN: String = "(?i)[?&]room=([a-z0-9-]+)"
## Something standing by itself in a text that could be a code.
const WORD_PATTERN: String = "(?i)(?<![a-z0-9])[a-z0-9]{3}-?[a-z0-9]{3}(?![a-z0-9])"
const DIGIT_PATTERN: String = "[0-9]"


## `text` as a code would be written: upper case, without the spaces and
## dashes people add. Anything a code cannot hold is dropped.
static func clean(text: String) -> String:
	var code: String = ""
	for character: String in text.to_upper():
		if ALPHABET.contains(character):
			code += character
	return code


## The code in what a player typed or pasted: the code itself, in any form
## clean() takes, or a message that holds it or an invite link. Not always a
## complete one.
static func from_text(text: String) -> String:
	var typed: String = clean(text)
	if typed.length() <= LENGTH:
		return typed
	for link: RegExMatch in RegEx.create_from_string(LINK_PATTERN).search_all(text):
		if is_valid(clean(link.get_string(1))):
			return clean(link.get_string(1))
	var word: String = _word_like_a_code(text)
	return typed.left(LENGTH) if word.is_empty() else word


## Most codes hold a digit or are written in capitals, and most words neither.
## Of those that do not, the code is likely what the message ends with.
static func _word_like_a_code(text: String) -> String:
	var digit: RegEx = RegEx.create_from_string(DIGIT_PATTERN)
	var in_capitals: String = ""
	var last: String = ""
	for found: RegExMatch in RegEx.create_from_string(WORD_PATTERN).search_all(text):
		var word: String = found.get_string()
		if not is_valid(clean(word)):
			continue
		if digit.search(word) != null:
			return clean(word)
		if in_capitals.is_empty() and word == word.to_upper():
			in_capitals = clean(word)
		last = clean(word)
	return last if in_capitals.is_empty() else in_capitals


static func is_valid(code: String) -> bool:
	return code.length() == LENGTH and clean(code) == code


## The code in a page address's query, such as "?room=ABC234&x=1". Empty
## when it holds no well-formed one.
static func from_query(query: String) -> String:
	for part: String in query.trim_prefix("?").split("&", false):
		if part.get_slice("=", 0) == QUERY_KEY:
			var code: String = clean(part.get_slice("=", 1).uri_decode())
			return code if is_valid(code) else ""
	return ""


static func to_query(code: String) -> String:
	return "?%s=%s" % [QUERY_KEY, code]
