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
