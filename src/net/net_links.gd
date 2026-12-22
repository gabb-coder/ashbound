class_name NetLinks
extends RefCounted
## Makes what this peer receives late, uneven or lossy, for multiplayer checks
## run over loopback. Every RPC handler hands its work to deliver(), which
## runs it at once unless configure() has switched conditioning on; a real
## session never does. Unreliable traffic shares one link that can drop and
## reorder. Reliable traffic gets one link per sender that never drops, pays
## for each loss with a resend, and keeps that sender's order, as ENet's
## ordered reliable channel does. Holds no scene references: the owner gives
## it the local peer id and, if it likes, a clock.

## Something another peer sent has got through to this one.
signal arrived

const MILLISECONDS_PER_SECOND: float = 1000.0

## Returns this peer's own unique id, as MultiplayerAPI.get_unique_id() does.
## Deliveries from that id (a call_local RPC run here) or from 0 (a direct
## call) are never conditioned. The owner sets it, for instance to
## multiplayer.get_unique_id once in the tree; unset, only 0 counts as local.
var local_id_source: Callable
## Returns the time on this peer's own clock, s, used to stamp arrivals. Unset,
## the engine's millisecond tick clock is used, the same clock as
## NetManager.local_time(). pump() must be given times on the same clock.
var time_source: Callable

var _delay: float = 0.0
var _jitter: float = 0.0
var _loss: float = 0.0
var _seed: int = 0
var _enabled: bool = false
var _unreliable: LinkConditioner
var _reliable: Dictionary[int, LinkConditioner] = {}
# Bumped by clear(); deliveries submitted before it are dropped.
var _epoch: int = 0
var _ran: int = 0


func _init() -> void:
	clear()


## Switches conditioning on for what arrives from now on: `delay` and up to
## `jitter` more seconds of lateness, and a share `loss` (0 to 1) of sends
## lost. `seed_value` makes runs repeatable. All zero switches it off again.
## Anything still held back is dropped.
func configure(delay: float, jitter: float, loss: float, seed_value: int) -> void:
	_delay = maxf(delay, 0.0)
	_jitter = maxf(jitter, 0.0)
	_loss = clampf(loss, 0.0, 1.0)
	_seed = seed_value
	_enabled = _delay > 0.0 or _jitter > 0.0 or _loss > 0.0
	clear()


func is_enabled() -> bool:
	return _enabled


## Runs `action`, received from peer `sender`, now or later. `reliable` must
## match the transfer mode of the RPC it came by.
func deliver(sender: int, action: Callable, reliable: bool) -> void:
	if _is_local(sender):
		action.call()
		return
	if not _enabled:
		arrived.emit()
		action.call()
		return
	var link: LinkConditioner = _link_for(sender) if reliable else _unreliable
	link.submit(_now(), _run.bind(action, _epoch))


## Runs everything whose wait is over at `now`, s on the same clock as
## `time_source`. Deliveries whose object has gone are skipped. Returns how
## many ran.
func pump(now: float) -> int:
	var ran_before: int = _ran
	var links: Array[LinkConditioner] = [_unreliable]
	links.append_array(_reliable.values())
	for link: LinkConditioner in links:
		link.release_due(now)
	return _ran - ran_before


## Drops everything still held back, for instance when a session ends. The
## configuration is kept.
func clear() -> void:
	_epoch += 1
	_unreliable = _new_link(_seed, false)
	_reliable.clear()


## How many deliveries are still held back.
func pending_count() -> int:
	var pending: int = _unreliable.pending_count()
	for link: LinkConditioner in _reliable.values():
		pending += link.pending_count()
	return pending


func _is_local(sender: int) -> bool:
	if sender == 0:
		return true
	return local_id_source.is_valid() and sender == int(local_id_source.call())


func _link_for(sender: int) -> LinkConditioner:
	if not _reliable.has(sender):
		_reliable[sender] = _new_link(hash([_seed, sender]), true)
	return _reliable[sender]


func _new_link(seed_value: int, reliable: bool) -> LinkConditioner:
	var link: LinkConditioner = LinkConditioner.new(seed_value)
	link.delay = _delay
	link.jitter = _jitter
	link.loss = _loss
	link.reliable = reliable
	return link


func _run(action: Callable, epoch: int) -> void:
	if epoch != _epoch or not action.is_valid():
		return
	_ran += 1
	arrived.emit()
	action.call()


func _now() -> float:
	if time_source.is_valid():
		return float(time_source.call())
	return Time.get_ticks_msec() / MILLISECONDS_PER_SECOND
