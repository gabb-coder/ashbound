class_name SceneryTime
extends RefCounted
## How long a SceneryView works in a frame when the ground leaves it no time:
## little while somebody looks and nothing is late; more for what is missing
## near by; much while the world is hidden anyway, by the last of the darkness,
## by a chapter's first words or by the menu; and for what is large and came
## too late for the darkness, whatever the frames can spare (SpareTime).

const USEC: float = 1000.0

var _in_browser: bool
var _spare: SpareTime
## Whether something large was missing in the frame before.
var _was_arriving: bool = false
## Whether the frame before was behind the darkness.
var _was_dark: bool = false


func _init(settings: SceneryViewSettings, in_browser: bool) -> void:
	_in_browser = in_browser
	_spare = SpareTime.new(settings.spare_time)


## The world is another one, or the eye was put down elsewhere.
func arrive() -> void:
	_spare.arrive()


## The time for this frame, µs. `is_late`: something is missing near by;
## `is_arriving`: something large is, further off; `covered`: how
## much of it is hidden, 0 to 1, though not by whoever waits for this;
## `last_frame`: what the frame before took, s; `is_dark`: the darkness is down,
## and that waits for this. Nothing of the world is drawn in those frames, so what
## the others have to spare is found out from the first that shows it.
func in_frame(
	settings: SceneryViewSettings, is_late: bool, is_arriving: bool, covered: float,
	is_menu_open: bool, last_frame: float, is_dark: bool = false
) -> int:
	var least: int = settings.least_usec(false, _in_browser)
	var most: int = settings.least_usec(true, _in_browser)
	if is_arriving and not _was_arriving:
		_spare.begin()
	_was_arriving = is_arriving
	var is_first: bool = _was_dark and not is_dark
	_was_dark = is_dark
	if is_first:
		_spare.arrive()
	if covered >= settings.dark_share:
		return maxi(least, roundi(settings.dark_time * USEC))
	if is_late:
		return most
	if not is_arriving:
		return least
	if is_menu_open:
		return maxi(least, roundi(settings.menu_time * USEC))
	if is_dark or is_first:
		return least
	return roundi(_spare.in_frame(last_frame, least / USEC, most / USEC) * USEC)


## How much of the world is hidden from whoever looks at `tree`, 0 to 1.
static func covered_in(tree: SceneTree) -> float:
	var most: float = 0.0
	for cover: Node in tree.get_nodes_in_group(SceneryViewSettings.COVER_GROUP):
		most = maxf(most, cover.call(&"cover_share"))
	return most
