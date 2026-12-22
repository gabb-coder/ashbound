extends GutTest
## What another player sends is checked before the browser sees any of it.

var _settings: RoomSettings = RoomSettings.new()


func _candidate() -> Dictionary:
	return LinkBundle.candidate("0", 0, "candidate:1 udp")


func _bundle_with(candidates: Variant) -> Dictionary:
	return {"sdp": "v=0", "candidates": candidates}


func test_takes_its_own_bundles_after_a_trip_through_json() -> void:
	var packed: Dictionary = LinkBundle.pack("v=0", [_candidate()])
	assert_true(LinkBundle.is_valid(packed, _settings))
	var received: Dictionary = JSON.parse_string(JSON.stringify(packed))
	assert_true(LinkBundle.is_valid(received, _settings))
	assert_true(LinkBundle.is_valid(LinkBundle.pack("v=0", []), _settings), "no addresses yet")


func test_refuses_a_description_that_is_none_or_too_long() -> void:
	for sdp: Variant in [null, 5, "", "x".repeat(_settings.max_sdp_length + 1), ["v=0"]]:
		assert_false(LinkBundle.is_valid({"sdp": sdp, "candidates": []}, _settings))
	assert_true(LinkBundle.is_valid(
		LinkBundle.pack("x".repeat(_settings.max_sdp_length), []), _settings
	))


func test_refuses_lists_that_are_none_or_too_long() -> void:
	var too_many: Array[Dictionary] = []
	for _i: int in _settings.max_candidates + 1:
		too_many.append(_candidate())
	for candidates: Variant in [null, "x", {}, [1], [null], [[]], too_many]:
		assert_false(LinkBundle.is_valid(_bundle_with(candidates), _settings))
	assert_true(LinkBundle.is_valid(_bundle_with(too_many.slice(1)), _settings))


func test_refuses_candidates_with_a_wrong_field() -> void:
	var wrongs: Dictionary[String, Array] = {
		"media": [null, 1, "x".repeat(LinkBundle.MAX_MEDIA_LENGTH + 1)],
		"index": [null, "0", -1, 1.5, INF, NAN, LinkBundle.MAX_INDEX + 1],
		"name": [null, 3, "", "x".repeat(LinkBundle.MAX_NAME_LENGTH + 1)],
	}
	for field: String in wrongs:
		for wrong: Variant in wrongs[field]:
			var candidate: Dictionary = _candidate()
			candidate[field] = wrong
			assert_false(LinkBundle.is_candidate(candidate), "%s: %s" % [field, str(wrong).left(20)])
	assert_true(LinkBundle.is_candidate(_candidate()))
