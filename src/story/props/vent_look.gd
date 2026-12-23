class_name VentLook
extends RefCounted
## What a vent looks and sounds like, worked out from what the story says of
## it and nothing else, so that everything about it agrees and every peer,
## also one that has just come, has the same. Pure.
##
## Light, glow, sparks and smoke are shares of an open vent's.

## The glow of the ground, how far out it reaches, and the light above it.
var heat: float = 1.0
var reach: float = 1.0
var light: float = 1.0
var sparks: float = 1.0
var smoke: float = 1.0
## How big the smoke stands, against an open vent's.
var plume: float = 1.0
## The fire's sound against an open vent's, dB and semitones.
var fire_db: float = 0.0
var fire_semitones: float = 0.0


## `flag` is the vent's (StoryState.LID_*), `packed` how much of the edge is
## packed (0 to 1), `since` the seconds since the flag last changed (INF: long
## ago), and `flares` whether it flares up before it dies.
static func of(
	flag: StringName, packed: float, since: float, flares: bool, feel: StoryFeel
) -> VentLook:
	match flag:
		StoryState.LID_SET:
			return _under_lid(packed, feel)
		StoryState.LID_LIDDED:
			return _flaring(since, feel) if flares else _dying(since, feel)
	return VentLook.new()


## Whether a sealed vent is still changing `since` s after it was sealed.
static func is_dying(since: float, flares: bool, feel: StoryFeel) -> bool:
	return since < (feel.flare_seconds() if flares else feel.die_seconds)


## Goes `share` (0 to 1) of the way to `to`.
func ease_to(to: VentLook, share: float) -> void:
	for property: StringName in [
		&"heat", &"reach", &"light", &"sparks", &"smoke", &"plume", &"fire_db", &"fire_semitones",
	]:
		set(property, lerpf(get(property), to.get(property), share))


static func _under_lid(packed: float, feel: StoryFeel) -> VentLook:
	var look: VentLook = VentLook.new()
	look.heat = lerpf(feel.set_heat, feel.packed_heat, packed)
	look.reach = lerpf(feel.set_reach, feel.packed_reach, packed)
	look.light = lerpf(feel.set_light, feel.packed_light, packed)
	look.sparks = lerpf(feel.set_sparks, 0.0, packed)
	look.smoke = lerpf(feel.set_smoke, 0.0, packed)
	look.fire_db = lerpf(feel.fire_set_db, feel.fire_packed_db, packed)
	look.fire_semitones = feel.fire_set_semitones
	return look


static func _dying(since: float, feel: StoryFeel) -> VentLook:
	var left: float = clampf(1.0 - since / feel.die_seconds, 0.0, 1.0)
	return _burning(_under_lid(1.0, feel), left * left, feel)


## Up to its peak as if someone had stoked it, there for a while, and out.
static func _flaring(since: float, feel: StoryFeel) -> VentLook:
	var look: VentLook = _under_lid(1.0, feel)
	var up: float = smoothstep(0.0, feel.flare_up_seconds, since)
	var falling_for: float = since - feel.flare_up_seconds - feel.flare_hold_seconds
	var left: float = clampf(1.0 - falling_for / feel.flare_down_seconds, 0.0, 1.0)
	look.heat = lerpf(look.heat, feel.flare_peak, up)
	look.light = lerpf(look.light, feel.flare_peak, up)
	look.reach = lerpf(look.reach, feel.flare_reach, up)
	look.sparks = up
	look.fire_db = lerpf(look.fire_db, 0.0, up)
	return _burning(look, left * left, feel)


## `look` with `left` (0 to 1) of its fire left.
static func _burning(look: VentLook, left: float, feel: StoryFeel) -> VentLook:
	look.heat *= left
	look.light *= left
	look.sparks *= left
	look.smoke *= left
	look.fire_db = lerpf(feel.fire_silent_db, look.fire_db, left)
	return look
