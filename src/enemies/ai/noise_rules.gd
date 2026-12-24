class_name NoiseRules
extends RefCounted
## What a monster makes of a sound: what kind of sound it is, how far off it
## hears it, how surely, and how badly it may misplace it. Pure: only the
## sound set and the monster's PerceptionSettings decide, never who made it.
##
## By its set's id a sound is a packmate's call (call_ids), the pack's own
## noise and not listened to (ignore_prefixes, unless a call), a lure
## (lure_prefixes), a threat (threat_prefixes) or a sound of someone about
## (everything else). A set too slight to give anyone away (hearing_radius 0)
## is never heard.


## The kind of percept `sound` is: CALL, THREAT, PRESENCE, or NONE for one
## not listened to.
static func classify(sound: SoundSet, settings: PerceptionSettings) -> Percept.Kind:
	if sound == null or sound.hearing_radius <= 0.0:
		return Percept.Kind.NONE
	var id: String = String(sound.id)
	if settings.call_ids.has(id):
		return Percept.Kind.CALL
	if _starts_with_any(id, settings.ignore_prefixes):
		return Percept.Kind.NONE
	if _starts_with_any(id, settings.lure_prefixes):
		return Percept.Kind.LURE
	if _starts_with_any(id, settings.threat_prefixes):
		return Percept.Kind.THREAT
	return Percept.Kind.PRESENCE


## How far off `sound` at `loudness` (0 to 1) is heard in the open, m.
static func reach(sound: SoundSet, loudness: float, settings: PerceptionSettings) -> float:
	return sound.hearing_distance(loudness) * settings.hearing_scale


## How far off a sound heard in the open at `open_reach` m is heard through
## something solid, m.
static func occluded_reach(open_reach: float, settings: PerceptionSettings) -> float:
	return open_reach * settings.occluded_hearing_factor


## How sure it is of where a sound of `kind` came from, 0 to 1.
static func certainty(kind: Percept.Kind, settings: PerceptionSettings) -> float:
	match kind:
		Percept.Kind.THREAT, Percept.Kind.LURE:
			return settings.threat_certainty
		Percept.Kind.CALL:
			return settings.call_certainty
		Percept.Kind.PRESENCE:
			return settings.presence_certainty
	return 0.0


## The furthest it may misplace a sound `distance` m from its head, m.
static func error_radius(distance: float, settings: PerceptionSettings) -> float:
	return maxf(settings.localization_error_min, settings.localization_error_fraction * distance)


## How far off it places a sound `distance` m away this time: a point drawn
## evenly from the disc on the ground of radius error_radius, from `rng`.
static func misplacement(
	distance: float, rng: RandomNumberGenerator, settings: PerceptionSettings
) -> Vector3:
	var radius: float = error_radius(distance, settings) * sqrt(rng.randf())
	var angle: float = rng.randf() * TAU
	return Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)


static func _starts_with_any(id: String, prefixes: PackedStringArray) -> bool:
	for prefix: String in prefixes:
		if not prefix.is_empty() and id.begins_with(prefix):
			return true
	return false
