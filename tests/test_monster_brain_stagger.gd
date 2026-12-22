extends CombatCase
## How hits knock a monster about on the host, offline, on baked ground: a
## throat hit before a windup's commit staggers it lightly, its token going
## back as it does, and while it is immune afterwards no hit staggers it
## again though the damage lands; a throat hit after the commit changes
## nothing; and a hit that breaks its poise staggers it heavily, sliding it
## away from the hit, and it then looks into where the hit came from. A
## rifle's throat hit in a windup staggers it lightly though it breaks the
## poise, and heavily elsewhere; only a throat hit in a windup staggers
## lightly; and the moment a hit met the monster (a claim's rewound pose)
## decides whether it came before the commit, not when it arrived. The
## poise sums are in test_monster_poise.gd.

const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")

## A throat hit too light to break the poise, and one that would (× the
## throat's 2.0 against 80), hp.
const LIGHT_HIT: float = 5.0
const BREAKING_HIT: float = 41.0
## A body hit that breaks the poise on its own (× the body's 0.6), hp.
const BODY_BLOW: float = 140.0
const THROAT: StringName = &"throat"
const BODY: StringName = &"body"
## How long a test waits for an attack to begin, s, and for a hit to tell.
const ATTACK_SECONDS: float = 2.0
const TELL_FRAMES: int = 3
## Slack on how far the heavy stagger slides it, m.
const SLIDE_SLACK: float = 0.05
## The heavy stagger test's monster faces this way, radians: its root's
## space is not the world's.
const TURNED: float = PI * 0.5
## A rewound hit met the windup's pose this far in, s: before the commit.
const EARLY_IN: float = 0.1


func _tick() -> float:
	return 1.0 / Engine.physics_ticks_per_second


func test_a_throat_hit_before_the_commit_staggers_lightly_and_immunity_blocks_more() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var lunge: MonsterAttack = monster.archetype.get_attack(LUNGE)
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "it attacks")
	_hit(monster, LIGHT_HIT, THROAT, Vector3.RIGHT)
	assert_true(await _until_in(monster, STAGGER, lunge.commit_at), "it is staggered")
	var windup: float = _started(monster, WINDUP)
	var stagger: Array = _last(monster, STAGGER)
	assert_lt(stagger[3] - windup, lunge.commit_at, "before the commit")
	assert_eq(stagger[2], MonsterStateId.STAGGER_LIGHT, "lightly")
	var across: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, -monster.motor.facing)
	assert_almost_eq(stagger[1] as Vector3, across, Vector3.ONE * EXACT, "along the hit, root space")
	assert_eq(released.size(), 1, "its token went back")
	if released.size() == 1:
		assert_almost_eq(released[0][2] as float, stagger[3] as float, EXACT, "as it was staggered")
	await _frames_until(func() -> bool: return monster.state != STAGGER, _ticks(1.0))
	var seconds: float = monster.archetype.light_stagger_seconds
	var took: float = monster.state_started_at - stagger[3]
	assert_between(took, seconds - EXACT, seconds + _tick() + EXACT, "for light_stagger_seconds")
	assert_eq(monster.state, HUNT, "then hunts")
	# Immune now: another windup, a throat hit that would break its poise too.
	assert_true(_brain(monster).begin_attack(LUNGE, PEER))
	var health: float = monster.damageable.health
	_hit(monster, BREAKING_HIT, THROAT, Vector3.RIGHT)
	await wait_physics_frames(TELL_FRAMES)
	assert_eq(monster.state, WINDUP, "no stagger of any kind while immune")
	assert_eq(monster.damageable.health, health - BREAKING_HIT, "but the damage lands")


func test_a_throat_hit_after_the_commit_changes_nothing() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "it attacks")
	var windup: WindupState = _brain(monster).current_state() as WindupState
	await _frames_until(windup.is_locked, _ticks(1.0))
	assert_true(windup.is_locked(), "committed")
	# A hit between ticks is stamped with the tick before; this one is a
	# tick past the commit (which lies on a tick, so not at it).
	await get_tree().physics_frame
	await get_tree().physics_frame
	_hit(monster, LIGHT_HIT, THROAT, Vector3.RIGHT)
	await _frames_until(func() -> bool: return monster.state != WINDUP, _ticks(1.0))
	assert_eq(monster.state, STRIKE, "it strikes all the same")
	assert_true(_last(monster, STAGGER).is_empty(), "never staggered")


func test_a_broken_poise_staggers_it_heavily_away_from_the_hit() -> void:
	var monster: Monster = _brainy(STAND_AT, TURNED)
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	assert_eq(monster.state, MonsterStateId.Id.ROAM, "standing, sniffing")
	assert_almost_eq(monster.motor.facing, TURNED, EXACT, "facing −X")
	var stood: Vector3 = monster.get_world_position()
	_hit(monster, BODY_BLOW, BODY, Vector3.RIGHT)
	await wait_physics_frames(TELL_FRAMES)
	assert_eq(monster.state, STAGGER, "knocked off its feet")
	var stagger: Array = _last(monster, STAGGER)
	assert_eq(stagger[2], MonsterStateId.STAGGER_HEAVY, "heavily")
	var across: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, -monster.motor.facing)
	assert_almost_eq(stagger[1] as Vector3, across, Vector3.ONE * EXACT, "along the hit, root space")
	await _frames_until(func() -> bool: return monster.state != STAGGER, _ticks(2.0))
	var seconds: float = monster.archetype.heavy_stagger_seconds
	var took: float = monster.state_started_at - stagger[3]
	assert_between(took, seconds - EXACT, seconds + _tick() + EXACT, "for heavy_stagger_seconds")
	var slid: Vector3 = monster.get_world_position() - stood
	gut.p("Slid (%.3f, %.3f) m" % [slid.x, slid.z])
	var slide: float = monster.archetype.heavy_stagger_slide
	assert_almost_eq(slid.x, slide, SLIDE_SLACK, "away from the hit, as far as authored")
	assert_almost_eq(slid.z, 0.0, SLIDE_SLACK, "and only that way")
	assert_eq(monster.state, MonsterStateId.Id.INVESTIGATE, "then looks into it")
	assert_eq(monster.state_aux, Percept.Kind.HIT)
	assert_lt(monster.state_param.x, stood.x, "where the round came from")


func test_a_rifle_throat_hit_in_a_windup_staggers_lightly_though_it_breaks_the_poise() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var throat: float = _rifle_throat(monster)
	var scale: float = monster.archetype.zone_poise_scale[THROAT]
	assert_gt(throat * scale, monster.archetype.poise, "it would break the poise")
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "it attacks")
	_hit(monster, throat, THROAT, Vector3.RIGHT)
	await wait_physics_frames(TELL_FRAMES)
	assert_eq(monster.state, STAGGER, "staggered")
	assert_eq(monster.state_aux, MonsterStateId.STAGGER_LIGHT, "lightly: the telegraph's answer")


func test_a_rifle_throat_hit_outside_a_windup_staggers_heavily() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	_hit(monster, _rifle_throat(monster), THROAT, Vector3.RIGHT)
	await wait_physics_frames(TELL_FRAMES)
	assert_eq(monster.state, STAGGER, "knocked off its feet")
	assert_eq(monster.state_aux, MonsterStateId.STAGGER_HEAVY, "heavily")


func test_a_body_hit_before_the_commit_does_not_stagger_lightly() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "it attacks")
	_hit(monster, LIGHT_HIT, BODY, Vector3.RIGHT)
	await wait_physics_frames(TELL_FRAMES)
	assert_eq(monster.state, WINDUP, "only the throat staggers a windup")


func test_a_throat_hit_early_in_a_strike_does_not_stagger_it() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	assert_true(await _until_in(monster, STRIKE, ATTACK_SECONDS * 2.0), "it strikes")
	_hit(monster, LIGHT_HIT, THROAT, Vector3.RIGHT)
	await wait_physics_frames(TELL_FRAMES)
	assert_eq(monster.state, STRIKE, "only a windup is staggered lightly")
	assert_true(_last(monster, STAGGER).is_empty(), "never staggered")


func test_a_claim_that_met_the_windup_before_its_commit_staggers_though_it_came_after() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "it attacks")
	var windup: WindupState = _brain(monster).current_state() as WindupState
	await _frames_until(windup.is_locked, _ticks(1.0))
	assert_true(windup.is_locked(), "committed by the time the claim comes in")
	_hit(monster, LIGHT_HIT, THROAT, Vector3.RIGHT, _started(monster, WINDUP) + EARLY_IN)
	await wait_physics_frames(TELL_FRAMES)
	assert_eq(monster.state, STAGGER, "the round met it before the commit")
	assert_eq(monster.state_aux, MonsterStateId.STAGGER_LIGHT)


func test_a_claim_that_met_the_pose_before_the_windup_does_not_stagger_it() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "it attacks")
	_hit(monster, LIGHT_HIT, THROAT, Vector3.RIGHT, _started(monster, WINDUP) - EARLY_IN)
	await wait_physics_frames(TELL_FRAMES)
	assert_eq(monster.state, WINDUP, "the round met it before it began to wind up")


## A rifle round's damage on the throat, hp: its damage × the hitbox's.
func _rifle_throat(monster: Monster) -> float:
	return RIFLE.damage * monster.hitboxes.get_hitbox(MonsterPose.THROAT).damage_multiplier


## A hit taken as the host's Combat lands it; `met_at` is when the round met
## the pose it was judged on (a claim's), NAN for a hit that does not say.
func _hit(
	monster: Monster, amount: float, zone: StringName, direction: Vector3, met_at: float = NAN
) -> void:
	var health: Damageable = monster.damageable
	health.hit_met_at = met_at
	health.take_hit(amount, zone, direction, health.health - amount)
	health.hit_met_at = NAN
