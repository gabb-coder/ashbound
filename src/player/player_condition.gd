class_name PlayerCondition
extends RefCounted
## Whether a player is up, down and waiting for a revive, or dead and waiting
## to respawn. Only the host decides it (PlayerHealth); every peer is told.
## Sent over the network as an int, so new kinds go at the end.

enum Kind { ALIVE, DOWNED, DEAD }
