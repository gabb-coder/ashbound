class_name PackCueAnswer
extends RefCounted
## How one called animal answers its PackCue, for StoryPacks on the host: one
## that is not there is brought in out of sight, one lying beaten gets up, and
## one about its own business goes to look into what it heard.

var _packs: StoryPacks
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(packs: StoryPacks) -> void:
	_packs = packs


## Whether `monster`, still there, could answer `cue` now: a beaten one not
## while it is being knocked about or lying down (YieldState.rouse).
func rouse(monster: Monster, cue: PackCue, container: MonsterPacks) -> bool:
	if not monster.has_given_up():
		if monster.state == MonsterStateId.Id.ROAM:
			_send(monster, cue)
		return true
	if not YieldState.rouse(monster, cue.heard_by(monster, _rng)):
		return false
	var health: float = monster.archetype.max_health * cue.health_share
	container.enemy_sync().set_health(monster, health)
	_packs.report.call(cue.number, StoryPacks.MET)
	return true


func bring_in(cue: PackCue, container: MonsterPacks) -> void:
	var watch: PackCueWatch = PackCueWatch.new(_packs.settings, container)
	var at: Vector3 = watch.place_for(cue.den_index, cue.ring_position)
	if not at.is_finite():
		push_warning("Animal %d has no way to %s" % [cue.number, cue.ring_position])
		return
	var facing: float = MonsterMotor.yaw_of(cue.ring_position - at)
	var health: float = container.archetype.max_health * cue.health_share
	var monster: Monster = container.spawn_here(cue.den_index, at, facing, cue.number, health)
	if monster == null:
		return
	_packs.adopt(cue.number, monster, _packs.site != &"")
	_send(monster, cue)
	_packs.report.call(cue.number, StoryPacks.MET)


## `monster`, called by `cue`, goes to look into what it heard.
func _send(monster: Monster, cue: PackCue) -> void:
	var heard_at: Vector3 = cue.heard_by(monster, _rng)
	monster.set_state(MonsterStateId.Id.INVESTIGATE, heard_at, Percept.Kind.THREAT)
