class_name SignalInbox
extends RefCounted
## Keeps this peer's reading of its mailbox at the signalling service in
## order: when to look again, what has been dealt with, and what is new.
##
## The service can hand out a message more than once and out of order. Each
## has to be acknowledged in a later pull, or it comes back.

## Most receipts the service takes in one pull.
const MAX_ACKS: int = 10
## Most messages it hands out in one. There may be more behind that many.
const MAX_LISTED: int = 10

## One message, with every field present and of its type whatever arrived.
class Message:
	extends RefCounted
	var from: String = ""
	var kind: String = ""
	var data: Dictionary = {}
	## Seconds since it was sent, by the service's clock.
	var age: float = 0.0

## How long pulls have been failing, s; 0 when the last one worked.
var failing_seconds: float = 0.0

var _max_pulls_in_a_row: int
## Pulls that brought MAX_LISTED messages since the last wait.
var _full_pulls: int = 0
var _wait: float = INF
var _is_failing: bool = false
var _acks: Array[String] = []
var _seen: Dictionary[String, bool] = {}


## A mailbox with more in it than one pull brings is read on without a wait,
## up to `max_pulls_in_a_row` pulls.
func _init(max_pulls_in_a_row: int = 1) -> void:
	_max_pulls_in_a_row = max_pulls_in_a_row


## Whether to look again now, `period` seconds after the last pull ended,
## `delta` seconds after the last call. The first look is at once.
func tick(delta: float, period: float) -> bool:
	_wait += delta
	if _is_failing:
		failing_seconds += delta
	return _wait >= period


## The receipts to send with the next pull.
func acks() -> Array[String]:
	return _acks.slice(0, MAX_ACKS)


## A pull that carried `sent` receipts was answered with `reply`. Returns the
## messages not seen before, oldest first.
func take(sent: Array[String], reply: Dictionary) -> Array[Message]:
	_wait = 0.0
	_is_failing = false
	failing_seconds = 0.0
	_acks = _acks.filter(func(ack: String) -> bool: return not sent.has(ack))
	var fresh: Array[Message] = []
	var listed: Variant = reply.get("messages")
	if not listed is Array:
		return fresh
	_full_pulls = _full_pulls + 1 if (listed as Array).size() >= MAX_LISTED else 0
	if _full_pulls >= _max_pulls_in_a_row:
		_full_pulls = 0
	elif _full_pulls > 0:
		_wait = INF
	for item: Variant in listed:
		if item is Dictionary and _is_new(item):
			fresh.append(_read(item))
	fresh.sort_custom(func(a: Message, b: Message) -> bool: return a.age > b.age)
	return fresh


## A pull failed. Its receipts go with the next one.
func failed() -> void:
	_wait = 0.0
	_is_failing = true


func _is_new(item: Dictionary) -> bool:
	if item.has("ack"):
		_acks.append(str(item.ack))
	var id: String = str(item.get("id", ""))
	if _seen.has(id):
		return false
	_seen[id] = true
	return true


func _read(item: Dictionary) -> Message:
	var message: Message = Message.new()
	message.from = str(item.get("from", ""))
	message.kind = str(item.get("kind", ""))
	if item.get("data") is Dictionary:
		message.data = item.data
	if item.get("age") is float:
		message.age = item.age
	return message
