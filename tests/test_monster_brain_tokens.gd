extends CombatCase
## A hunter's attack token, on the host, offline, on baked ground: it never
## winds up on a quarry it does not see, and gives an unused token back once
## the quarry is out of sight; none on a quarry it sees shielded (a
## respawn's protection), as its perception has it; and under steady fire a monster staggered in
## its windup still strikes within its stagger immunity, so it is never
## stagger-locked (design §4.8). The pure token rules are in
## test_pack_tokens.gd and test_pack_coordinator.gd.

## The quarry stands this far ahead, m: within token_max_distance, out of
## the attacks' reach, so a token is held a while before any windup.
const FAR_AHEAD: float = 7.0
## How long a test waits for a token, and watches after sight is lost, s.
const TOKEN_SECONDS: float = 3.0
const UNSEEN_SECONDS: float = 2.5
## How long a test waits for an attack to begin, s.
const ATTACK_SECONDS: float = 2.0
## Steady fire on its body from the quarry after the stagger: a light hit
## this often, hp and s, that keeps its poise from coming back.
const STEADY_HIT: float = 1.0
const STEADY_EVERY: float = 0.3
const THROAT: StringName = &"throat"
const BODY: StringName = &"body"
## A body hit that breaks the poise on its own (× the body's 0.6), hp.
const BODY_BLOW: float = 140.0
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
## A shield (as after a respawn) that outlasts the test's wait, s; and the
## quarry's health meanwhile, hp.
const SHIELD_SECONDS: float = 60.0
const FULL_HEALTH: float = 100.0


func test_a_token_holder_does_not_wind_up_on_a_quarry_out_of_sight() -> void:
	var monster: Monster = await _engaged(FAR_AHEAD)
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var brain: MonsterBrain = _brain(monster)
	var holds: Callable = func() -> bool: return brain.coordinator.token_peer(brain.id) == PEER
	await _frames_until(holds, _ticks(TOKEN_SECONDS))
	assert_eq(brain.coordinator.token_peer(brain.id), PEER, "a token was granted")
	assert_ne(monster.state, WINDUP, "out of reach: no windup yet")
	# The quarry goes out of its sight, as behind cover, and stays put.
	victim.remove_from_group(Player.GROUP)
	var memory: PlayerMemory = brain.perception.memory_of(PEER)
	var wound_up_unseen: bool = false
	for frame: int in _ticks(UNSEEN_SECONDS):
		await get_tree().physics_frame
		if monster.state == WINDUP and memory != null and not memory.visible:
			wound_up_unseen = true
	assert_false(wound_up_unseen, "no windup on a quarry out of sight")
	assert_eq(brain.coordinator.token_peer(brain.id), 0, "its token went back")
	assert_false(released.is_empty(), "given back")
	if not released.is_empty():
		assert_false(released[0][3] as bool, "unused")


func test_it_does_not_wind_up_on_a_quarry_it_sees_shielded() -> void:
	var monster: Monster = await _engaged(FAR_AHEAD)
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	# Shielded while it is still too far off to attack, as after a respawn.
	var roster: VitalsRoster = Combat.player_health._roster
	var shielded_until: float = NetManager.session_time() + SHIELD_SECONDS
	roster.take_condition(PEER, ALIVE, FULL_HEALTH, shielded_until, true)
	assert_false(await _until_in(monster, WINDUP, ATTACK_SECONDS), "no windup while shielded")
	roster.take_condition(PEER, ALIVE, FULL_HEALTH, NetManager.session_time(), true)
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "one once the shield is gone")


func test_staggered_in_its_windup_by_a_rifle_throat_hit_it_strikes_while_immune() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var throat: Hitbox = monster.hitboxes.get_hitbox(MonsterPose.THROAT)
	var seconds: float = monster.archetype.light_stagger_seconds
	await _strikes_under_fire(monster, RIFLE.damage * throat.damage_multiplier, THROAT, seconds)


func test_staggered_in_its_windup_by_a_broken_poise_it_strikes_while_immune() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	await _strikes_under_fire(monster, BODY_BLOW, BODY, monster.archetype.heavy_stagger_seconds)


## Waits for `monster`'s windup, staggers it with an `amount` hp hit on
## `zone`, then keeps up steady fire on its body: it must strike before its
## stagger (`stagger_seconds`) and the immunity after it are over.
func _strikes_under_fire(
	monster: Monster, amount: float, zone: StringName, stagger_seconds: float
) -> void:
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "it attacks")
	_hit(monster, amount, zone)
	assert_true(await _until_in(monster, STAGGER, 0.2), "staggered in its windup")
	var staggered_at: float = monster.state_started_at
	var immune: float = stagger_seconds + monster.archetype.stagger_immunity_seconds
	var since_hit: float = 0.0
	var struck_at: float = NAN
	for frame: int in _ticks(immune):
		await get_tree().physics_frame
		since_hit += _tick()
		if since_hit >= STEADY_EVERY:
			since_hit = 0.0
			_hit(monster, STEADY_HIT, BODY)
		if monster.state == STRIKE:
			struck_at = monster.state_started_at
			break
	gut.p("Struck %.3f s after the stagger began; immune for %.3f s" % [
		struck_at - staggered_at, immune
	])
	assert_false(is_nan(struck_at), "it struck under steady fire")
	assert_lt(struck_at - staggered_at, immune, "while still immune: never stagger-locked")


## A hit from the quarry's rifle: the round goes from them to `monster`.
func _hit(monster: Monster, amount: float, zone: StringName) -> void:
	var health: Damageable = monster.damageable
	var along: Vector3 = monster.get_world_position() - victim.get_world_position()
	along.y = 0.0
	health.take_hit(amount, zone, along.normalized(), health.health - amount)


func _tick() -> float:
	return 1.0 / Engine.physics_ticks_per_second
