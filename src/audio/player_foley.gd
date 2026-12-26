class_name PlayerFoley
extends Node
## The sounds of a player's body: footfalls on whatever is underfoot,
## landings, slides, working loose from between rocks, a downed body dragging
## itself and meeting the ground, and clothing and kit shifting. It works from
## the body's MovementState alone, so it is the same for this peer's player and
## for one another peer controls, and every peer makes the same noises.

@export var settings: FoleySettings

var _feet: FootstepFoley
var _gear: GearFoley


func _ready() -> void:
	_feet = FootstepFoley.new(settings)
	_gear = GearFoley.new(settings)


## Makes the noises of one step of `state`, the latest step of `body`.
func step(state: MovementState, body: CollisionObject3D) -> void:
	var maker: int = body.get_multiplayer_authority()
	var at: Vector3 = WorldOrigin.to_world(body.global_position)
	for done: FootstepFoley.Footwork in _feet.update(state):
		match done.kind:
			FootstepFoley.Kind.SLIDE:
				Sounds.make(settings.slide, at, done.loudness, maker, "a slide")
			FootstepFoley.Kind.WEDGE:
				Sounds.make(settings.wedge_scrape, at, done.loudness, maker, "a body working loose")
			FootstepFoley.Kind.CRAWL:
				Sounds.make(settings.crawl, at, done.loudness, maker, "a body dragging itself")
			FootstepFoley.Kind.FALL:
				Sounds.make(settings.fall, at, done.loudness, maker, "a player going down")
			FootstepFoley.Kind.LANDING:
				_make_footfall(body, at, done.loudness, maker)
				Sounds.make(settings.land, at, done.loudness, maker, "a landing")
			_:
				_make_footfall(body, at, done.loudness, maker)
	var shift: float = _gear.update(state)
	if shift > 0.0:
		Sounds.make(settings.gear_shift, at, shift, maker, "gear shifting")


## A footfall takes its sound from what the feet are on.
func _make_footfall(body: CollisionObject3D, at: Vector3, loudness: float, maker: int) -> void:
	var surface: SurfaceMaterial = surface_under(body)
	if surface != null:
		Sounds.make(surface.footstep_sound, at, loudness, maker, "a footfall on %s" % surface.id)


## What `body` is standing on or just above; null over nothing.
func surface_under(body: CollisionObject3D) -> SurfaceMaterial:
	var feet: Vector3 = body.global_position
	var hit: Dictionary = WorldRay.cast(
		body.get_world_3d().direct_space_state,
		feet + Vector3.UP * settings.ground_reach,
		feet + Vector3.DOWN * settings.ground_reach,
	)
	if hit.is_empty():
		return null
	var normal: Vector3 = hit["normal"]
	return SurfaceMaterial.at(hit["collider"], normal)
