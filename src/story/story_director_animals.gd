class_name StoryDirectorAnimals
extends RefCounted
## The animals as StoryDirector deals with them, on the host: the StoryPacks
## of the yard and of every place away from it, found through their group in
## this story level, as one; and those that stand at a place of their own
## while the chapter there is played (StoryStandingPack).
##
## A chapter counts only the places it calls animals from or has them stand
## at: what is quiet, and who is still on the way. Sent home are all.

const ROSTER: FetcherRoster = preload("res://src/enemies/fetcher_roster.tres")

var _packs: Array[StoryPacks] = []
var _standing: Array[StoryStandingPack] = []
## Those of `_packs` and `_standing` that this chapter is about.
var _here: Array[StoryPacks] = []
var _standing_here: Array[StoryStandingPack] = []


## The animals under `level`; `told` hears what becomes of each
## (StoryPacks.report), `beaten` of each that gives up.
func _init(level: Node, told: Callable, beaten: Callable) -> void:
	for node: Node in level.get_tree().get_nodes_in_group(StoryPacks.GROUP):
		if level.is_ancestor_of(node):
			_packs.append(node)
	for node: Node in level.get_tree().get_nodes_in_group(StoryStandingPack.GROUP):
		if level.is_ancestor_of(node):
			_standing.append(node)
	for packs: StoryPacks in _packs:
		packs.report = told
		packs.gave_up.connect(beaten)


## A chapter begins, or goes on in a fresh scene (`is_under_way`), where the
## animals are at their spots again whoever is near.
func take_up(settings: StoryDirectorSettings, is_under_way: bool) -> void:
	for standing: StoryStandingPack in _standing_here:
		standing.stop()
	_here.clear()
	for site: StringName in _sites_of(settings):
		var living_there: Array[StoryPacks] = _packs.filter(
			func(packs: StoryPacks) -> bool: return packs.site == site)
		if living_there.is_empty():
			push_warning("No animals live at '%s' for the story to call (StoryPacks.site)" % site)
		_here.append_array(living_there)
	_standing_here = _standing.filter(func(standing: StoryStandingPack) -> bool:
		return standing.animals != null and settings.standing_at.has(standing.animals.site))
	for standing: StoryStandingPack in _standing_here:
		standing.start()
	if is_under_way:
		start_over()


## Everyone gets up again after all had fallen: so do they, whole.
func start_over() -> void:
	for standing: StoryStandingPack in _standing_here:
		standing.start_over()


## Calls `pack` to `ring_position`, canonical. False if nobody lives there.
func call_in(pack: StoryDirectorPack, ring_position: Vector3) -> bool:
	for packs: StoryPacks in _here:
		if packs.site != pack.site:
			continue
		var den: int = pack.den if pack.den >= 0 else ROSTER.den_of(pack.numbers[0])
		packs.call_pack(den, ring_position, pack.numbers, pack.health_share, pack.delay)
		return true
	return false


func send_home_all() -> void:
	for packs: StoryPacks in _packs:
		packs.send_home_all()


## The chapter is over: they go home, and none stands anywhere any more.
func end() -> void:
	for standing: StoryStandingPack in _standing_here:
		standing.stop()
	send_home_all()


## How many have been called and have yet to come.
func waiting_count() -> int:
	var waiting: int = 0
	for packs: StoryPacks in _here:
		waiting += packs.waiting_count()
	return waiting


func is_quiet() -> bool:
	return _here.all(func(packs: StoryPacks) -> bool: return packs.is_quiet())


## For how long it has been quiet everywhere, s; INF with no animals.
func quiet_for() -> float:
	var quiet: float = INF
	for packs: StoryPacks in _here:
		quiet = minf(quiet, packs.quiet_for())
	return quiet


## The places `settings` has animals at.
static func _sites_of(settings: StoryDirectorSettings) -> Array[StringName]:
	var sites: Array[StringName] = settings.standing_at.duplicate()
	for pack: StoryDirectorPack in settings.packs:
		if not sites.has(pack.site):
			sites.append(pack.site)
	return sites
