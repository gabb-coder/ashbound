extends StoryLevelCase
## The coat, the note and the supply box in co-op: held by a guest, as the
## host sees it; on the guest's own machine, which decides nothing; and for
## somebody who comes when it is over.

const GUEST: int = 77
const LINK_PORT: int = 47861


func after_each() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	super()


func _begin() -> void:
	Story.change({
		StoryState.CHAPTER: &"ch2", StoryState.STEP: &"tile_yard", &"note.tag": &"unread",
		&"coat": &"unseen", &"tin": &"silent",
	})


## From here on this machine is a guest's: its link is not the host's end.
func _become_guest() -> void:
	var link: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	assert_eq(link.create_client("127.0.0.1", LINK_PORT), OK)
	multiplayer.multiplayer_peer = link
	assert_false(Story.is_host())


func test_what_a_guest_holds_the_host_makes_so() -> void:
	_begin()
	_hold(&"look.coat", 1.5, [GUEST])
	_complete(&"look.coat", [GUEST])
	assert_eq(Story.state.flag(&"coat"), &"seen")
	assert_eq(_heard.count(&"coat_cloth"), 1)
	_hold(&"read.tag", 1.0, [GUEST])
	_complete(&"read.tag", [GUEST])
	assert_eq(Story.state.flag(&"note.tag"), &"read")
	assert_eq(_heard.count(&"note_paper"), 1)


func test_two_at_the_coat_make_it_seen_once() -> void:
	_begin()
	_complete(&"look.coat", [ME, GUEST])
	var revision: int = Story.state.revision
	_complete(&"look.coat", [GUEST])
	assert_eq(Story.state.revision, revision, "it had been seen")


func test_a_guests_machine_hears_it_and_changes_nothing() -> void:
	_begin()
	_become_guest()
	var before: Dictionary = Story.state.values.duplicate()
	for id: StringName in [&"look.coat", &"read.tag", &"dress.supply"]:
		_hold(id, 3.0, [GUEST])
		_complete(id, [GUEST])
	assert_eq(Story.state.values, before)
	for sound: StringName in [&"coat_cloth", &"note_paper", &"dress_wound"]:
		assert_eq(_heard.count(sound), 1, sound)


func test_who_comes_later_finds_it_done_and_hears_nothing_of_it() -> void:
	_begin()
	Story.change({&"coat": &"seen", &"note.tag": &"read"})
	_heard.clear()
	_enter_yard()
	assert_false((_level.get_holdable(&"look.coat").is_open_to as Callable).call(GUEST))
	assert_true((_level.get_holdable(&"read.tag").is_open_to as Callable).call(GUEST))
	assert_eq(_heard.count(&"coat_cloth"), 0)
	assert_eq(_heard.count(&"note_paper"), 0)
