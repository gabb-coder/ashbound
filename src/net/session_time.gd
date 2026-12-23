class_name SessionTime
extends Node
## Keeps this peer's estimate of the host's clock (NetClock): a client asks
## the host the time, and the host answers. NetManager's child "Time", at the
## same path on every peer.

## The estimate, NetManager's own.
var clock: NetClock

var _schedule: SessionClock = SessionClock.new()


func _init(session_clock: NetClock = null) -> void:
	clock = session_clock


## Client: `delta` seconds passed; asks the host again when it is time to.
func tick(delta: float) -> void:
	if _schedule.tick(delta):
		_ask_time.rpc_id(NetManager.HOST_PEER_ID, NetManager.local_time())


func reset() -> void:
	clock.reset()
	_schedule.reset()


## A client asks the host what time it is. `asked_at` is the client's clock
## and comes straight back with the answer.
@rpc("any_peer", "call_remote", "unreliable")
func _ask_time(asked_at: float) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	NetManager.links.deliver(sender, _answer_time.bind(sender, asked_at), false)


@rpc("authority", "call_remote", "unreliable")
func _tell_time(asked_at: float, host_time: float) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	NetManager.links.deliver(sender, _take_time.bind(asked_at, host_time), false)


## Held back by link conditioning, the asker may have left in the meantime.
func _answer_time(sender: int, asked_at: float) -> void:
	if NetManager.is_host() and is_finite(asked_at) and multiplayer.get_peers().has(sender):
		_tell_time.rpc_id(sender, asked_at, NetManager.local_time())


## The answer is timed when it is taken in, after any conditioning delay.
func _take_time(asked_at: float, host_time: float) -> void:
	_schedule.answered()
	clock.add_answer(asked_at, host_time, NetManager.local_time())
