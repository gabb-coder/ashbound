class_name Hearing
extends Node
## The host's ears for a set of monsters (one per MonsterPacks): it hears
## every EventBus.noise_made, works out which of its monsters hear it and
## hands each of them a percept through its Perception. It never asks who
## made a sound.
##
## For each sound and each listening monster (its own and alive, on the
## host) it classifies the sound by its set's id with that monster's
## PerceptionSettings (NoiseRules), drops it before any ray when it is too
## far for the monster's head to hear even in the open, as keen as its ear is
## just then (NoiseEar.keenness), and drops it when
## that monster's ear has just heard the same set close by (NoiseEar). A sound
## in its lone_ids goes to the nearest listener only. What
## is left waits for the next physics tick, at most hearing_rays_per_tick of
## it: more than that and the oldest waiting is dropped. Each physics tick
## then casts one WORLD ray for each waiting sound, from where it was made
## (nudged noise_ray_offset towards the head, and up as far as for a player
## who hears it, source_lift) to the monster's head. Through something solid
## the sound carries only
## occluded_hearing_factor as far, judged on the same ray. A sound heard is
## placed off by up to NoiseRules.error_radius, by the monster's own ear, and
## delivered. Its time, as a sound is made and as it casts, counts towards
## MonsterBrain.think_usec.

## How sound gets past what is in its way, to players as to monsters.
const PROPAGATION: SoundPropagation = preload("res://src/audio/default_sound_propagation.tres")

## The monsters it listens for, as a Callable that returns them (an Array of
## Monster, such as EnemySync.get_monsters). Set with listen_for().
var listeners: Callable = func() -> Array[Monster]: return []
## Its ray budget (hearing_rays_per_tick). Each monster classifies, culls,
## occludes and misplaces by its own archetype's settings.
var settings: PerceptionSettings = PerceptionSettings.new()
## Rays it has cast so far, for tests and the cost probe.
var rays_cast: int = 0
## Sounds dropped so far because more waited than one tick's rays.
var dropped: int = 0

## Sounds waiting for their ray, oldest first.
var _waiting: Array[Heard] = []


## A sound one monster may hear, waiting for its ray.
class Heard:
	var perception: Perception
	var kind: Percept.Kind
	var sound_id: StringName
	## Where it was made, canonical.
	var position: Vector3
	## How far that is from the head, and how far the sound carries in the
	## open, m.
	var distance: float
	var reach: float
	## When it was heard, the host's tick stamp, s.
	var time: float


## Listens for the monsters `source` returns each time a sound is made.
func listen_for(source: Callable) -> void:
	listeners = source


func _enter_tree() -> void:
	EventBus.noise_made.connect(_on_noise_made)


func _exit_tree() -> void:
	EventBus.noise_made.disconnect(_on_noise_made)
	_waiting.clear()


func _physics_process(_delta: float) -> void:
	if _waiting.is_empty():
		return
	var started: int = Time.get_ticks_usec()
	var waiting: Array[Heard] = _waiting
	_waiting = []
	if not NetRole.is_host(self):
		return
	for heard: Heard in waiting:
		if is_instance_valid(heard.perception) and heard.perception.is_live():
			_judge(heard)
	MonsterBrain.think_usec += Time.get_ticks_usec() - started


## How many sounds wait for their ray.
func waiting_count() -> int:
	return _waiting.size()


func _on_noise_made(
	sound: SoundSet, world_position: Vector3, loudness: float, _maker_peer_id: int
) -> void:
	if sound == null or not NetRole.is_host(self):
		return
	var started: int = Time.get_ticks_usec()
	var found: Variant = listeners.call()
	# What it is to the monsters of one kind. Most of what is made near a
	# pack is its own paws, which none of them listens to: that is settled
	# once here, not by each.
	var rules: PerceptionSettings = null
	var kind: Percept.Kind = Percept.Kind.NONE
	var is_lone: bool = false
	var nearest: Perception = null
	var nearest_kind: Percept.Kind = Percept.Kind.NONE
	if found is Array:
		for node: Variant in found:
			var monster: Monster = node as Monster
			if monster == null or not is_instance_valid(monster):
				continue
			if monster.archetype.perception != rules:
				rules = monster.archetype.perception
				kind = NoiseRules.classify(sound, rules)
				is_lone = kind != Percept.Kind.NONE and rules.lone_ids.has(String(sound.id))
			if kind == Percept.Kind.NONE or not monster.is_inside_tree():
				continue
			var perception: Perception = Perception.of(monster)
			if perception == null or not perception.is_live():
				continue
			if not is_lone:
				_offer(perception, kind, sound, world_position, loudness)
			elif not monster.has_given_up() and (
				nearest == null or _off(perception, world_position) < _off(nearest, world_position)
			):
				nearest = perception
				nearest_kind = kind
	if nearest != null:
		_offer(nearest, nearest_kind, sound, world_position, loudness)
	MonsterBrain.think_usec += Time.get_ticks_usec() - started


## How far `perception`'s head is from `world_position` (canonical), m.
static func _off(perception: Perception, world_position: Vector3) -> float:
	return WorldOrigin.to_world(perception.head_position()).distance_to(world_position)


func _offer(
	perception: Perception, kind: Percept.Kind, sound: SoundSet, world_position: Vector3,
	loudness: float
) -> void:
	var rules: PerceptionSettings = perception.settings
	var head: Vector3 = WorldOrigin.to_world(perception.head_position())
	var distance: float = head.distance_to(world_position)
	var reach: float = NoiseRules.reach(sound, loudness, rules) * perception.ear.keenness
	if distance > reach:
		return
	if kind == Percept.Kind.CALL and distance < rules.own_call_distance:
		return
	var now: float = perception.now()
	if not perception.ear.admits(sound.id, world_position, now, rules):
		return
	var heard: Heard = Heard.new()
	heard.perception = perception
	heard.kind = kind
	heard.sound_id = sound.id
	heard.position = world_position
	heard.distance = distance
	heard.reach = reach
	heard.time = now
	_waiting.append(heard)
	while _waiting.size() > maxi(settings.hearing_rays_per_tick, 0):
		_waiting.pop_front()
		dropped += 1


## One ray: heard in the open, heard through something solid, or not heard.
func _judge(heard: Heard) -> void:
	var perception: Perception = heard.perception
	var rules: PerceptionSettings = perception.settings
	var head: Vector3 = perception.head_position()
	var source: Vector3 = WorldOrigin.to_local(heard.position)
	var start: Vector3 = source.move_toward(head, rules.noise_ray_offset)
	start += Vector3.UP * PROPAGATION.source_lift
	rays_cast += 1
	var space: PhysicsDirectSpaceState3D = perception.monster.get_world_3d().direct_space_state
	var blocked: bool = WorldRay.is_blocked(space, start, head)
	if blocked and heard.distance > NoiseRules.occluded_reach(heard.reach, rules):
		return
	var placed: Vector3 = heard.position + perception.ear.misplacement(heard.distance, rules)
	var percept: Percept = Percept.new(
		heard.kind, placed, heard.time, NoiseRules.certainty(heard.kind, rules)
	)
	percept.sound_id = heard.sound_id
	perception.hear(percept)
