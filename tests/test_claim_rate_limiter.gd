extends GutTest

const PEER: int = 2
const OTHER_PEER: int = 3
const SECONDS_PER_SHOT: float = 0.1

var _limiter: ClaimRateLimiter


func before_each() -> void:
	_limiter = ClaimRateLimiter.new()


func _allowed_at(time: float, attempts: int, peer_id: int = PEER) -> int:
	var allowed: int = 0
	for _attempt: int in attempts:
		if _limiter.allow(peer_id, SECONDS_PER_SHOT, time):
			allowed += 1
	return allowed


func test_allows_a_burst_then_refuses() -> void:
	assert_eq(_allowed_at(0.0, 10), int(ClaimRateLimiter.BURST_SHOTS))


func test_steady_fire_at_weapon_rate_is_always_allowed() -> void:
	for shot: int in 50:
		assert_true(_limiter.allow(PEER, SECONDS_PER_SHOT, shot * SECONDS_PER_SHOT))


func test_firing_at_double_rate_is_cut_to_about_the_weapon_rate() -> void:
	var allowed: int = 0
	for attempt: int in 100:
		if _limiter.allow(PEER, SECONDS_PER_SHOT, attempt * SECONDS_PER_SHOT / 2.0):
			allowed += 1
	assert_between(allowed, 50, 50 + int(ClaimRateLimiter.BURST_SHOTS))


func test_budget_refills_over_time_but_not_past_the_burst() -> void:
	_allowed_at(0.0, 10)
	assert_eq(_allowed_at(SECONDS_PER_SHOT * 2.0, 10), 2)
	assert_eq(_allowed_at(60.0, 10), int(ClaimRateLimiter.BURST_SHOTS))


func test_peers_have_separate_budgets() -> void:
	_allowed_at(0.0, 10)
	assert_eq(_allowed_at(0.0, 10, OTHER_PEER), int(ClaimRateLimiter.BURST_SHOTS))


func test_forget_restores_a_full_budget() -> void:
	_allowed_at(0.0, 10)
	_limiter.forget(PEER)
	assert_eq(_allowed_at(0.0, 10), int(ClaimRateLimiter.BURST_SHOTS))
