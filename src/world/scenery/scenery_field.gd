class_name SceneryField
extends RefCounted
## Where one sort of thing is crowded in one world: the patches of a
## SceneryScatterRule, as chance and the lie of the land make them.

## A patch is about so much of the length of a wave of the noise.
const PATCH_PER_WAVE: float = 0.42
## The value of the noise that this share of the ground lies above: read off a
## million points, for shares of 0, 5, 10 ... 100 %.
const SHARE_STEP: float = 0.05
const EDGES: PackedFloat32Array = [
	0.971, 0.509, 0.414, 0.345, 0.285, 0.231, 0.18, 0.132, 0.086, 0.042, 0.0,
	-0.042, -0.086, -0.132, -0.18, -0.231, -0.285, -0.345, -0.414, -0.509, -0.971,
]
## How far from one look at a chunk to the next, to find out how much of a
## patch is in it, m; and how much more there may be between two looks.
const LOOK_SPACING: float = 16.0
const LOOK_MARGIN: float = 0.12
const SALT: int = 6151
## The yard lies at the bottom of its valley: its floor is as good for what
## likes a hollow as ground that lies this share of the deepest one down.
const LEVEL_IS_HOLLOW: float = 0.5
const LARGEST_MOVE: int = 4096

var rule: SceneryScatterRule
## Ground that rises faster than this has none, metres for each metre.
var steepest: float
## The figures' layer.
var layer: StringName

var _noise: FastNoiseLite = FastNoiseLite.new()
var _edge: float
var _hollow_depth: float
var _lee: float
var _crag_from: float
var _crag_full: float
var _crag_reach: float
var _wind: Vector2


func _init(of_rule: SceneryScatterRule, plan: SceneryPlan) -> void:
	rule = of_rule
	layer = ScatterKit.layer_of(rule.figures[0])
	steepest = SceneryRules.rise_at(rule.steepest)
	var rules: SceneryRules = plan.rules
	_hollow_depth = rules.hollow_depth
	_lee = SceneryRules.rise_at(rules.lee_slope)
	_crag_from = SceneryRules.rise_at(rules.crag_from)
	_crag_full = SceneryRules.rise_at(rules.crag_full)
	_crag_reach = rules.crag_reach
	_wind = plan.wind
	var draw: RandomNumberGenerator = RandomNumberGenerator.new()
	draw.seed = hash(Vector3i(plan.ground.ground_seed, rule.patches, SALT))
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 2
	_noise.frequency = PATCH_PER_WAVE / rule.patch
	_noise.seed = draw.randi() & TerrainGenerator.SEED_MASK
	# At certain regular points a noise is the same whatever its seed.
	_noise.offset = Vector3(draw.randi() % LARGEST_MOVE, draw.randi() % LARGEST_MOVE, 0.0)
	_edge = _edge_of(rule.patch_share)


## How much of a patch (x, z) is in: 0 between them to 1 well inside one.
## `rise` is SceneryRelief.rise() there.
func share_at(x: float, z: float, rise: Vector2, relief: SceneryRelief) -> float:
	return smoothstep(0.0, maxf(rule.edge, 0.001), _above_edge(x, z, rise, relief))


## The most that share_at() may be anywhere in chunk `coord`. Part of the rule:
## where this says 0 there is no patch, so that most chunks need no closer
## look.
func most_in(coord: Vector2i, relief: SceneryRelief) -> float:
	var most: float = -INF
	var corner: Vector2 = Vector2(coord * TerrainSettings.CHUNK_SIZE)
	var looks: int = roundi(TerrainSettings.CHUNK_SIZE / LOOK_SPACING)
	for row: int in looks + 1:
		for column: int in looks + 1:
			var at: Vector2 = corner + Vector2(column, row) * LOOK_SPACING
			most = maxf(most, _above_edge(at.x, at.y, relief.rise(at.x, at.y), relief))
	return smoothstep(0.0, maxf(rule.edge, 0.001), most + LOOK_MARGIN)


## The same for ground that is known to be level: the floor of the yard.
func share_on_level(x: float, z: float) -> float:
	var value: float = _noise.get_noise_2d(x, z) - _edge + rule.to_hollow * LEVEL_IS_HOLLOW
	return smoothstep(0.0, maxf(rule.edge, 0.001), value)


func _above_edge(x: float, z: float, rise: Vector2, relief: SceneryRelief) -> float:
	var value: float = _noise.get_noise_2d(x, z) - _edge
	if rule.to_hollow != 0.0:
		value += rule.to_hollow * clampf(relief.hollow(x, z) / _hollow_depth, -1.0, 1.0)
	if rule.to_lee != 0.0:
		value += rule.to_lee * clampf(-rise.dot(_wind) / _lee, -1.0, 1.0)
	if rule.to_crag != 0.0:
		value += rule.to_crag * _crag_over(x, z, rise, relief)
	if rule.to_stony != 0.0:
		value += rule.to_stony * (2.0 * GroundPatches.stony(x, z) - 1.0)
	return value


## How much of a crag stands over (x, z), 0 to 1.
func _crag_over(x: float, z: float, rise: Vector2, relief: SceneryRelief) -> float:
	var steep: float = rise.length()
	if steep < 0.001:
		return 0.0
	var up: Vector2 = rise / steep * _crag_reach
	var above: float = relief.rise(x + up.x, z + up.y).length()
	return smoothstep(_crag_from, _crag_full, maxf(steep, above))


static func _edge_of(share: float) -> float:
	var at: float = clampf(share / SHARE_STEP, 0.0, EDGES.size() - 1.001)
	return lerpf(EDGES[floori(at)], EDGES[floori(at) + 1], at - floorf(at))
