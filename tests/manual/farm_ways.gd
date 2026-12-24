extends "res://tests/manual/farm_film_acre.gd"
## The three ways through the tile yard, played by one scripted player as
## well, or as badly, as a person might (farm_ways_plays.gd), and what each
## costs: a line `ways:` with the time, the rounds, the health lost and whether
## any animal hunted. The loose sheet bangs as it does in the chapter. Run it
## through farm_ways.sh; it takes farm_film_acre.gd's arguments and
## --skill=good|clumsy.

const Ways := preload("res://tests/manual/farm_ways_plays.gd")
const YARD: Rect2 = Rect2(-18.0, -14.0, 25.0, 16.0)
## They have left the yard so long after the ring, s: one in it then is back.
const SETTLES: float = 8.0

## When the water house rang, and how long after it one was back in the yard,
## and when the coat was reached, s; INF for never.
var rang_at: float = INF
var quiet_for: float = INF
var to_coat: float = INF
var _lost: float = 0.0
var _was: Dictionary[int, float] = {}
var _was_hunted: bool = false


func _init() -> void:
	_plays = Ways.new(self)
	options["skill"] = "good"
	options["until"] = "150"


func _physics_process(delta: float) -> void:
	super(delta)
	if get_player() == null or plays_from == INF:
		return
	for peer: int in [NetManager.local_player_id(), 2, 3, 4]:
		var now: float = Combat.player_health.get_health(peer)
		_lost += maxf(_was.get(peer, now) - now, 0.0)
		_was[peer] = now
	_was_hunted = _was_hunted or hunting() > 0
	var is_busy: bool = here().any(func(m: Monster) -> bool:
		var at: Vector3 = m.get_world_position() - MIDDLE
		return YARD.has_point(Vector2(at.x, at.z)) and not m.has_given_up())
	if rang_at < INF and quiet_for == INF and seconds > rang_at + SETTLES and is_busy:
		quiet_for = seconds - rang_at


func report() -> void:
	var left: int = here().filter(func(m: Monster) -> bool:
		return not m.has_given_up() and m.damageable.is_alive()).size()
	print("ways: %s %s seed %s time %.0f coat %.0f rounds %d lost %.0f hunted %s animals_left %d alive %s quiet %.0f" % [
		options["play"], options["skill"], options.get("seed", "1"), seconds - plays_from,
		to_coat, shots, _lost, _was_hunted, left, is_alive(), quiet_for])
