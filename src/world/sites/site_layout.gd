class_name SiteLayout
extends Resource
## The levelled places of one world (SiteStamp), and the seed of that world:
## they are fitted to its hills and mean nothing in any other. Together with
## TerrainSettings and the seed it decides the height of every point, so two
## peers with different layouts stand on different ground.

## The seed of the ground the places were fitted to (GameState.ground_seed).
@export var world_seed: int = 1
## In the order they are worked into the ground: where two overlap, the later
## one goes over what the earlier one left.
@export var stamps: Array[SiteStamp] = []


## The places that change any of the ground in `area` (canonical x and z), in
## order.
func touching(area: Rect2) -> Array[SiteStamp]:
	return stamps.filter(func(stamp: SiteStamp) -> bool: return stamp.bounds().intersects(area, true))


## The place called `id`, or null.
func get_stamp(id: StringName) -> SiteStamp:
	for stamp: SiteStamp in stamps:
		if stamp.id == id:
			return stamp
	return null


## Tells this layout from every other: for whatever was made for its ground
## beforehand (SiteNav.land_hash). `layout` may be null, for none: 0.
static func hash_of(layout: SiteLayout) -> int:
	if layout == null:
		return 0
	var told: Array = [layout.world_seed]
	for stamp: SiteStamp in layout.stamps:
		told.append_array([
			stamp.centre, stamp.run, stamp.level, stamp.rise, stamp.dish,
			stamp.inner_radius, stamp.blend, stamp.evenness,
		])
	return hash(told)
