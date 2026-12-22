extends GutTest
## Reading a mailbox whose messages can repeat, come out of order, or be
## handed out again when a receipt was lost.

const PERIOD: float = 1.0

var _inbox: SignalInbox


func before_each() -> void:
	_inbox = SignalInbox.new()


func _reply(ids: Array[String], receipt: String = "", age: float = 0.0) -> Dictionary:
	var messages: Array[Dictionary] = []
	for id: String in ids:
		messages.append({
			"id": id, "ack": "receipt-%s%s" % [id, receipt], "from": "host", "kind": id,
			"data": {}, "age": age,
		})
	return {"messages": messages}


func _kinds(messages: Array[SignalInbox.Message]) -> Array[String]:
	var kinds: Array[String] = []
	for message: SignalInbox.Message in messages:
		kinds.append(message.kind)
	return kinds


func test_looks_at_once_and_then_a_period_after_each_answer() -> void:
	assert_true(_inbox.tick(0.0, PERIOD))
	_inbox.take([], {})
	assert_false(_inbox.tick(0.6, PERIOD))
	assert_true(_inbox.tick(0.6, PERIOD))
	_inbox.failed()
	assert_false(_inbox.tick(0.6, PERIOD), "a failure waits as well")


func test_a_shorter_period_counts_at_once() -> void:
	_inbox.take([], {})
	assert_false(_inbox.tick(2.0, 15.0))
	assert_true(_inbox.tick(0.0, PERIOD))


func test_passes_each_message_on_once() -> void:
	assert_eq(_kinds(_inbox.take([], _reply(["a", "b"]))), ["a", "b"])
	assert_eq(_kinds(_inbox.take([], _reply(["b", "c"], "-again"))), ["c"])


func test_receipts_are_sent_until_a_pull_with_them_worked() -> void:
	_inbox.take([], _reply(["a"]))
	assert_eq(_inbox.acks(), ["receipt-a"])
	_inbox.failed()
	assert_eq(_inbox.acks(), ["receipt-a"], "they went down with the pull")
	_inbox.take(_inbox.acks(), _reply(["b"]))
	assert_eq(_inbox.acks(), ["receipt-b"])


func test_a_repeat_gets_its_own_receipt() -> void:
	_inbox.take([], _reply(["a"]))
	_inbox.take(_inbox.acks(), _reply(["a"], "-again"))
	assert_eq(_inbox.acks(), ["receipt-a-again"])


func test_never_sends_more_receipts_than_the_service_takes() -> void:
	var ids: Array[String] = []
	for i: int in SignalInbox.MAX_ACKS + 3:
		ids.append(str(i))
	_inbox.take([], _reply(ids))
	var first: Array[String] = _inbox.acks()
	assert_eq(first.size(), SignalInbox.MAX_ACKS)
	_inbox.take(first, {})
	assert_eq(_inbox.acks().size(), 3)


func test_reads_a_crowded_mailbox_on_without_a_wait_but_not_for_ever() -> void:
	const IN_A_ROW: int = 3
	_inbox = SignalInbox.new(IN_A_ROW)
	var crowd: Array[String] = []
	for i: int in SignalInbox.MAX_LISTED:
		crowd.append(str(i))
	for _round: int in 2:
		for _i: int in IN_A_ROW - 1:
			_inbox.take([], _reply(crowd))
			assert_true(_inbox.tick(0.0, PERIOD))
		_inbox.take([], _reply(crowd))
		assert_false(_inbox.tick(0.6, PERIOD), "enough for now")
		assert_true(_inbox.tick(0.6, PERIOD))
	_inbox.take([], _reply(["last"]))
	assert_false(_inbox.tick(0.0, PERIOD), "that was all")


func test_hands_messages_over_oldest_first() -> void:
	var reply: Dictionary = _reply(["new"], "", 1.0)
	(reply.messages as Array).append_array(_reply(["old"], "", 3.0).messages as Array)
	assert_eq(_kinds(_inbox.take([], reply)), ["old", "new"])


func test_counts_how_long_pulls_have_been_failing() -> void:
	_inbox.tick(3.0, PERIOD)
	assert_eq(_inbox.failing_seconds, 0.0)
	_inbox.failed()
	_inbox.tick(2.0, PERIOD)
	_inbox.failed()
	_inbox.tick(2.0, PERIOD)
	assert_eq(_inbox.failing_seconds, 4.0)
	_inbox.take([], {})
	assert_eq(_inbox.failing_seconds, 0.0)


func test_survives_a_reply_that_makes_no_sense() -> void:
	for wrong: Variant in [null, 5, "x", {}, [1, null, "x"]]:
		assert_eq(_inbox.take([], {"messages": wrong}).size(), 0)
	var bare: Array[SignalInbox.Message] = _inbox.take([], {"messages": [{"id": 7, "data": "x"}]})
	assert_eq(bare.size(), 1)
	assert_eq(bare[0].kind, "")
	assert_eq(bare[0].data, {})
	assert_eq(_inbox.acks(), [], "nothing to acknowledge it with")
