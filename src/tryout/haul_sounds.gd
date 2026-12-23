class_name HaulSounds
extends Resource
## What the drag try-out adds to be heard: jaws closing on padding, breath
## knocked out, the coat scraping over ash. Everything else is the animal's
## and the drone's own. Raised through Sounds, as every sound is.

enum Kind { WINDED, HEAVE, LET_GO, SNIFF, LUMP, SCRAPE }

## Teeth closing on thick padding.
@export var grip: SoundSet
## You hit the ground and the breath goes out of you.
@export var winded: SoundSet
## The coat taking the strain, and a grunt.
@export var heave: SoundSet
## Its jaws opening: cloth springing back.
@export var let_go: SoundSet
@export var sniff: SoundSet
@export_range(0.0, 1.0) var sniff_loudness: float = 0.35
@export var lump: SoundSet
## Coat, boots and kit over ash; one is made for each stretch of ground.
@export var scrape: SoundSet
## It has sat down beside you and lets its breath go.
@export var sigh: SoundSet


## Makes one of them at `at` (local space).
func play(kind: Kind, at: Vector3, loudness: float = 1.0) -> void:
	var made: SoundSet = null
	# What happens to your own body is heard inside your head.
	var maker: int = NetManager.local_player_id()
	match kind:
		Kind.WINDED:
			made = winded
		Kind.HEAVE:
			made = heave
		Kind.LET_GO:
			made = let_go
			maker = 0
		Kind.SNIFF:
			made = sniff
			loudness *= sniff_loudness
			maker = 0
		Kind.LUMP:
			made = lump
		Kind.SCRAPE:
			made = scrape
	var what: String = "the drag try-out's " + str(Kind.find_key(kind))
	Sounds.make(made, WorldOrigin.to_world(at), loudness, maker, what)
