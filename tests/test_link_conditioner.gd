extends GutTest
## The stand-in for a poor connection used by the multiplayer checks.

const SEED: int = 5
const MANY: int = 2000

var _link: LinkConditioner
var _delivered: Array[int] = []


func before_each() -> void:
	_link = LinkConditioner.new(SEED)
	_delivered.clear()


func _submit(now: float, id: int) -> void:
	_link.submit(now, _delivered.append.bind(id))


func test_a_clean_link_delivers_at_once() -> void:
	_submit(1.0, 7)
	assert_eq(_link.release_due(1.0), 1)
	assert_eq(_delivered, [7] as Array[int])


func test_nothing_is_delivered_before_its_delay() -> void:
	_link.delay = 0.1
	_submit(1.0, 7)
	assert_eq(_link.release_due(1.09), 0)
	assert_eq(_link.pending_count(), 1)
	assert_eq(_link.release_due(1.1), 1)
	assert_eq(_link.pending_count(), 0)


func test_jitter_adds_up_to_its_limit_and_no_more() -> void:
	_link.delay = 0.1
	_link.jitter = 0.05
	for id: int in MANY:
		_submit(0.0, id)
	assert_eq(_link.release_due(0.0999), 0, "nothing beats the fixed delay")
	var early: int = _link.release_due(0.125)
	assert_between(early, MANY * 0.4, MANY * 0.6, "about half arrive in the first half")
	assert_eq(_link.release_due(0.1501), MANY - early, "all have arrived by the limit")


func test_jitter_can_change_the_order() -> void:
	_link.jitter = 0.2
	for id: int in 50:
		_submit(id * 0.01, id)
	_link.release_due(10.0)
	var sorted: Array[int] = _delivered.duplicate()
	sorted.sort()
	assert_eq(_delivered.size(), 50)
	assert_ne(_delivered, sorted)


func test_loss_drops_about_the_set_share() -> void:
	_link.loss = 0.25
	for id: int in MANY:
		_submit(0.0, id)
	assert_between(_link.release_due(0.0), MANY * 0.7, MANY * 0.8)


func test_the_same_seed_gives_the_same_link() -> void:
	var other: LinkConditioner = LinkConditioner.new(SEED)
	var other_delivered: Array[int] = []
	for link: LinkConditioner in [_link, other]:
		link.loss = 0.3
		link.jitter = 0.1
	for id: int in 100:
		_submit(0.0, id)
		other.submit(0.0, other_delivered.append.bind(id))
	_link.release_due(1.0)
	other.release_due(1.0)
	assert_eq(_delivered, other_delivered)


func test_a_link_is_unreliable_unless_asked() -> void:
	assert_false(_link.reliable)
	assert_eq(_link.max_retransmits, 8)


func test_a_reliable_link_never_drops() -> void:
	_link.reliable = true
	_link.loss = 0.5
	for id: int in MANY:
		_submit(0.0, id)
	assert_eq(_link.release_due(1000.0), MANY)


## Each item is sent 10 s after the last, so the order rule never holds one
## back: with every first send lost and one resend allowed, each arrives
## 3 x delay plus two separate jitter draws after it was sent.
func test_a_loss_on_a_reliable_link_costs_a_round_trip_and_fresh_jitter() -> void:
	_link.reliable = true
	_link.loss = 1.0
	_link.max_retransmits = 1
	_link.delay = 0.1
	_link.jitter = 0.05
	var too_early: int = 0
	var by_first_eighth: int = 0
	var by_middle: int = 0
	var too_late: int = 0
	for id: int in MANY:
		var sent: float = id * 10.0
		_submit(sent, id)
		too_early += _link.release_due(sent + 0.2999)
		by_first_eighth += _link.release_due(sent + 0.3125)
		by_middle += _link.release_due(sent + 0.35)
		_link.release_due(sent + 0.4)
		too_late += _link.pending_count()
		_link.release_due(sent + 9.0)
	assert_eq(too_early, 0, "never before the delay and the round trip")
	assert_eq(too_late, 0, "never after both jitters at their most")
	by_middle += by_first_eighth
	assert_between(by_middle, int(MANY * 0.4), int(MANY * 0.6), "two jitter draws centre on one jitter")
	assert_between(by_first_eighth, int(MANY * 0.01), int(MANY * 0.06), "the sum of two draws is rarely low")


func test_resends_stop_at_the_cap() -> void:
	_link.reliable = true
	_link.loss = 1.0
	_link.delay = 0.125
	_submit(0.0, 1)
	assert_eq(_link.release_due(2.1249), 0)
	assert_eq(_link.release_due(2.125), 1, "the delay plus 8 round trips, then through")
	_link.max_retransmits = 3
	_submit(10.0, 2)
	assert_eq(_link.release_due(10.8749), 0)
	assert_eq(_link.release_due(10.875), 1)


func test_a_reliable_link_keeps_the_order_things_were_sent_in() -> void:
	_link.reliable = true
	_link.jitter = 0.2
	_link.loss = 0.3
	for id: int in 50:
		_submit(id * 0.01, id)
	_link.release_due(100.0)
	var sorted: Array[int] = _delivered.duplicate()
	sorted.sort()
	assert_eq(_delivered.size(), 50)
	assert_eq(_delivered, sorted, "nothing overtakes what was sent before it")
