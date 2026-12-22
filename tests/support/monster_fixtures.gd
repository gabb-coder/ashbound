class_name MonsterFixtures
extends RefCounted
## Monster data for tests. Players and their histories come with the brain.

const ASHMAW_PATH: String = "res://src/enemies/archetypes/ashmaw.tres"
## The Ashmaw's attacks, by index (WINDUP's and STRIKE's aux).
const LUNGE: int = 0
const RAKE: int = 1


## A fresh Ashmaw, read from its file past the resource cache, with its own
## attacks and pose: a test may change any of it without touching another
## test's copy or the game's.
static func ashmaw() -> MonsterArchetype:
	var loaded: Resource = ResourceLoader.load(ASHMAW_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	return loaded as MonsterArchetype


## The Ashmaw's lunge, from a fresh copy.
static func lunge() -> MonsterAttack:
	return ashmaw().attacks[LUNGE]


## The Ashmaw's rake, from a fresh copy.
static func rake() -> MonsterAttack:
	return ashmaw().attacks[RAKE]
