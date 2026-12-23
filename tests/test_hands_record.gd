extends GutTest
## When each player's hands were full, as the host keeps it: HandsRecord.

const A: int = 2
const B: int = 3
const SLACK: float = HandsRecord.SLACK

var _hands: HandsRecord


func before_each() -> void:
	_hands = HandsRecord.new()


func _free(peer_id: int, times: Array[float]) -> Array[bool]:
	var found: Array[bool] = []
	for time: float in times:
		found.append(_hands.were_free_at(peer_id, time))
	return found


func test_hands_nobody_has_heard_of_are_free() -> void:
	_hands.note(A, false, 10.0)
	assert_eq(_free(A, [0.0, 10.0, 99.0]), [true, true, true] as Array[bool])


func test_full_from_one_moment_to_another_with_some_slack_at_both() -> void:
	_hands.note(A, true, 10.0)
	assert_eq(_free(A, [9.0, 10.0, 11.0, 99.0]), [true, true, false, false] as Array[bool])
	_hands.note(A, true, 15.0)
	assert_false(_hands.were_free_at(A, 14.0), "still the same hold")
	_hands.note(A, false, 20.0)
	assert_eq(_free(A, [9.0, 11.0, 19.0, 19.9, 21.0]), [true, false, false, true, true] as Array[bool])
	assert_true(_hands.were_free_at(B, 15.0), "nobody else's")


## A lid is in the hands the moment after it has been taken.
func test_a_moment_between_two_holds_is_not_free() -> void:
	_hands.note(A, true, 10.0)
	_hands.note(A, false, 12.0)
	_hands.note(A, true, 12.0)
	assert_false(_hands.were_free_at(A, 11.0))
	_hands.note(A, false, 14.0)
	_hands.note(A, true, 14.0 + 3.0 * SLACK)
	assert_true(_hands.were_free_at(A, 14.0 + 1.5 * SLACK))


func test_a_peer_that_left_is_forgotten() -> void:
	_hands.note(A, true, 10.0)
	_hands.forget_peer(A)
	assert_true(_hands.were_free_at(A, 20.0))


## Joining a friend, or leaving them, drops all that was in anybody's hands
## without a word about each.
func test_everybodys_are_free_where_a_session_begins_or_ends() -> void:
	_hands.listen()
	_hands.note(A, true, 10.0)
	EventBus.session_started.emit()
	assert_true(_hands.were_free_at(A, 20.0))
	_hands.note(A, true, 30.0)
	EventBus.session_ended.emit(NetManager.END_LEFT)
	assert_true(_hands.were_free_at(A, 40.0))
