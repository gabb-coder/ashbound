extends GutTest
## Receive-side conditioning for every RPC: off by default, never applied to
## this peer's own deliveries, and lossless and ordered per sender on
## reliable traffic.

const SEED: int = 3
const LOCAL_ID: int = 7
const HOST: int = 1
const OTHER: int = 2
const MANY: int = 400
const PUMP_STEP: float = 0.001
## Pump steps between one sender's sends: 20 ms.
const ROUND_STEPS: int = 20
## Pump steps to keep going after the last send: 10 s.
const DRAIN_STEPS: int = 10000
const LONG_AFTER: float = 100.0
const DELAY: float = 0.05
const JITTER: float = 0.03
const HEAVY_LOSS: float = 0.5

var _links: NetLinks
var _time: float = 0.0
## Each delivery as [sender, id, time it ran].
var _received: Array[Array] = []


func before_each() -> void:
	_links = NetLinks.new()
	_links.time_source = _clock
	_links.local_id_source = _local_id
	_time = 0.0
	_received.clear()


func _clock() -> float:
	return _time


func _local_id() -> int:
	return LOCAL_ID


func _receive(sender: int, id: int) -> void:
	_received.append([sender, id, _time])


func _ids() -> Array[int]:
	var ids: Array[int] = []
	for entry: Array in _received:
		ids.append(entry[1])
	return ids


## Runs the fake clock from 0 in steps of PUMP_STEP until `until_step`,
## handing each of `sends` ([step, sender, id, reliable], in step order) to
## the links at its step and pumping every step. Returns each delivery as
## [sender, id, sent at, ran at].
func _send_and_pump(sends: Array[Array], until_step: int) -> Array[Array]:
	var sent: Dictionary = {}
	var next: int = 0
	for step: int in until_step:
		_time = step * PUMP_STEP
		while next < sends.size() and sends[next][0] <= step:
			var send: Array = sends[next]
			sent[[send[1], send[2]]] = _time
			_links.deliver(send[1], _receive.bind(send[1], send[2]), send[3])
			next += 1
		_links.pump(_time)
	var runs: Array[Array] = []
	for entry: Array in _received:
		runs.append([entry[0], entry[1], sent[[entry[0], entry[1]]], entry[2]])
	return runs


## `count` sends from each of `senders`, a round every ROUND_STEPS with the
## senders spread evenly through it.
func _rounds(senders: Array[int], count: int, reliable: bool) -> Array[Array]:
	var sends: Array[Array] = []
	for id: int in count:
		for index: int in senders.size():
			var step: int = id * ROUND_STEPS + floori(index * ROUND_STEPS / float(senders.size()))
			sends.append([step, senders[index], id, reliable])
	return sends


func test_disabled_links_deliver_at_once() -> void:
	assert_false(_links.is_enabled())
	_links.deliver(HOST, _receive.bind(HOST, 1), true)
	_links.deliver(HOST, _receive.bind(HOST, 2), false)
	_links.configure(0.0, 0.0, 0.0, SEED)
	assert_false(_links.is_enabled(), "all zero is still off")
	_links.deliver(OTHER, _receive.bind(OTHER, 3), true)
	assert_eq(_ids(), [1, 2, 3] as Array[int])
	assert_eq(_links.pending_count(), 0)


func test_local_deliveries_run_at_once_even_when_enabled() -> void:
	_links.configure(0.1, 0.0, 0.0, SEED)
	assert_true(_links.is_enabled())
	_links.deliver(LOCAL_ID, _receive.bind(LOCAL_ID, 1), true)
	_links.deliver(0, _receive.bind(0, 2), false)
	_links.deliver(HOST, _receive.bind(HOST, 3), true)
	assert_eq(_ids(), [1, 2] as Array[int], "a call_local RPC and a direct call")
	assert_eq(_links.pump(0.099), 0)
	assert_eq(_links.pump(0.1), 1)
	assert_eq(_ids(), [1, 2, 3] as Array[int])


func test_without_a_local_id_only_a_direct_call_is_local() -> void:
	_links.local_id_source = Callable()
	_links.configure(0.1, 0.0, 0.0, SEED)
	_links.deliver(LOCAL_ID, _receive.bind(LOCAL_ID, 1), true)
	_links.deliver(0, _receive.bind(0, 2), true)
	assert_eq(_ids(), [2] as Array[int])
	assert_eq(_links.pending_count(), 1)


func test_reliable_traffic_is_never_lost_and_keeps_its_order() -> void:
	_links.configure(DELAY, JITTER, HEAVY_LOSS, SEED)
	var runs: Array[Array] = _send_and_pump(
		_rounds([HOST] as Array[int], MANY, true), MANY * ROUND_STEPS + DRAIN_STEPS
	)
	var expected: Array[int] = []
	expected.assign(range(MANY))
	assert_eq(_ids(), expected, "every one, in the order sent")
	var slowest: float = 0.0
	for run: Array in runs:
		slowest = maxf(slowest, run[3] - run[2])
	assert_gt(slowest, 3.0 * DELAY, "losses were paid for with resends")


func test_unreliable_traffic_at_the_same_loss_is_lost() -> void:
	_links.configure(DELAY, JITTER, HEAVY_LOSS, SEED)
	_send_and_pump(_rounds([HOST] as Array[int], MANY, false), MANY * ROUND_STEPS + DRAIN_STEPS)
	assert_between(_received.size(), int(MANY * 0.4), int(MANY * 0.6))


func test_two_senders_do_not_hold_each_other_up() -> void:
	const COUNT: int = 100
	_links.configure(DELAY, JITTER, HEAVY_LOSS, SEED)
	var alone: Array[Array] = _send_and_pump(
		_rounds([HOST] as Array[int], COUNT, true), COUNT * ROUND_STEPS + DRAIN_STEPS
	)
	_links.clear()
	_received.clear()
	var together: Array[Array] = _send_and_pump(
		_rounds([HOST, OTHER] as Array[int], COUNT, true), COUNT * ROUND_STEPS + DRAIN_STEPS
	)
	assert_eq(together.size(), 2 * COUNT, "nothing lost from either")
	var host_runs: Array[Array] = together.filter(func(run: Array) -> bool: return run[0] == HOST)
	assert_eq(host_runs.size(), alone.size())
	var worst_difference: float = 0.0
	for index: int in alone.size():
		worst_difference = maxf(worst_difference, absf(alone[index][3] - host_runs[index][3]))
	assert_lt(worst_difference, PUMP_STEP * 0.5, "the other sender's resends never delay these")
	var overtaken: int = 0
	for run: Array in together:
		for other: Array in together:
			if other[0] != run[0] and other[2] < run[2] and other[3] > run[3]:
				overtaken += 1
	assert_gt(overtaken, 0, "a later delivery from one sender can pass a resent one from the other")


func test_clear_drops_everything_held_back_but_keeps_the_settings() -> void:
	_links.configure(0.1, 0.02, 0.2, SEED)
	for id: int in 10:
		_links.deliver(HOST, _receive.bind(HOST, id), id % 2 == 0)
		_links.deliver(OTHER, _receive.bind(OTHER, id), true)
	assert_gt(_links.pending_count(), 0)
	_links.clear()
	assert_eq(_links.pending_count(), 0)
	assert_eq(_links.pump(LONG_AFTER), 0)
	assert_true(_received.is_empty())
	assert_true(_links.is_enabled())
	_links.deliver(HOST, _receive.bind(HOST, 99), true)
	assert_eq(_links.pending_count(), 1, "still conditioned after clearing")


func test_clearing_from_inside_a_delivery_drops_the_rest() -> void:
	_links.configure(0.1, 0.0, 0.0, SEED)
	_links.deliver(HOST, _receive_then_clear.bind(HOST, 1), false)
	_links.deliver(HOST, _receive.bind(HOST, 2), false)
	_links.deliver(OTHER, _receive.bind(OTHER, 3), true)
	assert_eq(_links.pump(1.0), 1)
	assert_eq(_ids(), [1] as Array[int], "the session ended inside the first one")


func _receive_then_clear(sender: int, id: int) -> void:
	_receive(sender, id)
	_links.clear()


func test_a_delivery_whose_object_has_gone_is_skipped() -> void:
	_links.configure(0.1, 0.0, 0.0, SEED)
	var doomed: Node = Node.new()
	_links.deliver(HOST, _receive.bind(HOST, 1), false)
	_links.deliver(HOST, doomed.set_name.bind("Gone"), false)
	_links.deliver(HOST, _receive.bind(HOST, 2), false)
	doomed.free()
	assert_eq(_links.pump(1.0), 2, "only the two that still have somewhere to go")
	assert_eq(_ids(), [1, 2] as Array[int])


func test_tells_of_what_another_peer_got_through() -> void:
	watch_signals(_links)
	_links.deliver(LOCAL_ID, _receive.bind(LOCAL_ID, 1), true)
	assert_signal_emit_count(_links, "arrived", 0, "this peer's own")
	_links.deliver(HOST, _receive.bind(HOST, 2), false)
	assert_signal_emit_count(_links, "arrived", 1)
	_links.configure(DELAY, 0.0, 0.0, SEED)
	_links.deliver(HOST, _receive.bind(HOST, 3), false)
	assert_signal_emit_count(_links, "arrived", 1, "still under way")
	_links.pump(DELAY)
	assert_signal_emit_count(_links, "arrived", 2)
	_links.configure(DELAY, 0.0, 1.0, SEED)
	_links.deliver(HOST, _receive.bind(HOST, 4), false)
	_links.pump(2.0 * DELAY)
	assert_signal_emit_count(_links, "arrived", 2, "lost on the way")
