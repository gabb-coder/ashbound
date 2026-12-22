extends GutTest
## Who gets a seat, and which hellos count.

const MAX_PLAYERS: int = 4
const BUILD: String = "b1"

var _settings: RoomSettings
var _book: SeatBook


func before_each() -> void:
	_settings = RoomSettings.new()
	_book = SeatBook.new(_settings, BUILD, MAX_PLAYERS)


func _hello(from: String, players: int = 1, age: float = 0.0) -> SeatBook.Reply:
	return _book.hello(from, BUILD, age, players)


func test_seats_a_newcomer_once() -> void:
	assert_eq(_hello("a"), SeatBook.Reply.SEAT)
	var peer_id: int = _book.peer_of("a")
	_book.tick(_settings.hello_repeat_seconds)
	assert_eq(_hello("a"), SeatBook.Reply.REPEAT)
	assert_eq(_book.peer_of("a"), peer_id)


func test_answers_no_newcomer_more_often_than_it_has_to() -> void:
	_hello("seated")
	_hello("late", MAX_PLAYERS)
	for _i: int in 5:
		assert_eq(_hello("seated"), SeatBook.Reply.IGNORE)
		assert_eq(_hello("late", MAX_PLAYERS), SeatBook.Reply.IGNORE)
	_book.tick(_settings.min_reply_seconds)
	assert_eq(_hello("seated"), SeatBook.Reply.REPEAT)
	assert_eq(_hello("late", MAX_PLAYERS), SeatBook.Reply.FULL)
	assert_eq(_hello("seated"), SeatBook.Reply.IGNORE)


func test_ids_rise_in_the_order_people_come() -> void:
	var last: int = 1
	for from: String in ["a", "b", "c"]:
		_hello(from)
		assert_gt(_book.peer_of(from), last)
		assert_lte(_book.peer_of(from), last + SeatBook.MAX_ID_STEP)
		last = _book.peer_of(from)


func test_ignores_hellos_left_over_from_someone_who_gave_up() -> void:
	assert_eq(_hello("a", 1, _settings.max_hello_age() + 0.1), SeatBook.Reply.IGNORE)
	assert_eq(_hello("b", 1, _settings.max_hello_age()), SeatBook.Reply.SEAT)


func test_a_full_session_says_so_and_keeps_to_it() -> void:
	assert_eq(_hello("a", MAX_PLAYERS), SeatBook.Reply.FULL)
	_book.tick(_settings.hello_repeat_seconds)
	assert_eq(_hello("a", 1), SeatBook.Reply.FULL, "they have been told, and left")
	assert_eq(_hello("b", MAX_PLAYERS - 1), SeatBook.Reply.SEAT)


func test_a_seat_someone_is_linking_up_for_is_not_full_yet() -> void:
	assert_eq(_hello("a", MAX_PLAYERS - 1), SeatBook.Reply.SEAT)
	assert_eq(_hello("b", MAX_PLAYERS - 1), SeatBook.Reply.WAIT)
	_book.free_seat("a")
	assert_eq(_hello("b", MAX_PLAYERS - 1), SeatBook.Reply.SEAT)
	_book.finish("b")
	assert_eq(_hello("c", MAX_PLAYERS), SeatBook.Reply.FULL)


func test_turns_away_another_build() -> void:
	assert_eq(_book.hello("a", "b2", 0.0, 1), SeatBook.Reply.OTHER_BUILD)
	_book.tick(_settings.hello_repeat_seconds)
	assert_eq(_book.hello("a", "b2", 0.0, 1), SeatBook.Reply.OTHER_BUILD)
	assert_eq(_book.peer_of("a"), 0)


func test_ignores_whoever_has_linked_up_or_said_goodbye() -> void:
	_hello("a")
	_book.finish("a")
	assert_eq(_hello("a"), SeatBook.Reply.IGNORE)
	assert_eq(_book.peer_of("a"), 0)
	_book.finish("b")
	assert_eq(_hello("b"), SeatBook.Reply.IGNORE, "the goodbye overtook the hello")


func test_someone_whose_link_failed_may_ask_again() -> void:
	_hello("a")
	var first_id: int = _book.peer_of("a")
	_book.free_seat("a")
	assert_eq(_hello("a"), SeatBook.Reply.SEAT)
	assert_gt(_book.peer_of("a"), first_id)


func test_deals_with_so_many_newcomers_a_minute() -> void:
	var seated: int = 0
	for i: int in _settings.max_newcomers_per_minute + 5:
		if _hello(str(i)) == SeatBook.Reply.SEAT:
			seated += 1
			_book.finish(str(i))
	assert_eq(seated, _settings.max_newcomers_per_minute)
	assert_eq(_hello("late"), SeatBook.Reply.IGNORE)
	_book.tick(60.0 / _settings.max_newcomers_per_minute)
	assert_eq(_hello("late"), SeatBook.Reply.SEAT)
