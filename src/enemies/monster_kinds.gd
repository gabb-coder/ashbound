class_name MonsterKinds
extends RefCounted
## The kinds of monster EnemySync can spawn, by the name that goes over the
## network, and the scene of each. A scene is loaded the first time it is
## asked for and kept from then on (one kind's scene is made from another's,
## so neither can be loaded with the scripts they use): ask while the level
## loads (MonsterFigure.build_ahead does), not in a fight.

const ASHMAW: StringName = &"ashmaw"
## The story's Ashmaw: the same animal, but it gives up (YIELD).
const FETCHER: StringName = &"fetcher"
## One of the farm's: eyes crusted over, very sharp ears. It feels breath and
## footfall within a few metres all round (its very short, all-round sight),
## and otherwise knows only what it hears.
const FETCHER_BLIND: StringName = &"fetcher_blind"
const PATHS: Dictionary[StringName, String] = {
	ASHMAW: "res://src/enemies/monster.tscn",
	FETCHER: "res://src/enemies/fetcher.tscn",
	FETCHER_BLIND: "res://src/enemies/fetcher_blind.tscn",
}

static var _scenes: Dictionary[StringName, PackedScene] = {}


static func has(kind: StringName) -> bool:
	return PATHS.has(kind)


## The scene of `kind`; null for a kind there is none of.
static func scene_of(kind: StringName) -> PackedScene:
	if has(kind) and not _scenes.has(kind):
		_scenes[kind] = load(PATHS[kind])
	return _scenes.get(kind)
