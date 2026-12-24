class_name MonsterFoley
extends Node
## Everything heard of a monster, on every peer, raised through Sounds, and
## the dust its paws throw up with the sound of it. It
## has no timers: paws and breath come from the figure as they are drawn,
## and the rest from the states every peer is told, at the moment each is
## shown there.
##
## A state that reaches a peer too late (a slow link, or a late joiner's
## first word of it) is shown without its sound. The breath in before an
## attack is stricter: it must stop dead on the commit, so it is skipped if
## it would run even a little past it, and it is broken off when the attack
## is: a breath that ran on and stopped would tell of a commit that never came.

## The figure whose paws and breath these are.
@export var figure: MonsterFigure

var _monster: Monster
var _sounds: MonsterSounds
## Sounds due part-way into the state it is in: the jaws at the contact, the
## corpse as it starts to sink. A new state drops them.
var _due: Array[Due] = []
## Strides taken since it entered the state it is in.
var _strides: int = 0
## The breath in it is taking, where it began (canonical) and when it ends
## by itself, host session s.
var _breath_in: SoundSet
var _breath_in_at: Vector3 = Vector3.ZERO
var _breath_in_ends: float = -INF
## Strokes heard since it began to dig.
var _strokes: int = 0


## One sound still to come in this state.
class Due:
	extends RefCounted
	var sound: SoundSet
	## Host moment, session s.
	var at: float
	var what: String

	func _init(new_sound: SoundSet, when: float, named: String) -> void:
		sound = new_sound
		at = when
		what = named


func _ready() -> void:
	_monster = get_parent() as Monster
	_sounds = _monster.archetype.sounds
	if _sounds == null:
		# Each sound it lacks is then reported as it is missed.
		_sounds = MonsterSounds.new()
	_monster.state_entered.connect(_on_state_entered)
	figure.paw_landed.connect(_on_paw_landed)
	figure.breathed_out.connect(_on_breathed_out)
	figure.strode.connect(_on_strode)
	figure.skidded.connect(func() -> void: _make(_sounds.skid, 1.0, "skidding"))


## After the monster, its parent, has been posed for this tick.
func _physics_process(_delta: float) -> void:
	while not _due.is_empty() and _due[0].at <= _monster.pose_time:
		var due: Due = _due.pop_front()
		if _monster.pose_time - due.at <= _monster.archetype.late_sound_tolerance:
			_make(due.sound, 1.0, due.what)
	_hear_digging()


func _on_state_entered(
	state: int, started_at: float, _param: Vector3, aux: int, late_by: float
) -> void:
	_due.clear()
	if _breath_in != null and started_at < _breath_in_ends:
		Sounds.cut(_breath_in, _breath_in_at)
	_breath_in = null
	_strides = 0
	_strokes = 0
	var archetype: MonsterArchetype = _monster.archetype
	var attack: MonsterAttack = archetype.get_attack(aux)
	if state == MonsterStateId.Id.DEAD:
		var sinks_at: float = started_at + archetype.corpse_seconds
		_due.append(Due.new(_sounds.sink, sinks_at, "sinking"))
	elif state == MonsterStateId.Id.STRIKE and attack != null:
		_due.append(Due.new(attack.contact_sound, started_at + attack.contact_at, "biting"))
	elif state == MonsterStateId.Id.YIELD and aux == MonsterStateId.YIELD_LYING:
		_due.append(Due.new(archetype.settle_sound, started_at + archetype.lie_down_seconds, "settling"))
	var tolerance: float = archetype.late_sound_tolerance
	if state == MonsterStateId.Id.WINDUP:
		tolerance = archetype.timed_sound_tolerance
	if late_by > tolerance:
		return
	match state:
		MonsterStateId.Id.INVESTIGATE:
			_make(_sounds.huff, 1.0, "noticing something")
		MonsterStateId.Id.HOWL:
			_make(_sounds.howl, 1.0, "howling")
		MonsterStateId.Id.WINDUP:
			if attack != null:
				_breath_in = attack.telegraph_sound
				_breath_in_at = _head()
				_breath_in_ends = started_at + attack.commit_at
				_make(_breath_in, 1.0, "winding up")
		MonsterStateId.Id.STRIKE:
			if attack != null:
				_make(attack.strike_sound, attack.strike_loudness, "striking")
		MonsterStateId.Id.STAGGER:
			var heavy: bool = aux == MonsterStateId.STAGGER_HEAVY
			_make(_sounds.hurt, 1.0 if heavy else _sounds.light_hurt_loudness, "staggering")
		MonsterStateId.Id.YIELD:
			var rising: bool = aux == MonsterStateId.YIELD_RISING
			_make(_sounds.huff, _sounds.yield_huff_loudness, "getting up" if rising else "giving up")
		MonsterStateId.Id.DEAD:
			_make(_sounds.death, 1.0, "dying")


func _on_paw_landed(at: Vector3, surface: SurfaceMaterial, speed: float) -> void:
	if surface == null:
		return
	var share: float = clampf(speed / maxf(_monster.archetype.run_speed, 0.01), 0.0, 1.0)
	var loudness: float = lerpf(_sounds.step_quietest, _sounds.step_loudest, share)
	var soft: bool = _sounds.soft_surfaces.has(surface.id)
	var sound: SoundSet = _sounds.step if soft else _sounds.step_hard
	Sounds.make(sound, at, loudness, 0, "a monster's paw")


func _on_breathed_out(exertion: float) -> void:
	_make(
		_sounds.breath, lerpf(_sounds.breath_quietest, _sounds.breath_loudest, exertion),
		"breathing"
	)


func _on_strode() -> void:
	_strides += 1
	var archetype: MonsterArchetype = _monster.archetype
	if _monster.state == MonsterStateId.Id.SEARCH:
		if _strides % archetype.strides_per_huff_search == 0:
			_make(_sounds.huff, _sounds.search_huff_loudness, "searching")
	elif _monster.state == MonsterStateId.Id.YIELD:
		if _strides % archetype.strides_per_huff_yield == 0:
			_make(_sounds.huff, _sounds.yield_huff_loudness, "limping home")


## Each stroke of its paws as it meets the wall. Those that a peer only learns
## of late are not made up for.
func _hear_digging() -> void:
	var dig: DigSettings = _monster.archetype.dig
	if (
		dig == null or _monster.state != MonsterStateId.Id.DIG
		or _monster.state_aux != MonsterStateId.DIG_DIGGING
	):
		return
	var t: float = _monster.pose_time - _monster.state_started_at
	var struck: int = DigMotion.struck_by(dig, t)
	if struck <= _strokes:
		return
	_strokes = struck
	var tolerance: float = _monster.archetype.late_sound_tolerance
	if DigMotion.struck_by(dig, t - tolerance) < struck:
		var at: Vector3 = _monster.state_param + Vector3.UP * dig.paw_lift
		Sounds.make(dig.sound, at, dig.loudness, 0, "a monster digging")
		_throw_up_dust(dig)


## Out from the foot of the wall, half as steeply as it goes.
func _throw_up_dust(dig: DigSettings) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var foot: Vector3 = WorldOrigin.to_local(_monster.state_param)
	if (
		dig.dust == null or camera == null
		or camera.global_position.distance_to(foot) > dig.dust_within
	):
		return
	var out: Vector3 = (_monster.global_position - foot).slide(Vector3.UP).normalized()
	var burst: ImpactBurst = dig.dust.instantiate()
	burst.strength = dig.dust_share
	get_tree().root.add_child(burst)
	var way: Quaternion = Quaternion(Vector3.UP, (Vector3.UP * 2.0 + out).normalized())
	burst.global_transform = Transform3D(Basis(way), foot + out * dig.dust_out)


## From the head: it is the voice, or the jaws, or near enough.
func _make(sound: SoundSet, loudness: float, what: String) -> void:
	Sounds.make(sound, _head(), loudness, 0, "a monster " + what)


## Where its head is, canonical.
func _head() -> Vector3:
	return WorldOrigin.to_world(
		_monster.hitboxes.get_hitbox(MonsterPose.HEAD).global_position
	)
