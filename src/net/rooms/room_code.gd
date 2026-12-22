class_name RoomCode
extends RefCounted
## The short code friends pass around to find a room: as typed, read aloud
## or carried in a link.

const LENGTH: int = 6
## No 0, 1, I, L or O, which are easily mistaken for each other.
const ALPHABET: String = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"
## The part of a page's address that carries a code.
const QUERY_KEY: String = "room"


## `text` as a code would be written: upper case, without the spaces and
## dashes people add. Anything a code cannot hold is dropped.
static func clean(text: String) -> String:
	var code: String = ""
	for character: String in text.to_upper():
		if ALPHABET.contains(character):
			code += character
	return code


## The code in what a player typed or pasted: the code itself, in any form
## clean() takes, or a whole invite link. Not always a complete one.
static func from_text(text: String) -> String:
	var in_link: String = from_query(text.strip_edges().get_slice("?", 1))
	return clean(text).left(LENGTH) if in_link.is_empty() else in_link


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
