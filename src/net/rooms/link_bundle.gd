class_name LinkBundle
extends RefCounted
## What two peers tell each other, through the signalling service, to open a
## direct connection: a session description (SDP) and the addresses each can
## be reached at (candidates). What arrives was written by another player,
## so nothing goes to the browser before is_valid() or are_candidates().
##
## A candidate is a Dictionary holding the three arguments of
## WebRTCPeerConnection.add_ice_candidate(): "media", "index", "name".

## Longest text the signalling service passes on for one candidate, and its
## highest index.
const MAX_MEDIA_LENGTH: int = 64
const MAX_NAME_LENGTH: int = 1024
const MAX_INDEX: int = 255


static func pack(sdp: String, candidates: Array[Dictionary]) -> Dictionary:
	return {"sdp": sdp, "candidates": candidates}


static func candidate(media: String, index: int, address: String) -> Dictionary:
	return {"media": media, "index": index, "name": address}


## Whether `data` is an offer or answer within the settings' limits.
static func is_valid(data: Dictionary, settings: RoomSettings) -> bool:
	var sdp: Variant = data.get("sdp")
	if not sdp is String:
		return false
	var length: int = (sdp as String).length()
	return length >= 1 and length <= settings.max_sdp_length and are_candidates(data, settings)


## Whether `data` holds a well-formed list of candidates, possibly empty.
static func are_candidates(data: Dictionary, settings: RoomSettings) -> bool:
	var candidates: Variant = data.get("candidates")
	if not candidates is Array or (candidates as Array).size() > settings.max_candidates:
		return false
	return (candidates as Array).all(is_candidate)


static func is_candidate(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var fields: Dictionary = value
	return (
		_is_text(fields.get("media"), 0, MAX_MEDIA_LENGTH)
		and is_whole(fields.get("index"), 0, MAX_INDEX)
		and _is_text(fields.get("name"), 1, MAX_NAME_LENGTH)
	)


## Whether `value` is a whole number from `lowest` to `highest`. JSON makes
## every number a float.
static func is_whole(value: Variant, lowest: int, highest: int) -> bool:
	if not (value is float or value is int):
		return false
	var number: float = value
	return number >= lowest and number <= highest and number == floorf(number)


static func _is_text(value: Variant, shortest: int, longest: int) -> bool:
	if not value is String:
		return false
	var length: int = (value as String).length()
	return length >= shortest and length <= longest
