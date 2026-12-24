extends RefCounted
## SCAFFOLDING for valley_walk.gd: the way round the story's valley as
## tools/story/find_valley.tscn laid it (--only=4871 --full), a Standing Man
## at every corner, and boxes the size of what is to be built. All places
## are canonical, x and z, m.

const FARM: Vector2 = Vector2(-620.0, -600.0)
const KENNELS: Vector2 = Vector2(-140.0, -960.0)
const HIGH_EAR: Vector2 = Vector2(460.0, -920.0)
## Above the farm, to the north-east: from here the barn can be shot.
const OVERLOOK: Vector2 = Vector2(-524.0, -696.0)
const BARN: Vector2 = Vector2(-630.0, -622.0)
const YARD: Vector2 = Vector2(0.0, -40.0)

## A leg each, from the last one's end. The first of `out` is in the yard.
static var LINES: Dictionary[String, PackedVector2Array] = {
	"out": [
		Vector2(-16, 22), Vector2(-25, 0), Vector2(-24, -30), Vector2(-19, -60),
		Vector2(-20, -100), Vector2(-83, -163), Vector2(-144, -227),
		Vector2(-182, -305), Vector2(-222, -365), Vector2(-286, -424), Vector2(-335, -430),
		Vector2(-413, -457), Vector2(-489, -504), Vector2(-548, -557), Vector2(-608, -588),
	],
	"up": [Vector2(-608, -588), Vector2(-576, -634), OVERLOOK],
	"down": [OVERLOOK, Vector2(-576, -634), Vector2(-608, -588)],
	"on": [
		Vector2(-608, -588), Vector2(-551, -592), Vector2(-470, -630), Vector2(-399, -681),
		Vector2(-366, -739), Vector2(-300, -789), Vector2(-246, -835), Vector2(-196, -897),
		Vector2(-143, -956),
	],
	"across": [
		Vector2(-143, -956), Vector2(-105, -889), Vector2(-67, -829), Vector2(18, -803),
		Vector2(92, -822), Vector2(175, -851), Vector2(225, -879), Vector2(267, -908),
		Vector2(356, -908), Vector2(444, -918), Vector2(456, -916),
	],
	"home": [
		Vector2(456, -916), Vector2(455, -870), Vector2(430, -784), Vector2(437, -696),
		Vector2(414, -609), Vector2(393, -561), Vector2(354, -483), Vector2(326, -446),
		Vector2(289, -385), Vector2(248, -315), Vector2(199, -283), Vector2(143, -213),
		Vector2(80, -150), Vector2(0, -92), Vector2(0, -50),
	],
}

## Where, how big (m), turned by (degrees), of what.
const BOXES: Array[Array] = [
	# The farm: house, tin barn, store, and the wall along the tile yard.
	[Vector2(-644, -596), Vector3(9, 5.5, 14), 20.0, "stone"],
	[BARN, Vector3(14, 6, 8), 10.0, "metal"],
	[Vector2(-606, -576), Vector3(5, 3, 4), -15.0, "wood"],
	[Vector2(-598, -618), Vector3(0.5, 1.1, 18), 10.0, "stone"],
	# The kennels, along one side of the gully.
	[Vector2(-133, -964), Vector3(8, 4, 46), 30.0, "stone"],
	# High Ear: hut and mast.
	[Vector2(463, -925), Vector3(5, 3, 4), 25.0, "wood"],
	[Vector2(457, -926), Vector3(0.6, 14, 0.6), 0.0, "metal"],
]

## Pictures from here, towards there, beside those at every man.
const VIEWS: Array[Array] = [
	["yard_to_farm", Vector2(-20, -100), FARM],
	["yard_edge_to_farm", Vector2(-120, -185), FARM],
	["yard_to_high_ear", Vector2(20, -90), HIGH_EAR],
	["farm_from_200m", Vector2(-494, -506), FARM],
	["farm_from_60m", Vector2(-562, -566), BARN],
	["farm_middle_to_barn", Vector2(-612, -596), BARN],
	["farm_middle_to_overlook", Vector2(-612, -600), OVERLOOK],
	["farm_middle_to_house", Vector2(-612, -604), Vector2(-644, -596)],
	["farm_middle_to_yard", Vector2(-606, -590), YARD],
	["overlook_to_barn", Vector2(-527, -692), BARN],
	["overlook_to_yard", OVERLOOK, YARD],
	["overlook_to_kennels", OVERLOOK, KENNELS],
	["kennels_from_the_way_in", Vector2(-190, -905), KENNELS],
	["kennels_along_the_gully", Vector2(-128, -925), Vector2(-160, -990)],
	["high_ear_to_yard", Vector2(458, -912), YARD],
	["high_ear_to_farm", Vector2(454, -920), FARM],
	["high_ear_from_below", Vector2(356, -908), HIGH_EAR],
	["home_from_300m", Vector2(248, -315), YARD],
]
