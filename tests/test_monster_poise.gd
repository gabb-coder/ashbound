extends GutTest
## A monster's poise (MonsterPoise), pure, on the Ashmaw's numbers: each hit
## takes its damage × its zone's scale; poise comes back after its delay at
## its rate, up to full; a hit that takes it to 0 breaks it and it is whole
## again; and while it may not be staggered nothing breaks it: it bottoms
## out at 0 and the first hit once a stagger may begin breaks it.

const EXACT: float = 0.0001

var archetype: MonsterArchetype
var poise: MonsterPoise


func before_each() -> void:
	archetype = MonsterFixtures.ashmaw()
	poise = MonsterPoise.new(archetype)


func test_each_hit_takes_its_damage_times_its_zones_scale() -> void:
	assert_eq(poise.value(0.0), archetype.poise, "whole to begin with")
	assert_false(poise.take(5.0, &"throat", 0.0))
	assert_almost_eq(poise.value(0.0), 70.0, EXACT, "throat × 2.0")
	poise.take(5.0, &"head", 0.0)
	assert_almost_eq(poise.value(0.0), 65.0, EXACT, "head × 1.0")
	poise.take(10.0, &"body", 0.0)
	assert_almost_eq(poise.value(0.0), 59.0, EXACT, "body × 0.6")
	poise.take(4.0, &"tail", 0.0)
	assert_almost_eq(poise.value(0.0), 55.0, EXACT, "a zone not in the table: one for one")


func test_it_comes_back_after_its_delay_at_its_rate_up_to_full() -> void:
	poise.take(50.0, &"body", 10.0)
	var left: float = archetype.poise - 50.0 * 0.6
	var delay: float = archetype.poise_regen_delay
	assert_almost_eq(poise.value(10.0 + delay - 0.01), left, EXACT, "nothing within the delay")
	var back: float = 0.5 * archetype.poise_regen_rate
	assert_almost_eq(poise.value(10.0 + delay + 0.5), left + back, EXACT, "then at its rate")
	assert_almost_eq(poise.value(10.0 + delay + 10.0), archetype.poise, EXACT, "up to full")
	poise.take(10.0, &"head", 10.0 + delay + 0.5)
	var after: float = left + back - 10.0
	assert_almost_eq(poise.value(10.0 + delay + 1.0), after, EXACT, "a hit waits it again")


func test_a_hit_that_takes_it_to_zero_breaks_it_and_it_is_whole_again() -> void:
	assert_true(poise.take(40.0, &"throat", 0.0), "one throat hit of 40: 80 poise")
	assert_eq(poise.value(0.0), archetype.poise, "whole again")
	assert_false(poise.take(70.0, &"body", 1.0), "42 of 80")
	assert_true(poise.take(70.0, &"body", 1.2), "and 42 more")


func test_while_it_may_not_be_staggered_nothing_breaks_it() -> void:
	assert_true(poise.may_stagger(0.0), "before any stagger")
	poise.staggered(1.0)
	var immune_until: float = 1.0 + archetype.stagger_immunity_seconds
	assert_false(poise.may_stagger(0.5), "during the stagger")
	assert_false(poise.may_stagger(immune_until - 0.01), "and after it, while immune")
	assert_true(poise.may_stagger(immune_until), "then free to")
	assert_false(poise.take(140.0, &"body", 0.5), "no break during the stagger")
	assert_eq(poise.value(0.5), 0.0, "it bottoms out at 0")
	# Coming back meanwhile (40 of it by now), it is knocked to 0 again.
	assert_false(poise.take(140.0, &"body", immune_until - 0.5), "nor while immune")
	assert_eq(poise.value(immune_until), 0.0, "still within its delay")
	assert_true(poise.take(1.0, &"body", immune_until), "the first hit once it may")
	assert_eq(poise.value(immune_until), archetype.poise)
