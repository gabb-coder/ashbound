extends RoomCase
## How long a room keeps its code and looks for newcomers.

const SHORT: float = 1.0

var _lease: RoomLease


func before_each() -> void:
	super()
	_lease = RoomLease.new(settings)
	_lease.take_grant(201, grant())
	_lease.open()


func test_takes_a_code_only_from_a_whole_reply() -> void:
	var lease: RoomLease = RoomLease.new(settings)
	assert_false(lease.take_grant(503, grant()))
	assert_false(lease.take_grant(201, {}))
	assert_false(lease.take_grant(201, grant("nope")))
	assert_false(lease.take_grant(201, grant(CODE, "")))
	assert_eq(lease.code, "")
	assert_true(lease.take_grant(200, grant()))
	assert_eq(lease.code, CODE)
	assert_eq(lease.token, TOKEN)
	assert_eq(lease.ice_servers, ICE_SERVERS)


func test_looks_less_often_the_longer_nobody_comes() -> void:
	assert_eq(_lease.poll_period(false, false), settings.poll_seconds)
	_lease.tick(settings.busy_seconds, false)
	assert_eq(_lease.poll_period(false, false), settings.idle_poll_seconds)
	_lease.tick(settings.drowsy_seconds - settings.busy_seconds, false)
	assert_eq(_lease.poll_period(false, false), settings.drowsy_poll_seconds)
	assert_eq(_lease.poll_period(true, false), settings.poll_seconds, "someone is linking up")
	_lease.player_joined()
	assert_eq(_lease.poll_period(false, false), settings.idle_poll_seconds)


func test_a_full_room_still_looks_and_hurries_when_a_seat_frees() -> void:
	assert_eq(_lease.poll_period(false, true), settings.idle_poll_seconds)
	_lease.tick(settings.drowsy_seconds, false)
	_lease.player_left()
	assert_eq(_lease.poll_period(false, false), settings.poll_seconds)


func test_is_over_when_nobody_has_joined_for_long() -> void:
	_lease.tick(settings.close_seconds - SHORT, false)
	assert_false(_lease.is_over())
	_lease.player_left()
	_lease.tick(SHORT, false)
	assert_true(_lease.is_over(), "leaving is not joining")
	_lease.open()
	assert_false(_lease.is_over(), "reopened")


func test_is_over_when_the_host_has_been_away_and_alone() -> void:
	_lease.tick(settings.hidden_alone_seconds - SHORT, true)
	_lease.tick(SHORT, false)
	_lease.tick(settings.hidden_alone_seconds - SHORT, true)
	assert_false(_lease.is_over(), "they looked in between")
	_lease.tick(SHORT, true)
	assert_true(_lease.is_over())


func test_renews_in_time() -> void:
	_lease.tick(settings.renew_seconds - SHORT, false)
	assert_false(_lease.needs_renewal())
	_lease.tick(SHORT, false)
	assert_true(_lease.needs_renewal())
	_lease.put_off_renewal()
	assert_false(_lease.needs_renewal())
	_lease.tick(settings.renew_retry_seconds, false)
	assert_true(_lease.needs_renewal())
	_lease.take_grant(200, grant())
	assert_false(_lease.needs_renewal())


func test_renews_a_short_lived_claim_sooner() -> void:
	var short_lived: Dictionary = grant()
	short_lived["lifetime"] = 600.0
	_lease.take_grant(200, short_lived)
	_lease.tick(300.0, false)
	assert_true(_lease.needs_renewal())
