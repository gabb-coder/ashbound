class_name FarmWind
extends Node3D
## The wind that gets up over Cold Acre (cue `wind`): a bed of it all round
## the farm and on the way out, and gusts going by. It is worked out from the
## cue's moment alone, as the barn's roof is, so every peer has the same wind,
## one who joins late too, and nothing is sent.
##
## The bed is loops (LoopingSound): it lasts. A gust is a sound like any
## other and goes through Sounds.make(). Animals hear neither.

const CUE: StringName = &"wind"

@export var settings: FarmWindSettings
## When the roof bangs, which is when the wind blows.
@export var roof: RoofBangSettings
@export var gust_sound: SoundSet
## Holds the loops, and the places gusts go by.
@export var loops: Node3D
@export var gust_places: Node3D

var _strength: float = 0.0
## The moment the wind is counted from; INF while there is none.
var _counted_from: float = INF
## The bangs up to here have had their gust, s on the session clock.
var _gusts_until: float = 0.0
var _next_look: float = 0.0


func _process(delta: float) -> void:
	_next_look -= delta
	if _next_look <= 0.0:
		_look(NetManager.session_time(), _started_at(), settings.look_seconds - _next_look)
		_next_look = settings.look_seconds


func get_strength() -> float:
	return _strength


## How hard it blows at `now`, 0 to 1, when it got up at `started_at`, both s
## on the session clock. Pure.
static func strength_at(
	now: float, started_at: float, by: FarmWindSettings, bangs_by: RoofBangSettings
) -> float:
	if not is_finite(started_at) or now <= started_at:
		return 0.0
	var gust: float = 0.0
	var from: float = now - by.gust_dies_for
	for bang: Vector2 in RoofBang.between(from, now + by.gust_comes_before, started_at, true, bangs_by):
		var age: float = now - bang.x
		var share: float = (
			smoothstep(-by.gust_comes_before, 0.0, age) if age < 0.0
			else 1.0 - smoothstep(0.0, by.gust_dies_for, age)
		)
		gust = maxf(gust, share * bang.y)
	var risen: float = smoothstep(0.0, by.rises_for, now - started_at)
	return risen * lerpf(by.lull_strength, 1.0, gust)


func _look(now: float, started_at: float, passed: float) -> void:
	if started_at != _counted_from:
		_counted_from = started_at
		_gusts_until = now - settings.fresh_seconds
	if is_finite(started_at):
		_strength = strength_at(now, started_at, settings, roof)
		_make_gusts(now, started_at)
	else:
		_strength = move_toward(_strength, 0.0, passed / settings.ends_for)
	for loop: LoopingSound in loops.get_children():
		loop.level_db = lerpf(settings.quietest_db, settings.loudest_db, _strength)
		loop.pitch_semitones = lerpf(settings.lowest_semitones, settings.highest_semitones, _strength)
		loop.set_running(_strength > 0.0)


## One goes by ahead of the first bang of each gust, at each place in turn.
func _make_gusts(now: float, started_at: float) -> void:
	var to: float = now + settings.gust_comes_before
	# After a wait (a hidden window) the past is past.
	var from: float = maxf(_gusts_until, now - settings.fresh_seconds)
	for bang: Vector2 in RoofBang.between(from, to, started_at, true, roof):
		if not _is_first(bang.x, started_at):
			continue
		var place: Node3D = gust_places.get_child(floori(bang.x - started_at) % gust_places.get_child_count())
		Sounds.make(gust_sound, WorldOrigin.to_world(place.global_position), bang.y, 0, "a gust")
	_gusts_until = to


## Whether nothing banged just before the bang at `moment`.
func _is_first(moment: float, started_at: float) -> bool:
	# Short of the bang itself: a Vector2 does not hold its moment exactly.
	return RoofBang.between(
		moment - roof.first_lull * 0.9, moment - roof.shortest_gap * 0.5, started_at, true, roof
	).is_empty()


## INF while no wind blows, or this peer's clock is not set.
static func _started_at() -> float:
	var can_tell: bool = Story.is_active() and (Story.is_host() or NetManager.clock.is_synced())
	if not can_tell or Story.state.flag(StoryCue.flag_key(CUE)) != StoryCue.FIRED:
		return INF
	return Story.state.get_value(StoryCue.moment_key(CUE), INF)
