extends RefCounted
## The way through the story's valley after Cold Acre, as
## tools/story/find_valley.tscn laid it: a Standing Man at every corner. Each
## later chapter takes its leg over into its own ChapterPlaces, as Chapter 2
## has. Canonical, x and z, m.

const HIGH_EAR: Vector2 = Vector2(460.0, -920.0)
## High ground north-east of the farm that looks down into all of it.
const OVERLOOK: Vector2 = Vector2(-524.0, -696.0)

static var LINES: Dictionary[String, PackedVector2Array] = {
	# From Chapter 2's last man to the kennels.
	"on": [
		Vector2(-470, -630), Vector2(-399, -681), Vector2(-366, -739), Vector2(-300, -789),
		Vector2(-246, -835), Vector2(-196, -897), Vector2(-143, -956),
	],
	# To High Ear.
	"across": [
		Vector2(-143, -956), Vector2(-105, -889), Vector2(-67, -829), Vector2(18, -803),
		Vector2(92, -822), Vector2(175, -851), Vector2(225, -879), Vector2(267, -908),
		Vector2(356, -908), Vector2(444, -918), Vector2(456, -916),
	],
	# Back to the yard.
	"home": [
		Vector2(456, -916), Vector2(455, -870), Vector2(430, -784), Vector2(437, -696),
		Vector2(414, -609), Vector2(393, -561), Vector2(354, -483), Vector2(326, -446),
		Vector2(289, -385), Vector2(248, -315), Vector2(199, -283), Vector2(143, -213),
		Vector2(80, -150), Vector2(0, -92), Vector2(0, -50),
	],
}
