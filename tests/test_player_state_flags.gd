extends GutTest
## Packing a player's stance and actions into the movement update.


func test_every_stance_survives_the_round_trip() -> void:
	for stance: PlayerStance.Kind in PlayerStance.Kind.values():
		var flags: int = PlayerStateFlags.pack(stance, true, false, false)
		assert_eq(PlayerStateFlags.stance_of(flags), stance)


func test_each_action_has_its_own_bit() -> void:
	var stand: PlayerStance.Kind = PlayerStance.Kind.STAND
	var grounded: int = PlayerStateFlags.pack(stand, true, false, false)
	var aiming: int = PlayerStateFlags.pack(stand, false, true, false)
	var reloading: int = PlayerStateFlags.pack(stand, false, false, true)
	assert_true(PlayerStateFlags.is_on_floor(grounded))
	assert_false(PlayerStateFlags.is_aiming(grounded) or PlayerStateFlags.is_reloading(grounded))
	assert_true(PlayerStateFlags.is_aiming(aiming))
	assert_false(PlayerStateFlags.is_on_floor(aiming) or PlayerStateFlags.is_reloading(aiming))
	assert_true(PlayerStateFlags.is_reloading(reloading))
	assert_false(PlayerStateFlags.is_on_floor(reloading) or PlayerStateFlags.is_aiming(reloading))
	var loosening: int = PlayerStateFlags.pack(stand, false, false, false, true)
	assert_eq(PlayerStateFlags.sanitize(loosening), PlayerStateFlags.WORKING_LOOSE)
	assert_true(PlayerStateFlags.is_working_loose(loosening))
	assert_false(PlayerStateFlags.is_working_loose(grounded | aiming | reloading))


func test_everything_together_reads_back() -> void:
	var flags: int = PlayerStateFlags.pack(PlayerStance.Kind.SLIDE, true, true, true)
	assert_eq(PlayerStateFlags.stance_of(flags), PlayerStance.Kind.SLIDE)
	assert_true(PlayerStateFlags.is_on_floor(flags))
	assert_true(PlayerStateFlags.is_aiming(flags))
	assert_true(PlayerStateFlags.is_reloading(flags))


func test_a_stance_that_does_not_exist_becomes_standing() -> void:
	var unknown: int = 0b111 | PlayerStateFlags.ON_FLOOR
	assert_eq(PlayerStateFlags.stance_of(unknown), PlayerStance.Kind.STAND)
	assert_true(PlayerStateFlags.is_on_floor(PlayerStateFlags.sanitize(unknown)))


func test_stray_bits_are_dropped() -> void:
	var noisy: int = PlayerStateFlags.pack(PlayerStance.Kind.CROUCH, true, false, false) | 0x7F00
	assert_eq(
		PlayerStateFlags.sanitize(noisy),
		PlayerStateFlags.pack(PlayerStance.Kind.CROUCH, true, false, false),
	)
	assert_eq(PlayerStateFlags.sanitize(-1) & ~PlayerStateFlags.ALL, 0)
