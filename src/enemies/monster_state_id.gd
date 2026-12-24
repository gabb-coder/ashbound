class_name MonsterStateId
extends RefCounted
## What a monster is doing. Only the host's brain decides it; every peer is
## told the state with when it started (session s), a param (a point or a
## direction, as the state needs) and an aux. Sent over the network as an
## int, so new states go at the end.
##
## Aux: HUNT carries the focus peer, INVESTIGATE the Percept.Kind it looks
## into, WINDUP and STRIKE the index of the attack in the archetype's
## `attacks`, RECOVER that index after a strike (RECOVER_CALLED_OFF after a
## windup called off), STAGGER how hard (STAGGER_LIGHT or STAGGER_HEAVY),
## YIELD whether it is on its way home (YIELD_WALKING), has lain down there
## (YIELD_LYING), or is getting up again, roused (YIELD_RISING), DIG whether
## it is on its way to its place (DIG_GOING), digs there (DIG_DIGGING) or has
## stopped and stands there listening (DIG_LISTENING).
## Param: WINDUP the way to the victim as it began, STRIKE and RECOVER the
## way it struck (flat unit vectors, canonical), STAGGER the way the round
## that staggered it was going, in the root's space, YIELD_RISING the point it
## will then look into (canonical), DIG_GOING where it will stand and
## DIG_DIGGING and DIG_LISTENING the foot of the wall in front of it
## (canonical).

enum Id { ROAM, INVESTIGATE, SEARCH, HOWL, HUNT, WINDUP, STRIKE, RECOVER, STAGGER, DEAD, YIELD, DIG }

## STAGGER's aux for a flinch that only rocks the head.
const STAGGER_LIGHT: int = 0
## STAGGER's aux for a poise break that knocks the whole body down.
const STAGGER_HEAVY: int = 1
## RECOVER's aux after a windup called off before its strike.
const RECOVER_CALLED_OFF: int = -1
## ROAM's param.y while the monster stands with its head down, sniffing.
const SNIFF_PAUSE: float = 1.0
## YIELD's aux while it walks home, once it lies down, and as it gets up.
const YIELD_WALKING: int = 0
const YIELD_LYING: int = 1
const YIELD_RISING: int = 2
## DIG's aux while it goes to its place along the wall, digs there, and
## listens once it has stopped.
const DIG_GOING: int = 0
const DIG_DIGGING: int = 1
const DIG_LISTENING: int = 2
