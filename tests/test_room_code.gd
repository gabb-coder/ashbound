extends GutTest
## Room codes as typed, read aloud and carried in links.


func test_takes_a_code_however_it_is_typed() -> void:
	for typed: String in ["ABC234", "abc234", " abc 234 ", "ABC-234", "abc\t234\n"]:
		assert_eq(RoomCode.clean(typed), "ABC234", typed)


func test_takes_a_code_or_a_link_as_pasted() -> void:
	for pasted: String in ["abc 234", "https://game.example/?room=ABC234", "ABC234567"]:
		assert_eq(RoomCode.from_text(pasted), "ABC234", pasted)
	assert_eq(RoomCode.from_text("ab"), "AB", "as far as it is typed")


func test_finds_the_code_in_a_message() -> void:
	for pasted: String in [
		"Join me: http://127.0.0.1:39883/?room=Y6F8W7 now",
		"<http://127.0.0.1:39883/?room=Y6F8W7>",
		"https://game.example/?x=1&room=y6f-8w7, see you",
		"room Y6F8W7",
		"The code is Y6F-8W7.",
		"friend, please use y6f8w7 before dinner",
	]:
		assert_eq(RoomCode.from_text(pasted), "Y6F8W7", pasted)
	assert_eq(RoomCode.from_text("please try ABCDEF tomorrow"), "ABCDEF", "in capitals")
	assert_eq(RoomCode.from_text("the code: abcdef"), "ABCDEF")
	assert_eq(RoomCode.from_text("https://game.example/?room=ABC"), "HTTPSG", "nothing to find")


func test_a_code_has_six_characters_of_the_alphabet() -> void:
	assert_true(RoomCode.is_valid("ABC234"))
	for wrong: String in ["", "ABC23", "ABC2345", "abc234", "ABC230", "ABC23I", "ABC 23"]:
		assert_false(RoomCode.is_valid(wrong), wrong)


func test_the_alphabet_leaves_out_lookalikes() -> void:
	for lookalike: String in "01ILO":
		assert_false(RoomCode.ALPHABET.contains(lookalike), lookalike)


func test_finds_the_code_in_a_link() -> void:
	assert_eq(RoomCode.from_query("?room=ABC234"), "ABC234")
	assert_eq(RoomCode.from_query("?x=1&room=abc234&y=2"), "ABC234")
	assert_eq(RoomCode.from_query(RoomCode.to_query("ABC234")), "ABC234")


func test_a_link_without_a_well_formed_code_has_none() -> void:
	for query: String in ["", "?", "?room", "?room=", "?room=ABC", "?bedroom=ABC234", "?room=%00"]:
		assert_eq(RoomCode.from_query(query), "", query)
