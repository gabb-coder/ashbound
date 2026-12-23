extends GutTest
## The kill feed: who killed what, the victim named by its display name.

const HUD_SCENE: PackedScene = preload("res://src/ui/hud.tscn")
const DUMMY_SCENE: PackedScene = preload("res://src/enemies/target_dummy.tscn")

var _hud: CanvasLayer
var _feed: HudKillFeed


func before_each() -> void:
	GameState.menu_open = false
	_hud = HUD_SCENE.instantiate()
	add_child_autofree(_hud)
	_feed = _hud.get_node("Root/KillFeed")


func after_each() -> void:
	GameState.menu_open = false
	GameState.arcade_feedback = false
	GameState.reset()


func _local_id() -> int:
	return NetManager.local_peer_id()


## Adds a second player, listed as P2, and returns their id.
func _add_other_player() -> int:
	var other: int = _local_id() + 41
	GameState.add_player(_local_id())
	GameState.add_player(other)
	return other


func _ashmaw() -> Damageable:
	var beast: Node3D = TargetFixtures.target({&"throat": 2.5, &"head": 1.0}, "ASHMAW")
	add_child_autofree(beast)
	return TargetFixtures.damageable_of(beast)


func test_kill_feed_lists_own_kills_without_a_banner_by_default() -> void:
	GameState.add_player(_local_id())
	EventBus.enemy_killed.emit(1, _local_id(), Vector3.ZERO)
	assert_false(_feed.is_showing_banner(), "the banner is arcade feedback")
	assert_eq(
		_feed.get_line_texts(),
		PackedStringArray([HudKillFeed.OWN_LINE_FORMAT % HudKillFeed.UNKNOWN_VICTIM])
	)


func test_kill_feed_banners_own_kills_and_lists_everyones() -> void:
	GameState.arcade_feedback = true
	var other: int = _add_other_player()

	EventBus.enemy_killed.emit(1, other, Vector3.ZERO)
	assert_false(_feed.is_showing_banner())
	assert_eq(
		_feed.get_line_texts(),
		PackedStringArray([HudKillFeed.OTHER_LINE_FORMAT % ["P2", HudKillFeed.UNKNOWN_VICTIM]])
	)

	EventBus.enemy_killed.emit(1, _local_id(), Vector3.ZERO)
	assert_true(_feed.is_showing_banner())
	assert_eq(_feed.get_line_texts().size(), 2)
	assert_eq(
		_feed.get_line_texts()[1], HudKillFeed.OWN_LINE_FORMAT % HudKillFeed.UNKNOWN_VICTIM
	)

	for _kill: int in _feed.max_lines + 3:
		EventBus.enemy_killed.emit(1, other, Vector3.ZERO)
	assert_eq(_feed.get_line_texts().size(), _feed.max_lines)


func test_a_dummy_kill_reads_as_it_always_has() -> void:
	var other: int = _add_other_player()
	var dummy: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(dummy)
	var target_id: int = (dummy.get_node("Damageable") as Damageable).target_id
	EventBus.enemy_killed.emit(target_id, _local_id(), Vector3.ZERO)
	EventBus.enemy_killed.emit(target_id, other, Vector3.ZERO)
	assert_eq(_feed.get_line_texts(), PackedStringArray(["YOU  ›  TARGET", "P2  ›  TARGET"]))


func test_names_the_victim_by_its_display_name() -> void:
	var other: int = _add_other_player()
	var target_id: int = _ashmaw().target_id
	EventBus.enemy_killed.emit(target_id, _local_id(), Vector3.ZERO)
	EventBus.enemy_killed.emit(target_id, other, Vector3.ZERO)
	assert_eq(_feed.get_line_texts(), PackedStringArray(["YOU  ›  ASHMAW", "P2  ›  ASHMAW"]))


## Combat announces the kill while the victim is still registered, so the
## feed can still look its name up.
func test_a_kill_made_through_combat_names_its_victim() -> void:
	var ashmaw: Damageable = _ashmaw()
	Combat.damage_target(ashmaw.target_id, ashmaw.max_health, &"throat", _local_id())
	assert_false(ashmaw.is_alive())
	assert_eq(_feed.get_line_texts(), PackedStringArray(["YOU  ›  ASHMAW"]))


func test_a_victim_this_peer_does_not_know_is_a_target() -> void:
	var beast: Node3D = TargetFixtures.target({&"throat": 2.5}, "ASHMAW")
	add_child(beast)
	var gone_id: int = TargetFixtures.damageable_of(beast).target_id
	beast.free()
	EventBus.enemy_killed.emit(gone_id, _local_id(), Vector3.ZERO)
	assert_eq(_feed.get_line_texts(), PackedStringArray(["YOU  ›  TARGET"]))


## A real monster, spawned by EnemySync into a container and killed through
## Combat: the kill is announced with who made it and where, and the feed
## names the monster by its archetype.
func test_a_monster_killed_through_combat_is_announced_and_named() -> void:
	GameState.add_player(_local_id())
	var packs: MonsterPacks = MonsterPacks.new()
	add_child_autofree(packs)
	var at: Vector3 = Vector3(3.0, 0.0, -7.0)
	var monster: Monster = Combat.enemies.spawn(&"ashmaw", 0, at, 0.0)
	var id: int = monster.get_target_id()
	watch_signals(EventBus)
	Combat.damage_target(id, monster.damageable.max_health, &"throat", _local_id())
	assert_false(monster.damageable.is_alive())
	assert_signal_emitted_with_parameters(EventBus, "enemy_killed", [id, _local_id(), at])
	assert_eq(_feed.get_line_texts(), PackedStringArray(["YOU  ›  ASHMAW"]))


## A Standing Man that goes down by itself is no kill.
func test_what_nobody_killed_is_not_listed() -> void:
	GameState.arcade_feedback = true
	GameState.add_player(_local_id())
	EventBus.enemy_killed.emit(_ashmaw().target_id, HudKillFeed.NOBODY, Vector3.ZERO)
	assert_eq(_feed.get_line_texts().size(), 0)
	assert_false(_feed.is_showing_banner())
