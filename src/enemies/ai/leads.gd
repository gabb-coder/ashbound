class_name Leads
extends RefCounted
## What a monster's brain makes of what it perceives: whom to hunt and what
## to look into. Pure: it reads a PerceptionMemory and percepts, never the
## scene. Points are canonical, times on Perception's clock (s).


## The player to hunt: of those `memory` has spotted and saw up (ALIVE), one
## in sight before one out of it, then the one last seen nearest `from`; 0
## for none. Those `can_reach` (a Callable taking a canonical point) says no
## to, where they were last seen, are left alone.
static func quarry(
	memory: PerceptionMemory, from: Vector3, can_reach: Callable = Callable()
) -> int:
	var best: PlayerMemory = null
	for peer: int in memory.spotted():
		var player: PlayerMemory = memory.get_player(peer)
		if player == null or player.seen_condition != PlayerCondition.Kind.ALIVE:
			continue
		if can_reach.is_valid() and not can_reach.call(player.seen_position):
			continue
		var better: bool = best == null or (player.visible and not best.visible)
		if not better and player.visible == best.visible:
			var nearer: float = player.seen_position.distance_to(from)
			better = nearer < best.seen_position.distance_to(from)
		if better:
			best = player
	return best.peer_id if best != null else 0


## What to look into: the first of `percepts` (sounds and hits just taken
## in, the most pressing first), else the player `memory` is most aware of
## without having spotted them, if it is aware enough to be suspicious, saw
## them after `since` and saw them up (ALIVE: a body that is down or dead is
## nothing to look into), as a PRESENCE where they were seen (its certainty
## the awareness); null for nothing.
static func lead(percepts: Array[Percept], memory: PerceptionMemory, since: float) -> Percept:
	if not percepts.is_empty():
		return percepts[0]
	var best: PlayerMemory = null
	for player: PlayerMemory in memory.players():
		if player.spotted or not player.is_suspicious() or not player.seen_at > since:
			continue
		if player.seen_condition != PlayerCondition.Kind.ALIVE:
			continue
		if best == null or player.awareness > best.awareness:
			best = player
	if best == null:
		return null
	return Percept.new(Percept.Kind.PRESENCE, best.seen_position, best.seen_at, best.awareness)


## `point`, or where a leash of `radius` m round `home` stops it on the way
## there, across the ground (its height kept).
static func leashed(point: Vector3, home: Vector3, radius: float) -> Vector3:
	var out: Vector3 = point - home
	out.y = 0.0
	if out.length() <= radius:
		return point
	var held: Vector3 = home + out.normalized() * radius
	return Vector3(held.x, point.y, held.z)
