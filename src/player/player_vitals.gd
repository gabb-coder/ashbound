class_name PlayerVitals
extends RefCounted
## One player's condition and health, and the timers that move them on: the
## rules of being hurt, going down, bleeding out, being revived and
## respawning. Holds no scene references. Times are session seconds, health
## is hit points (hp), and every rule's numbers come from the
## PlayerHealthSettings passed in.

## What expire() returns when no timer fired.
const NO_CHANGE: int = -1

const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
const DOWNED: PlayerCondition.Kind = PlayerCondition.Kind.DOWNED
const DEAD: PlayerCondition.Kind = PlayerCondition.Kind.DEAD

var condition: PlayerCondition.Kind = ALIVE
## hp, 0 to `max_health`.
var health: float
## hp.
var max_health: float
## DOWNED: when the player bleeds out. DEAD: when they respawn. ALIVE: when
## their protection ends (in the past once it has). Session s.
var timer_ends_at: float = 0.0
## The peer reviving this player, 0 for none. Only ever set while DOWNED.
var reviver_peer_id: int = 0
## When the revive started and when it will be done, session s.
var revive_started_at: float = 0.0
var revive_ends_at: float = 0.0
## When the player last went down and last got up again, session s; -INF if
## it never has. Kept by whoever applies the host's word (note_change).
var down_since: float = -INF
var up_since: float = -INF


func _init(max_hp: float) -> void:
	max_health = max_hp
	health = max_hp


## An independent copy, to work out what a change would do without making it.
func copy() -> PlayerVitals:
	var made: PlayerVitals = PlayerVitals.new(max_health)
	made.set_state(condition, health, timer_ends_at)
	made.set_revive(reviver_peer_id, revive_started_at, revive_ends_at)
	return made


## Whether a hit of `amount` hp would land at `now`: only on a living,
## unprotected player, and only a real, positive amount.
func accepts(amount: float, now: float) -> bool:
	return condition == ALIVE and not is_protected(now) and is_finite(amount) and amount > 0.0


## Whether `amount` hp would do any good: only a living player is healed, and
## only one below full health.
func may_heal(amount: float) -> bool:
	return condition == ALIVE and health < max_health and is_finite(amount) and amount > 0.0


## Takes a hit of `amount` hp at `now`, if accepts() allows it. Returns true
## if it put the player down. `others_alive`: whether any other player is
## still up, which decides how long the player has for a revive.
func take(
	amount: float, now: float, others_alive: bool, settings: PlayerHealthSettings
) -> bool:
	if not accepts(amount, now):
		return false
	health = maxf(health - amount, 0.0)
	if health > 0.0:
		return false
	var bleed_out: float = (
		settings.bleed_out_seconds if others_alive else settings.solo_bleed_out_seconds
	)
	set_state(DOWNED, 0.0, now + bleed_out)
	return true


## True while a revive or a respawn still shields the player from damage.
func is_protected(now: float) -> bool:
	return condition == ALIVE and now < timer_ends_at


## Fires whichever timer is due at `now`. A revive done by then (and before
## the bleed-out) brings the player back; otherwise a downed player past
## their time dies, and a dead player past theirs respawns. Returns the new
## condition, or NO_CHANGE.
func expire(now: float, settings: PlayerHealthSettings) -> int:
	if condition == DOWNED:
		var revived: bool = is_being_revived() and revive_ends_at <= minf(now, timer_ends_at)
		if revived:
			revive(now, settings)
			return ALIVE
		if now >= timer_ends_at:
			set_state(DEAD, 0.0, now + settings.respawn_seconds)
			return DEAD
	elif condition == DEAD and now >= timer_ends_at:
		respawn(now, settings)
		return ALIVE
	return NO_CHANGE


## Up again with a share of full health, briefly protected.
func revive(now: float, settings: PlayerHealthSettings) -> void:
	var revived_health: float = max_health * settings.revived_health_share
	set_state(ALIVE, revived_health, now + settings.protection_seconds)


## Back at full health, briefly protected.
func respawn(now: float, settings: PlayerHealthSettings) -> void:
	set_state(ALIVE, max_health, now + settings.protection_seconds)


## Once nobody is up: cuts a downed player's time to at most
## `wipe_bleed_out_seconds` from `now`. Returns true if it was cut.
func shorten_for_wipe(now: float, settings: PlayerHealthSettings) -> bool:
	var latest: float = now + settings.wipe_bleed_out_seconds
	if condition != DOWNED or timer_ends_at <= latest:
		return false
	timer_ends_at = latest
	return true


## Records that the condition went from `before` to what it is now at `now`
## (session s), if that put the player down or let them up.
func note_change(before: PlayerCondition.Kind, now: float) -> void:
	if before == ALIVE and condition != ALIVE:
		down_since = now
	elif before != ALIVE and condition == ALIVE:
		up_since = now


## Whether the player was up, so could fire, at `time` (session s): before
## going down, or since getting up again.
func was_up_at(time: float) -> bool:
	if condition != ALIVE:
		return time < down_since
	return time >= up_since or time < down_since


func is_being_revived() -> bool:
	return reviver_peer_id != 0


## Sets what the host decided. Anything but DOWNED ends a revive.
func set_state(new_condition: PlayerCondition.Kind, new_health: float, ends_at: float) -> void:
	condition = new_condition
	health = clampf(new_health, 0.0, max_health)
	timer_ends_at = ends_at
	if condition != DOWNED:
		set_revive(0, 0.0, 0.0)


## `reviver` 0 means no revive; the times are then ignored.
func set_revive(reviver: int, started_at: float, ends_at: float) -> void:
	reviver_peer_id = reviver
	revive_started_at = started_at if reviver != 0 else 0.0
	revive_ends_at = ends_at if reviver != 0 else 0.0
