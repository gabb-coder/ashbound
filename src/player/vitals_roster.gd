class_name VitalsRoster
extends RefCounted
## Every player's vitals as this peer knows them, keyed by peer id, what
## this peer raises when the host changes one, and who may revive whom.
## PlayerHealth keeps one on every peer; only what the host decides goes
## into it. Each sound is made by the player it is about (a revive's by the
## reviver), at their last known position (GameState).
##
## In order, a hit raises its hurt sound, player_health_changed,
## player_hurt, then player_condition_changed and player_downed if it put
## them down (the fall is heard from the body's foley as it meets the
## ground). A condition change raises player_condition_changed,
## player_revived or player_died, then player_health_changed. A respawn
## raises player_respawned, player_condition_changed, player_health_changed.
## A revive starting raises its sound, then revive_progress_changed.

const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
const DOWNED: PlayerCondition.Kind = PlayerCondition.Kind.DOWNED
const DEAD: PlayerCondition.Kind = PlayerCondition.Kind.DEAD

var settings: PlayerHealthSettings

var _entries: Dictionary[int, PlayerVitals] = {}


func _init(health_settings: PlayerHealthSettings) -> void:
	settings = health_settings


## The entry for `peer_id`, or null.
func get_vitals(peer_id: int) -> PlayerVitals:
	return _entries.get(peer_id)


## Peer ids with an entry, ascending, so every peer goes through them alike.
func get_peer_ids() -> Array[int]:
	var ids: Array[int] = _entries.keys()
	ids.sort()
	return ids


func erase(peer_id: int) -> void:
	_entries.erase(peer_id)


## Whether any player but `except_peer_id` is ALIVE.
func anyone_alive(except_peer_id: int) -> bool:
	for peer_id: int in _entries:
		if peer_id != except_peer_id and _entries[peer_id].condition == ALIVE:
			return true
	return false


## The player `peer_id` is reviving, 0 for none.
func revive_target_of(peer_id: int) -> int:
	for target_id: int in get_peer_ids():
		if peer_id != 0 and _entries[target_id].reviver_peer_id == peer_id:
			return target_id
	return 0


## Whether `reviver_peer_id` may start reviving `target_peer_id`: an ALIVE
## reviver within reach of a DOWNED target, not themselves, and neither of
## them in a revive already.
func may_start_revive(reviver_peer_id: int, target_peer_id: int) -> bool:
	var target: PlayerVitals = get_vitals(target_peer_id)
	return (
		target != null and reviver_peer_id != target_peer_id
		and not target.is_being_revived() and revive_target_of(reviver_peer_id) == 0
		and _revive_allowed(reviver_peer_id, target_peer_id)
	)


## Whether the revive of `target_peer_id` under way may go on: its reviver
## still ALIVE and within reach, the target still DOWNED. True when there is
## no revive.
func revive_holds(target_peer_id: int) -> bool:
	var target: PlayerVitals = get_vitals(target_peer_id)
	if target == null or not target.is_being_revived():
		return true
	return _revive_allowed(target.reviver_peer_id, target_peer_id)


## Forgets everyone, then learns each of `peer_ids` as ALIVE at full health.
func reset(peer_ids: Array[int]) -> void:
	_entries.clear()
	for peer_id: int in peer_ids:
		take_condition(peer_id, ALIVE, settings.max_health, 0.0, true)


## A hit of `amount` hp from `source_position` (canonical) left player
## `peer_id` at `health_after` and in `condition`.
func take_hit(
	peer_id: int, amount: float, health_after: float, condition: int, timer_ends_at: float,
	source_position: Vector3, kind: StringName,
) -> void:
	if not _is_condition(condition):
		return
	var vitals: PlayerVitals = _entry(peer_id)
	var before: PlayerCondition.Kind = vitals.condition
	var changed: bool = condition != before
	var downed: bool = changed and condition == DOWNED
	vitals.set_state(condition as PlayerCondition.Kind, health_after, timer_ends_at)
	vitals.note_change(before, NetManager.session_time())
	_sound(settings.hurt_sound, peer_id, settings.hurt_loudness(amount), "a player being hurt")
	EventBus.player_health_changed.emit(peer_id, vitals.health, vitals.max_health)
	EventBus.player_hurt.emit(peer_id, amount, source_position, kind)
	if changed:
		EventBus.player_condition_changed.emit(peer_id, condition, timer_ends_at)
	if downed:
		EventBus.player_downed.emit(peer_id)


## Player `peer_id` is now in `condition`. `learnt`: this peer is only
## finding out (it joined, or the session started), so nobody revives or
## dies for it.
func take_condition(
	peer_id: int, condition: int, health: float, timer_ends_at: float, learnt: bool
) -> void:
	if not _is_condition(condition):
		return
	var vitals: PlayerVitals = _entry(peer_id)
	var before: PlayerCondition.Kind = vitals.condition
	vitals.set_state(condition as PlayerCondition.Kind, health, timer_ends_at)
	vitals.note_change(before, NetManager.session_time())
	EventBus.player_condition_changed.emit(peer_id, condition, timer_ends_at)
	if not learnt and before == DOWNED and condition == ALIVE:
		EventBus.player_revived.emit(peer_id)
	elif not learnt and before != DEAD and condition == DEAD:
		EventBus.player_died.emit(peer_id)
	EventBus.player_health_changed.emit(peer_id, vitals.health, vitals.max_health)


## Player `peer_id` came back at `world_position` (canonical), protected
## until `protected_until`.
func take_respawn(
	peer_id: int, world_position: Vector3, health: float, protected_until: float
) -> void:
	var vitals: PlayerVitals = _entry(peer_id)
	var before: PlayerCondition.Kind = vitals.condition
	vitals.set_state(ALIVE, health, protected_until)
	vitals.note_change(before, NetManager.session_time())
	EventBus.player_respawned.emit(peer_id, world_position)
	EventBus.player_condition_changed.emit(peer_id, ALIVE, protected_until)
	EventBus.player_health_changed.emit(peer_id, vitals.health, vitals.max_health)


## `reviver_peer_id` 0 ends the revive. Raised even for a target that has
## left, so the reviver's own view lets go of it.
func take_revive_progress(
	target_peer_id: int, reviver_peer_id: int, started_at: float, ends_at: float
) -> void:
	var vitals: PlayerVitals = _entries.get(target_peer_id)
	if vitals != null:
		vitals.set_revive(reviver_peer_id, started_at, ends_at)
	if reviver_peer_id != 0:
		_sound(settings.revive_sound, reviver_peer_id, settings.revive_loudness, "a revive")
	EventBus.revive_progress_changed.emit(target_peer_id, reviver_peer_id, started_at, ends_at)


## What player `peer_id`'s entry already was when this peer joined: learnt,
## so it raises no sound and nothing goes down, revives or dies for it.
func take_catch_up(
	peer_id: int, condition: int, health: float, timer_ends_at: float, reviver_peer_id: int,
	revive_started_at: float, revive_ends_at: float,
) -> void:
	if not _is_condition(condition):
		return
	take_condition(peer_id, condition, health, timer_ends_at, true)
	if reviver_peer_id == 0:
		return
	_entries[peer_id].set_revive(reviver_peer_id, revive_started_at, revive_ends_at)
	EventBus.revive_progress_changed.emit(
		peer_id, reviver_peer_id, revive_started_at, revive_ends_at
	)


## Where the host brings dead player `peer_id` back, canonical m: the point
## (the story's, or the settings') for its place in the sorted roster
## (GameState), or the next one with nobody else within `respawn_clearance`
## of it, as this peer last heard where players are.
func respawn_point(peer_id: int) -> Vector3:
	var first: int = maxi(GameState.get_player_ids().find(peer_id), 0)
	for index: int in range(first, first + _entries.size()):
		if not _anyone_near(_point(index), peer_id):
			return _point(index)
	return _point(first)


func _point(index: int) -> Vector3:
	var in_story: Vector3 = StoryStarts.wake(index)
	return in_story if in_story.is_finite() else settings.respawn_point(index)


func _entry(peer_id: int) -> PlayerVitals:
	if not _entries.has(peer_id):
		_entries[peer_id] = PlayerVitals.new(settings.max_health)
	return _entries[peer_id]


func _revive_allowed(reviver_peer_id: int, target_peer_id: int) -> bool:
	var reviver: PlayerVitals = get_vitals(reviver_peer_id)
	var target: PlayerVitals = get_vitals(target_peer_id)
	return (
		reviver != null and target != null and reviver.condition == ALIVE
		and target.condition == DOWNED and _within_reach(reviver_peer_id, target_peer_id)
	)


## Feet to feet, from where this peer last heard both players were.
func _within_reach(reviver_peer_id: int, target_peer_id: int) -> bool:
	if not GameState.has_player_position(reviver_peer_id):
		return false
	if not GameState.has_player_position(target_peer_id):
		return false
	var reviver_at: Vector3 = GameState.get_player_position(reviver_peer_id)
	var distance: float = reviver_at.distance_to(GameState.get_player_position(target_peer_id))
	return distance <= settings.revive_range + settings.revive_tolerance


func _anyone_near(point: Vector3, except_peer_id: int) -> bool:
	for peer_id: int in _entries:
		if peer_id == except_peer_id or not GameState.has_player_position(peer_id):
			continue
		if GameState.get_player_position(peer_id).distance_to(point) < settings.respawn_clearance:
			return true
	return false


func _is_condition(value: int) -> bool:
	return value >= 0 and value < PlayerCondition.Kind.size()


func _sound(sound: SoundSet, peer_id: int, loudness: float, what: String) -> void:
	Sounds.make(sound, GameState.get_player_position(peer_id), loudness, peer_id, what)
