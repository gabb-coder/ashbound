class_name RoofBang
extends RefCounted
## When the barn's roof bangs, and how hard: worked out from one moment in
## the story's state, so that every peer, one who joins late too, has the
## same roof at the same time and nothing is sent. Pure. What looks like
## chance is a table of whole numbers.

## Shares of 1000 (chance), used in turn and from the start again.
const CHANCE: Array[int] = [
	412, 87, 933, 640, 215, 778, 501, 26, 868, 349, 694, 152, 985, 437, 590, 268,
	721, 63, 814, 376, 549, 907, 131, 662, 298, 843, 480, 9, 755, 194, 616,
]
const CHANCES: float = 1000.0
## Nobody asks about a wind older than this, s.
const LONGEST: float = 7200.0


## The bangs after `from` and up to `to`: Vector2(when, how hard 0 to 1), in
## order. `started_at` is the moment the sheet came loose or the wind got up
## (`is_storm`). All s on the session clock.
static func between(
	from: float, to: float, started_at: float, is_storm: bool, settings: RoofBangSettings
) -> Array[Vector2]:
	var bangs: Array[Vector2] = []
	var is_told: bool = is_finite(from) and is_finite(to) and is_finite(started_at)
	if not is_told or to <= from or to < started_at or from > started_at + LONGEST:
		return bangs
	if is_storm:
		_in_wind(bangs, from, to, started_at, settings)
	elif settings.calm_every > 0.0:
		var number: int = maxi(floori((from - started_at) / settings.calm_every), 0)
		var at: float = started_at + number * settings.calm_every
		while at <= to:
			if at > from:
				bangs.append(Vector2(at, settings.calm_strength))
			number += 1
			at = started_at + number * settings.calm_every
	return bangs


static func _in_wind(
	bangs: Array[Vector2], from: float, to: float, started_at: float, settings: RoofBangSettings
) -> void:
	var at: float = 0.0
	var gust: int = 0
	var used: int = 0
	while started_at + at <= to:
		var count: int = settings.least_bangs + floori(
			_chance(gust * 7 + 3) * (settings.most_bangs - settings.least_bangs + 1)
		)
		for bang: int in count:
			var moment: float = started_at + at
			if moment > from and moment <= to:
				bangs.append(
					Vector2(moment, lerpf(settings.least_strength, 1.0, _chance(used * 5 + 1)))
				)
			if bang < count - 1:
				at += lerpf(settings.shortest_gap, settings.longest_gap, _chance(used))
			used += 1
		var grown: float = clampf(at / maxf(settings.lull_grows_for, 0.001), 0.0, 1.0)
		at += maxf(lerpf(settings.first_lull, settings.last_lull, grown), 0.1)
		gust += 1


static func _chance(index: int) -> float:
	return CHANCE[index % CHANCE.size()] / CHANCES
