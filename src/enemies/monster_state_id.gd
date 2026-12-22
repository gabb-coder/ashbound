class_name MonsterStateId
extends RefCounted
## What a monster is doing. Only the host's brain decides it; every peer is
## told the state with when it started (session s), a param (a point or a
## direction, as the state needs) and an aux. Sent over the network as an
## int, so new states go at the end.
##
## Aux: HUNT carries the focus peer, WINDUP and STRIKE the index of the
## attack in the archetype's `attacks`, STAGGER how hard (STAGGER_LIGHT or
## STAGGER_HEAVY).

enum Id { ROAM, INVESTIGATE, SEARCH, HOWL, HUNT, WINDUP, STRIKE, RECOVER, STAGGER, DEAD }

## STAGGER's aux for a flinch that only rocks the head.
const STAGGER_LIGHT: int = 0
## STAGGER's aux for a poise break that knocks the whole body down.
const STAGGER_HEAVY: int = 1
## ROAM's param.y while the monster stands with its head down, sniffing.
const SNIFF_PAUSE: float = 1.0
