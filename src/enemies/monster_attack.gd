class_name MonsterAttack
extends Resource
## One of a monster's attacks: when it may start, how long the telegraph
## runs, how far the body travels, where the bite lands and how much it
## hurts. Health is hit points (hp), times seconds, distances metres and
## angles degrees. The defaults are the Ashmaw's lunge.
##
## Every attack telegraphs: a windup long enough to react to, with a commit
## tell part-way through, after which the aim and the head are locked.

## Stable name, for logs and tests. With the archetype's id it names the
## damage a strike deals (ashmaw_lunge).
@export var id: StringName = &"lunge"
## Damage a landed strike does, hp.
@export var damage: float = 25.0

@export_group("Range")
## Where the attack's range starts, m: horizontal, from the monster's root
## to the victim's capsule. Closer in, a closer-reaching attack is used if
## its range holds the victim; failing that, this one still is
## (AttackReach.pick).
@export var min_range: float = 1.8
## The attack may start only with the victim at most this far away, m,
## measured like `min_range`.
@export var max_range: float = 3.0
## A victim further away than this before the commit makes the monster give
## up the windup and hunt again, m.
@export var abort_range: float = 3.4

@export_group("Timing")
## How long the telegraph runs before the strike, s.
@export var windup_seconds: float = 1.0
## The commit tell, s into the windup: the breath cuts, the head locks and
## the body freezes. Nothing about the strike changes after it.
@export var commit_at: float = 0.55
## How far ahead the aim leads a moving victim at the commit, s of its drawn
## velocity.
@export var lead_seconds: float = 0.35
## How far the body travels during the strike, m.
@export var travel_distance: float = 1.8
## How long the strike's travel takes, s. Speed follows a sine, from rest to
## rest (MonsterMotor.lunge_velocity).
@export var travel_seconds: float = 0.45
## When the jaws close, s into the strike.
@export var contact_at: float = 0.25
## Radius of the sphere the bite reaches, m.
@export var bite_radius: float = 0.45
## How far ahead of the jaw the bite sphere's centre sits, m.
@export var bite_forward: float = 0.25
## How long the monster takes to gather itself after the strike, s.
@export var recover_seconds: float = 0.9

@export_group("Pose")
## How far the chest sinks into the crouch during the windup, m.
@export var windup_chest_drop: float = 0.12
## How far the head (and the throat under it) sinks during the windup, m.
@export var windup_head_drop: float = 0.12
## How far the haunches sink during the windup, m.
@export var windup_haunch_drop: float = 0.05
## How long the crouch takes to settle, s into the windup (smoothstep).
@export var windup_ease_seconds: float = 0.25
## The head cocks this far to one side during the windup, degrees; positive
## turns it left. It swings back to the middle by the contact.
@export var windup_head_turn: float = 0.0
## Whether the throat sac swells during the windup, to its inflated radius
## by the commit.
@export var inflates_throat: bool = true
## When the throat sac starts to swell, s into the windup. It grows
## steadily until `commit_at`.
@export var inflate_from: float = 0.15
## How far the head and throat reach forward at the contact, m. They ease
## out to it from the start of the strike and back by its end.
@export var strike_reach: float = 0.15
## It strikes with a forepaw, raised in the windup, rather than springing
## with all four. Seen only: the bite sphere is judged the same way.
@export var rakes: bool = false

@export_group("Sounds")
## The telegraph: plays from the start of the windup and is cut at the
## commit: its recordings last exactly `commit_at`, and it plays at the pitch
## it was recorded at, so that the silence after it is the tell.
@export var telegraph_sound: SoundSet
## The push-off, at the start of the strike.
@export var strike_sound: SoundSet
## How loud the push-off is, 0 to 1.
@export_range(0.0, 1.0) var strike_loudness: float = 1.0
## The jaws closing, at `contact_at`.
@export var contact_sound: SoundSet
