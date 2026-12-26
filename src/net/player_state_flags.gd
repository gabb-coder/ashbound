class_name PlayerStateFlags
extends RefCounted
## Packs what a player's body is doing into one small integer for the
## movement updates peers send each other, and reads it back.
##
## Bits 0-2 hold the stance; one bit each follows for on the ground, aiming,
## reloading and working loose from between solids (WedgeHold).

const STANCE_MASK: int = 0b111
const ON_FLOOR: int = 1 << 3
const AIMING: int = 1 << 4
const RELOADING: int = 1 << 5
const WORKING_LOOSE: int = 1 << 6
## Every bit that carries meaning. Anything else in a received value is
## dropped.
const ALL: int = STANCE_MASK | ON_FLOOR | AIMING | RELOADING | WORKING_LOOSE


static func pack(
	stance: PlayerStance.Kind, on_floor: bool, aiming: bool, reloading: bool,
	working_loose: bool = false,
) -> int:
	var flags: int = int(stance) & STANCE_MASK
	flags |= ON_FLOOR if on_floor else 0
	flags |= AIMING if aiming else 0
	flags |= RELOADING if reloading else 0
	flags |= WORKING_LOOSE if working_loose else 0
	return flags


## A value from another peer with anything unknown removed: stray bits are
## cleared and a stance that does not exist becomes standing.
static func sanitize(flags: int) -> int:
	var clean: int = flags & ALL
	if (clean & STANCE_MASK) >= PlayerStance.Kind.size():
		clean &= ~STANCE_MASK
	return clean


static func stance_of(flags: int) -> PlayerStance.Kind:
	return (sanitize(flags) & STANCE_MASK) as PlayerStance.Kind


static func is_on_floor(flags: int) -> bool:
	return flags & ON_FLOOR != 0


static func is_aiming(flags: int) -> bool:
	return flags & AIMING != 0


static func is_reloading(flags: int) -> bool:
	return flags & RELOADING != 0


static func is_working_loose(flags: int) -> bool:
	return flags & WORKING_LOOSE != 0
