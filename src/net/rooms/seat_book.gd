class_name SeatBook
extends RefCounted
## The host's record of who may have a seat in the session: newcomers who
## are linking up, those who were turned away, and those who are done with
## the signalling service, so that a late or repeated hello of theirs is
## not taken for a new arrival. Newcomers are known by the address of their
## mailbox, which is a new one for every try at joining.

## What to do about a hello.
enum Reply {
	IGNORE,  ## Its sender has linked up or given up, or it came too often.
	SEAT,  ## They were given a seat: open a link to peer_of() them.
	REPEAT,  ## They have a seat: send the same offer again.
	WAIT,  ## Others are linking up for the last seats; their next hello may do.
	FULL,  ## Tell them that the session is full.
	OTHER_BUILD,  ## Tell them that their game is a different version.
}

const SECONDS_PER_MINUTE: float = 60.0
## A newcomer's peer id lies up to this far above the one before.
const MAX_ID_STEP: int = 65536

var _settings: RoomSettings
var _build: String
var _max_players: int
var _last_id: int = MultiplayerPeer.TARGET_PEER_SERVER
## Peer ids of those linking up, by mailbox address.
var _linking: Dictionary[String, int] = {}
## The answer given to those who were turned away.
var _refused: Dictionary[String, Reply] = {}
## When each of all these was last answered, by `_now`, s.
var _answered_at: Dictionary[String, float] = {}
var _now: float = 0.0
var _done: Dictionary[String, bool] = {}
## Newcomers that may still be dealt with; refills with time.
var _allowance: float


func _init(settings: RoomSettings, build: String, max_players: int) -> void:
	_settings = settings
	_build = build
	_max_players = max_players
	_allowance = settings.max_newcomers_per_minute


func tick(delta: float) -> void:
	_now += delta
	var refill: float = delta * _settings.max_newcomers_per_minute / SECONDS_PER_MINUTE
	_allowance = minf(_allowance + refill, _settings.max_newcomers_per_minute)


## A hello `age` seconds old from `from`, playing `build`, while there are
## `players` players in the session.
func hello(from: String, build: String, age: float, players: int) -> Reply:
	if _done.has(from) or age > _settings.max_hello_age():
		return Reply.IGNORE
	if _linking.has(from) or _refused.has(from):
		if _now - _answered_at[from] < _settings.min_reply_seconds:
			return Reply.IGNORE
		_answered_at[from] = _now
		return Reply.REPEAT if _linking.has(from) else _refused[from]
	if _allowance < 1.0:
		return Reply.IGNORE
	if build != _build or players >= _max_players:
		_allowance -= 1.0
		_answered_at[from] = _now
		_refused[from] = Reply.OTHER_BUILD if build != _build else Reply.FULL
		return _refused[from]
	if players + _linking.size() >= _max_players:
		return Reply.WAIT
	_allowance -= 1.0
	# Rising ids keep players in the order they joined.
	_last_id += randi_range(1, MAX_ID_STEP)
	_linking[from] = _last_id
	_answered_at[from] = _now
	return Reply.SEAT


## The peer id of someone linking up, 0 for anyone else.
func peer_of(from: String) -> int:
	return _linking.get(from, 0)


func linking() -> Array[String]:
	return _linking.keys()


## `from` linked up, or said it gave up: nothing more it sent counts.
func finish(from: String) -> void:
	_linking.erase(from)
	_done[from] = true


## `from`'s link came to nothing. They may still be there and ask again.
func free_seat(from: String) -> void:
	_linking.erase(from)
