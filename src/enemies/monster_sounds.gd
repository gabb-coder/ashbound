class_name MonsterSounds
extends Resource
## The sounds of one kind of monster, played by its MonsterFoley. Its
## attacks carry their own (MonsterAttack). Loudnesses are 0 to 1.

@export_group("Body")
## A paw on earth, and on anything hard, where the claws are heard too.
@export var step: SoundSet
@export var step_hard: SoundSet
## Surfaces too soft for claws to sound on, by id.
@export var soft_surfaces: Array[StringName] = [&"dirt"]
## How loud a paw is at a creep, and at a full run.
@export_range(0.0, 1.0) var step_quietest: float = 0.25
@export_range(0.0, 1.0) var step_loudest: float = 1.0
## Breathing out, and how loud that is at rest and out of breath.
@export var breath: SoundSet
@export_range(0.0, 1.0) var breath_quietest: float = 0.3
@export_range(0.0, 1.0) var breath_loudest: float = 0.6
## Its paws braking after a lunge.
@export var skid: SoundSet

@export_group("Voice")
## Noticing something, and casting about for it.
@export var huff: SoundSet
@export_range(0.0, 1.0) var search_huff_loudness: float = 0.6
## Beaten: as it turns for home, and now and then on the way.
@export_range(0.0, 1.0) var yield_huff_loudness: float = 0.45
## The call its pack answers.
@export var howl: SoundSet
## Staggered: at full loudness by a heavy stagger, at this by a light one.
@export var hurt: SoundSet
@export_range(0.0, 1.0) var light_hurt_loudness: float = 0.6

@export_group("Death")
@export var death: SoundSet
## The corpse going under.
@export var sink: SoundSet
