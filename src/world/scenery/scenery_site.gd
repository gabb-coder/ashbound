class_name ScenerySite
extends RefCounted
## One place of the open land: what it is and where. Cheap to have by the
## hundred, for whoever draws it from far off.

## One of SceneryRecipes.kinds().
var kind: StringName = &""
var from_seed: int = 0
## As KitPlace.is_old.
var is_old: bool = false
## The frame its pieces are in, canonical: its middle, on the ground.
var at: Transform3D = Transform3D.IDENTITY
## Nothing of it lies further than this from its middle, m.
var radius: float = 0.0
## The chunk all of it lies in.
var coord: Vector2i = Vector2i.ZERO
## The ground it stands on; without any it stands on a level one.
var ground: TerrainGenerator


## Its pieces, in the frame `at`, each with its foot on the ground as that is
## under it. Made anew every time, all at once: SitePieces does the same in
## small pieces.
func pieces() -> Array[SceneryPiece]:
	var made: Array[SceneryPiece] = SceneryRecipes.make(kind, from_seed, is_old)
	return SceneryFooting.settle(made, at, ground) if ground != null else made
