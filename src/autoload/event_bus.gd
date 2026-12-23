extends Node
## Global signal hub for cross-system events.
##
## Systems emit and connect here instead of reaching into each other through
## node paths. Positions carried by these signals are canonical world
## coordinates (see WorldOrigin) unless a parameter says otherwise.

## The session roster gained a player. Fires on every peer.
@warning_ignore("unused_signal")
signal player_joined(peer_id: int)

## The session roster lost a player. Fires on every peer.
@warning_ignore("unused_signal")
signal player_left(peer_id: int)

## This peer started hosting, or finished connecting to a host.
@warning_ignore("unused_signal")
signal session_started

## This peer's session ended. `reason` is one of NetManager's END_* constants.
@warning_ignore("unused_signal")
signal session_ended(reason: StringName)

## Something changed about this peer's co-op room: `state` (RoomService.State),
## `code`, or what NetManager.rooms says about them. Browser build only.
@warning_ignore("unused_signal")
signal room_changed(state: int, code: String)

## On a client: nothing has come from the host for a while
## (HostPulse), or it has been heard again. A session
## that ends while the host is silent fires only session_ended.
@warning_ignore("unused_signal")
signal host_silent_changed(is_silent: bool)

## A menu started or stopped covering the game on this peer.
@warning_ignore("unused_signal")
signal menu_visibility_changed(is_open: bool)

## Something else on this peer asks for the menu to be opened.
@warning_ignore("unused_signal")
signal menu_requested

## This peer turned arcade hit feedback (damage numbers, target health
## numbers, kill banner) on or off. See GameState.arcade_feedback.
@warning_ignore("unused_signal")
signal arcade_feedback_changed(enabled: bool)

## The local origin moved. Listeners subtract `shift` from positions they hold
## in local space.
@warning_ignore("unused_signal")
signal world_origin_shifted(shift: Vector3)

## The local player took up a weapon. For the HUD; sent before its first
## ammo count.
@warning_ignore("unused_signal")
signal local_weapon_changed(display_name: String, magazine_size: int, reload_seconds: float)

## The local player's weapon ammo changed. For the HUD.
@warning_ignore("unused_signal")
signal local_ammo_changed(in_magazine: int, in_reserve: int)

## The local player's weapon started or finished reloading. For the HUD.
@warning_ignore("unused_signal")
signal local_reload_changed(is_reloading: bool)

## How the local player holds their weapon changed: `aim_amount` is 0 at the
## hip to 1 at the eye, `lowered_amount` 0 ready to 1 lowered. For the HUD.
@warning_ignore("unused_signal")
signal local_view_changed(aim_amount: float, lowered_amount: float)

## How accurate the local player's next shot is: the half-angle of the cone
## it scatters within, degrees. From the weapon's spread model, for the HUD.
@warning_ignore("unused_signal")
signal local_spread_changed(spread_degrees: float)

## The local player's weapon fired a round from `origin` (canonical) along
## `direction` at `fire_time` on the session clock. For telling other peers.
@warning_ignore("unused_signal")
signal local_shot_fired(origin: Vector3, direction: Vector3, fire_time: float)

## A round struck a surface at `world_position` (canonical) at `speed` m/s.
## `surface_id` is the SurfaceMaterial's id. For what the blow shakes; its
## sound is a noise_made of its own.
@warning_ignore("unused_signal")
signal surface_struck(world_position: Vector3, surface_id: StringName, speed: float)

## Something made a sound at `world_position` (canonical). Every peer raises
## the same ones from the same simulation state: the audio director plays
## them, and on the host enemies hear them, so the two cannot differ.
## `loudness` is 0 to 1 and scales both how loud `sound` plays and how far
## it carries (SoundSet.hearing_distance). `maker_peer_id` is the player
## whose body or weapon made it, 0 for anything else. Raise it through
## Sounds.make().
@warning_ignore("unused_signal")
signal noise_made(sound: SoundSet, world_position: Vector3, loudness: float, maker_peer_id: int)

## What was making `sound`, begun at `world_position` (canonical, exactly as
## its noise_made gave it), stopped before its end: the audio director fades
## it out. What heard it begin has heard it. Raise it through Sounds.cut().
@warning_ignore("unused_signal")
signal noise_cut(sound: SoundSet, world_position: Vector3)

## Host only: a report of player `peer_id`'s movement was refused, the first
## of those refused in a row. `reason` is a MovementJudge.Verdict. The player
## is sent back only if it goes on (MovementWatch).
@warning_ignore("unused_signal")
signal movement_refused(peer_id: int, reason: int)

## The ground under this peer became another world's: it joined a session
## (GameState.ground_seed). A client hears of it before it is told where
## anyone is in that world.
@warning_ignore("unused_signal")
signal ground_seed_changed(ground_seed: int)

## What is played here changed: `kind` is a GameState.WorldKind. A client
## hears of it before ground_seed_changed, and before any of the story.
@warning_ignore("unused_signal")
signal world_kind_changed(kind: int)

@warning_ignore("unused_signal")
signal chunk_loaded(chunk_coord: Vector2i)

@warning_ignore("unused_signal")
signal chunk_unloaded(chunk_coord: Vector2i)

# Player health. The host decides every change (PlayerHealth) and tells
# every peer, which then fires these, in the order PlayerHealth documents.
# Players have no Damageable: their hits are never a damage_dealt or an
# enemy_killed. Times are on the session clock, health is in hit points.

## Player `peer_id`'s health changed, or this peer first learnt it.
@warning_ignore("unused_signal")
signal player_health_changed(peer_id: int, health: float, max_health: float)

## Player `peer_id` was hit for `amount` hp from `source_position`
## (canonical). `kind` names what did it (an attack's id), for logs and the
## HUD. Fires after player_health_changed for the same hit.
@warning_ignore("unused_signal")
signal player_hurt(peer_id: int, amount: float, source_position: Vector3, kind: StringName)

## Player `peer_id`'s condition is now `condition` (PlayerCondition.Kind),
## or this peer first learnt it. `timer_ends_at`: when a DOWNED player
## bleeds out, a DEAD one respawns, or an ALIVE one's protection ends. Also
## fires, with the same condition, when the host shortens that timer.
@warning_ignore("unused_signal")
signal player_condition_changed(peer_id: int, condition: int, timer_ends_at: float)

## Player `peer_id` went down: their health reached 0. Fires after
## player_condition_changed for it. Not fired for a player who was already
## down when this peer joined.
@warning_ignore("unused_signal")
signal player_downed(peer_id: int)

## A downed player `peer_id` was revived. Fires after
## player_condition_changed for it.
@warning_ignore("unused_signal")
signal player_revived(peer_id: int)

## Player `peer_id` bled out and is dead until they respawn. Fires after
## player_condition_changed for it.
@warning_ignore("unused_signal")
signal player_died(peer_id: int)

## Dead player `peer_id` came back at `world_position` (canonical). Their own
## peer moves them there; the others see them snap. Fires before the
## player_condition_changed that makes them ALIVE.
@warning_ignore("unused_signal")
signal player_respawned(peer_id: int, world_position: Vector3)

## Player `reviver_peer_id` started reviving downed player `target_peer_id`
## at `started_at`, to be done at `ends_at`; reviver 0 (and times 0) means
## the revive stopped, finished or was refused to go on.
@warning_ignore("unused_signal")
signal revive_progress_changed(
	target_peer_id: int, reviver_peer_id: int, started_at: float, ends_at: float
)

## The downed player the local player could revive from where they stand
## changed: 0 for none. Local only, for the HUD's prompt.
@warning_ignore("unused_signal")
signal local_revive_target_changed(target_peer_id: int)

## The host confirmed a hit. Fires on every peer.
@warning_ignore("unused_signal")
signal damage_dealt(target_id: int, amount: float, hit_zone: StringName, attacker_peer_id: int)

@warning_ignore("unused_signal")
signal enemy_killed(enemy_id: int, killer_peer_id: int, world_position: Vector3)

## Enemy `enemy_id` (its Damageable's target id) of `kind` came into the
## world on this peer at `world_position` (canonical): spawned on the host,
## or made on a client at the host's word. A late joiner is told of each
## enemy already there, corpses included.
@warning_ignore("unused_signal")
signal enemy_spawned(enemy_id: int, kind: StringName, world_position: Vector3)

## Enemy `enemy_id` left the world on this peer: the host took it away (its
## corpse sank, its pack was reset), or its copy went as this peer's session
## started or ended. Every enemy_spawned on a peer is matched by one of these.
@warning_ignore("unused_signal")
signal enemy_despawned(enemy_id: int)

# The story. The host decides all of it (/root/Story) and tells every peer,
# which then fires these. Times are on the session clock, positions
# canonical. What was so before a scene was made is not told again: read
# Story as a node enters the tree.

## A fresh main scene is in place after Story.start_story(), continue_from()
## or start_free_roam(), or because the host left a story this peer goes on
## with alone. GameState.world_kind says which it is now.
@warning_ignore("unused_signal")
signal story_loaded

## `key` of Story.state is now `value`; null once it is no longer there. A
## guest gets one for each key that the host's word on joining changed.
@warning_ignore("unused_signal")
signal story_changed(key: StringName, value: Variant)

## The story went on to `step` of `chapter`. Fires after the story_changed
## of everything that changed with it.
@warning_ignore("unused_signal")
signal story_step_changed(chapter: StringName, step: StringName)

## Line `line_id` is said from `starts_at`, which may be some way off or, for
## one who joined late, long past. On a guest it waits for a clock to
## measure that by.
@warning_ignore("unused_signal")
signal story_line_started(line_id: StringName, starts_at: float)

## Hold `id` is now done by `peer_ids`, from `started_at` to `ends_at`.
## Nobody: it was let go. `completed`: it is finished, by those listed.
@warning_ignore("unused_signal")
signal story_hold_changed(
	id: StringName, peer_ids: PackedInt32Array, started_at: float, ends_at: float, completed: bool
)

## Player `peer_id` now carries lid `lid_id`; 0: it lies at `world_position`,
## turned to `yaw` (radians).
@warning_ignore("unused_signal")
signal story_carry_changed(lid_id: StringName, peer_id: int, world_position: Vector3, yaw: float)

## What the local player could hold E on from where they stand changed: &""
## for nothing. Local only, for the HUD's prompt.
@warning_ignore("unused_signal")
signal local_hold_target_changed(id: StringName)
