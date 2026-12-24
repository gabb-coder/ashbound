class_name StrikeJudge
extends Node
## Host: whether a monster's bite lands, and on whom. EnemySync's child
## (/root/Combat/Enemies/StrikeJudge), so it runs after EnemySync and before
## any scene node in each physics tick.
##
## A monster's STRIKE queues its bite in the first host tick whose pose stamp
## reaches the contact: the bite's sphere and the head it bites from, both
## canonical, at that moment. Every ALIVE, unprotected player whose
## host-drawn feet are within the archetype's strike_candidate_radius of the
## bite's centre is a candidate. The host's own player is judged at once,
## where it stands. A client's is judged where it stood when it saw the jaws
## close on its own screen: at the contact plus the age of the poses that
## client sees (LagCompensation.pose_age_for), looked up in the trail of
## positions it reported, once that reaches so far; if it does not within
## its LagCompensationSettings' strike_trail_wait of that view time (the
## report's own trip back), at its newest report. So a dodge the victim saw
## succeed is a miss, at any latency.
##
## A candidate is caught when the bite's sphere reaches its capsule
## (BiteGeometry: victim_capsule_radius round, as tall as its collider in its
## posture) and a WORLD ray from the head reaches the capsule's nearest
## point. Once every candidate is settled, only the nearest caught is hurt,
## through PlayerHealth: the attack's damage, from where the monster stood,
## named <archetype id>_<attack id> (&"ashmaw_lunge"). A candidate who
## leaves, or is no longer ALIVE or unprotected, while the bite waits is
## passed over. It forgets a player its EnemySync forgets (peer_forgotten).
## A STRIKE also asks it, each tick until its bite reaches someone, whether
## it has (touches): the body travels no further once it has.
##
## Its time counts towards MonsterBrain.think_usec. It logs nothing unless
## `debug` or EnemySync.debug is on (the monsters smoke).

## The group every player body is in.
const PLAYER_GROUP: StringName = &"players"

## Prints every bite queued, judged and dealt, and every player forgotten,
## as event= lines.
var debug: bool = false
## The trails and pose ages it judges by; left null, its EnemySync's, else
## Combat's.
var lag_compensation: LagCompensation
## Who is open to a bite, and who is hurt; left null, Combat's.
var player_health: PlayerHealth

var _pending: Array[PendingStrike] = []


func _ready() -> void:
	var sync: EnemySync = get_parent() as EnemySync
	if sync != null and not sync.peer_forgotten.is_connected(forget_peer):
		sync.peer_forgotten.connect(forget_peer)


func _physics_process(_delta: float) -> void:
	if not _pending.is_empty() and NetRole.is_host(self):
		var started: int = Time.get_ticks_usec()
		process(_lag().stamp())
		MonsterBrain.think_usec += Time.get_ticks_usec() - started


## Host: `monster`'s `attack` closed its jaws at `contact_time` (session s)
## on a sphere of `bite_radius` (m) round `bite_centre`, biting from
## `head_position`, both canonical, as the monster stood then. Its STRIKE
## calls this once, in the first tick whose pose stamp reaches the contact.
func queue(
	monster: Monster, attack: MonsterAttack, contact_time: float, bite_centre: Vector3,
	bite_radius: float, head_position: Vector3,
) -> void:
	if not NetRole.is_host(self) or monster == null or attack == null:
		return
	var archetype: MonsterArchetype = monster.archetype
	var strike: PendingStrike = PendingStrike.new()
	strike.monster_id = monster.get_target_id()
	strike.kind = StringName("%s_%s" % [archetype.id, attack.id])
	strike.damage = attack.damage
	strike.contact_time = contact_time
	strike.centre = bite_centre
	strike.bite_radius = bite_radius
	strike.head = head_position
	strike.source = monster.get_world_position()
	strike.trunk = strike.source + Vector3.UP * archetype.trunk_height
	strike.capsule_radius = archetype.victim_capsule_radius
	strike.world = monster.get_world_3d()
	for node: Node in get_tree().get_nodes_in_group(PLAYER_GROUP):
		var player: Player = node as Player
		if player == null or not _is_open(player.get_multiplayer_authority()):
			continue
		var feet: Vector3 = player.get_world_position()
		if feet.distance_to(bite_centre) > archetype.strike_candidate_radius:
			continue
		var victim: PendingStrike.Victim = PendingStrike.Victim.new(
			player.get_multiplayer_authority(), player
		)
		strike.victims.append(victim)
		if player.is_local():
			_judge(strike, victim, feet, _height_of(player))
		else:
			victim.view_time = contact_time + _lag().pose_age_for(victim.peer, contact_time)
	_log("event=strike_queued monster=%d kind=%s contact=%.3f candidates=%d" % [
		strike.monster_id, strike.kind, contact_time, strike.victims.size()
	])
	# Trails may already reach a victim's view; nothing is given up on yet.
	_advance(strike, -INF)
	if strike.is_settled():
		_finish(strike)
	else:
		_pending.append(strike)


## Host: judges every waiting victim it can at `now` (session s, this tick's
## stamp), and hurts the nearest caught of each bite that is settled. Runs
## each physics tick on its own; tests call it with times of their own.
func process(now: float) -> void:
	for strike: PendingStrike in _pending.duplicate():
		_advance(strike, now)
		if strike.is_settled():
			_pending.erase(strike)
			_finish(strike)


## Host: whether a bite of `bite_radius` (m) round `centre` (canonical)
## reaches any player open to a bite as this peer draws them now, as
## capsules of `capsule_radius` (m): a strike's body that has met its
## victim goes no further.
func touches(centre: Vector3, bite_radius: float, capsule_radius: float) -> bool:
	for node: Node in get_tree().get_nodes_in_group(PLAYER_GROUP):
		var player: Player = node as Player
		if player == null or not _is_open(player.get_multiplayer_authority()):
			continue
		var feet: Vector3 = player.get_world_position()
		if BiteGeometry.reaches(centre, bite_radius, feet, _height_of(player), capsule_radius):
			return true
	return false


## Player `peer` has left: they are passed over by every bite still waiting.
func forget_peer(peer: int) -> void:
	for strike: PendingStrike in _pending:
		for victim: PendingStrike.Victim in strike.victims:
			if victim.peer == peer:
				victim.outcome = PendingStrike.Outcome.PASSED_OVER
	_log("event=forget peer=%d from=strike_judge" % peer)


## Bites still waiting on a victim's report.
func pending_count() -> int:
	return _pending.size()


## Judges each waiting victim of `strike` whose view its trail now reaches,
## or, once strike_trail_wait has passed since that view by `now`, at its
## newest report.
func _advance(strike: PendingStrike, now: float) -> void:
	var wait: float = _lag().settings.strike_trail_wait
	var trails: PlayerTrails = _lag().trails
	for victim: PendingStrike.Victim in strike.victims:
		if victim.outcome != PendingStrike.Outcome.WAITING:
			continue
		if not _still_open(victim):
			victim.outcome = PendingStrike.Outcome.PASSED_OVER
			continue
		var newest: float = trails.newest_time(victim.peer)
		var reaches_view: bool = is_finite(newest) and newest >= victim.view_time
		if not reaches_view and not now >= victim.view_time + wait:
			continue
		if is_finite(newest):
			var at: float = victim.view_time if reaches_view else newest
			var sample: Dictionary = trails.sample(victim.peer, at)
			_judge(strike, victim, sample[PlayerTrails.FEET], sample[PlayerTrails.HEIGHT])
		else:
			# Never reported: where the host draws it is all there is.
			var player: Player = victim.player
			_judge(strike, victim, player.get_world_position(), _height_of(player))


## Whether `strike` caught `victim` standing on `feet` (canonical), as tall
## as `height` (m).
func _judge(
	strike: PendingStrike, victim: PendingStrike.Victim, feet: Vector3, height: float
) -> void:
	var radius: float = strike.capsule_radius
	victim.reach = BiteGeometry.reach(strike.centre, feet, height, radius)
	var caught: bool = victim.reach <= strike.bite_radius + radius
	if caught:
		caught = _in_sight(strike, BiteGeometry.surface_point(strike.centre, feet, height, radius))
	victim.outcome = PendingStrike.Outcome.CAUGHT if caught else PendingStrike.Outcome.MISSED
	_log("event=bite_judged monster=%d peer=%d view=%.3f caught=%s reach=%.3f" % [
		strike.monster_id, victim.peer, victim.view_time, caught, victim.reach
	])


## Whether nothing on the WORLD layer stands between the bite's head and
## `point` (canonical), nor between the head and the body it is on: a nose
## held to a wall can be through it.
func _in_sight(strike: PendingStrike, point: Vector3) -> bool:
	if strike.world == null:
		return false
	var space: PhysicsDirectSpaceState3D = strike.world.direct_space_state
	var head: Vector3 = WorldOrigin.to_local(strike.head)
	return not (
		WorldRay.is_blocked(space, WorldOrigin.to_local(strike.trunk), head)
		or WorldRay.is_blocked(space, head, WorldOrigin.to_local(point))
	)


## Hurts the nearest victim `strike` caught who is still open to it.
func _finish(strike: PendingStrike) -> void:
	for victim: PendingStrike.Victim in strike.caught_nearest_first():
		if not _still_open(victim):
			continue
		var landed: bool = _health().damage(victim.peer, strike.damage, strike.source, strike.kind)
		_log("event=bite monster=%d peer=%d kind=%s damage=%.1f landed=%s" % [
			strike.monster_id, victim.peer, strike.kind, strike.damage, landed
		])
		return


## Still here, ALIVE and unprotected.
func _still_open(victim: PendingStrike.Victim) -> bool:
	if not is_instance_valid(victim.player):
		return false
	var here: bool = victim.player.is_inside_tree() and not victim.player.is_queued_for_deletion()
	return here and _is_open(victim.peer)


func _is_open(peer: int) -> bool:
	var health: PlayerHealth = _health()
	return health.get_condition(peer) == PlayerCondition.Kind.ALIVE and not health.is_protected(peer)


## The collider height, m, of `player`'s posture as this peer draws it.
static func _height_of(player: Player) -> float:
	return PlayerStance.height_for(player.get_movement_state().stance, player.movement_settings)


func _lag() -> LagCompensation:
	if lag_compensation != null:
		return lag_compensation
	var sync: EnemySync = get_parent() as EnemySync
	if sync != null and sync.lag_compensation != null:
		return sync.lag_compensation
	return Combat.lag_compensation


func _health() -> PlayerHealth:
	return player_health if player_health != null else Combat.player_health


func _log(line: String) -> void:
	if debug or EnemySync.debug:
		print(line)
