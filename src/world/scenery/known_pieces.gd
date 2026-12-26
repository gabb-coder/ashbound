class_name KnownPieces
extends RefCounted
## The pieces of the places of one world (SceneryPlan.pieces) that somebody has
## asked for: whoever draws one from afar and whoever plans its chunk soon after
## want the same.

## So many places are remembered at least, and never more than twice as many.
const REMEMBERED: int = 48

var _recent: Dictionary[ScenerySite, SitePieces] = {}
var _older: Dictionary[ScenerySite, SitePieces] = {}


## The work on `site`, as far as anybody has got with it. Whoever is given its
## pieces does not change them.
func of(site: ScenerySite) -> SitePieces:
	if _recent.has(site):
		return _recent[site]
	if _recent.size() >= REMEMBERED:
		_older = _recent
		_recent = {}
	var work: SitePieces = _older.get(site)
	if work == null:
		work = SitePieces.new(site)
	_recent[site] = work
	return work
