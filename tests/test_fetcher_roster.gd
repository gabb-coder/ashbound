extends GutTest
## The story's animals: twenty numbers fixed for good, each with a name and
## the ground it belongs to; and the fetcher itself, which is the Ashmaw in
## everything but that it gives up.

const ROSTER: FetcherRoster = preload("res://src/enemies/fetcher_roster.tres")
const FETCHER: MonsterArchetype = preload("res://src/enemies/archetypes/fetcher.tres")
const DEN_EAST: int = 0
const DEN_NORTH: int = 1
const COUNT: int = 20
## What a fetcher has that an Ashmaw has not, besides its name.
const ITS_OWN: Array[StringName] = [
	&"id", &"yield_health_share", &"yield_health_share_alone", &"settle_sound",
]


func test_twenty_animals_each_with_its_own_name() -> void:
	assert_eq(ROSTER.count(), COUNT)
	var seen: Dictionary[String, int] = {}
	for number: int in range(1, COUNT + 1):
		assert_ne(ROSTER.name_of(number), "")
		seen[ROSTER.name_of(number)] = number
	assert_eq(seen.size(), COUNT, "no two alike")
	for wanted: Array in [
		[1, "Captain"], [3, "Mrs Pell"], [4, "Biscuit"], [6, "Nettle"], [9, "Plum"],
		[12, "Goose"], [16, "Cobb"], [17, "Dove"], [20, "Old Kit"],
	]:
		assert_eq(ROSTER.name_of(wanted[0]), wanted[1], "numbers are fixed for good")


func test_the_yards_animals_have_the_yards_dens() -> void:
	assert_eq(ROSTER.of_den(DEN_NORTH), PackedInt32Array([1, 2, 3]), "by the arch")
	assert_eq(ROSTER.of_den(DEN_EAST), PackedInt32Array([4, 5, 6]), "south-east")
	assert_eq(ROSTER.dens.size(), COUNT)
	for number: int in range(7, COUNT + 1):
		assert_eq(ROSTER.den_of(number), -1, "elsewhere")


func test_nobody_has_no_name_and_no_den() -> void:
	for number: int in [0, -1, COUNT + 1]:
		assert_false(ROSTER.has_number(number))
		assert_eq(ROSTER.name_of(number), "")
		assert_eq(ROSTER.den_of(number), -1)


func test_a_fetcher_is_an_ashmaw_that_gives_up() -> void:
	var ashmaw: MonsterArchetype = MonsterFixtures.ashmaw()
	assert_eq([FETCHER.yield_health_share, FETCHER.yield_health_share_alone], [0.5, 0.65])
	assert_eq([ashmaw.yield_health_share, ashmaw.yield_health_share_alone], [0.0, 0.0])
	assert_eq(FETCHER.display_name, ashmaw.display_name, "called an Ashmaw on every screen")
	_assert_same(FETCHER, ashmaw, "fetcher", ITS_OWN)


func test_its_scene_is_the_ashmaws_with_its_own_numbers() -> void:
	var fetcher: Monster = MonsterKinds.scene_of(MonsterKinds.FETCHER).instantiate()
	autofree(fetcher)
	assert_eq(fetcher.archetype, FETCHER)
	assert_not_null(fetcher.get_node(^"Brain/Perception"))
	assert_null(MonsterKinds.scene_of(&"nothing"))


## No name of an animal is what a peer shows a target by.
func test_no_name_reaches_what_the_screen_calls_it() -> void:
	var fetcher: Monster = MonsterKinds.scene_of(MonsterKinds.FETCHER).instantiate()
	fetcher.prepare(15 << 40, MonsterKinds.FETCHER, -1, false, Combat.enemies)
	fetcher.roster_number = 1
	add_child_autofree(fetcher)
	assert_eq(fetcher.damageable.display_name, "ASHMAW")


## Every number `a` carries, in resources within it too, is `b`'s.
func _assert_same(a: Resource, b: Resource, what: String, but: Array[StringName]) -> void:
	for property: Dictionary in a.get_property_list():
		var name: StringName = property.name
		var is_data: bool = property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE != 0
		if not is_data or not property.usage & PROPERTY_USAGE_STORAGE or name in but:
			continue
		_assert_same_value(a.get(name), b.get(name), "%s.%s" % [what, name])


func _assert_same_value(a: Variant, b: Variant, what: String) -> void:
	if a is Array and not (a as Array).is_empty() and a[0] is Resource:
		assert_eq(a.size(), b.size(), what)
		for index: int in a.size():
			_assert_same_value(a[index], b[index], "%s[%d]" % [what, index])
	elif a is SoundSet:
		assert_eq((a as SoundSet).id, (b as SoundSet).id, what)
	elif a is Resource and (a as Resource).get_script() != null:
		_assert_same(a, b, what, [])
	else:
		assert_eq(a, b, what)
