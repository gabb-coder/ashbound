class_name KitPhoto
extends RefCounted
## Where on the photos of the materials a single thing can be found, m.

## Single stones on the photo of the wall (assets/textures/broken_wall): a
## loose stone shows one of them and not a piece of wall.
const STONES: Array[Rect2] = [
	Rect2(0.93, 2.65, 0.38, 0.29), Rect2(0.90, 1.21, 0.55, 0.14), Rect2(0.36, 1.43, 0.30, 0.24),
	Rect2(2.32, 1.51, 0.35, 0.18), Rect2(0.26, 1.12, 0.27, 0.22), Rect2(0.13, 0.73, 0.31, 0.21),
	Rect2(2.09, 1.12, 0.35, 0.15), Rect2(1.74, 1.05, 0.25, 0.20), Rect2(2.33, 2.66, 0.25, 0.17),
	Rect2(0.09, 2.55, 0.35, 0.12), Rect2(0.70, 1.42, 0.22, 0.20), Rect2(2.27, 1.76, 0.23, 0.18),
	Rect2(0.83, 2.14, 0.17, 0.21), Rect2(0.06, 1.82, 0.38, 0.16),
]
## The photographed boards, side by side.
const BOARD: float = 0.3
const BOARDS: int = 5
## Their joints are left out.
const OF_A_BOARD: float = 0.94
const BOARD_LONG: float = 3.0


static func stone(rng: RandomNumberGenerator) -> Rect2:
	return STONES[rng.randi() % STONES.size()]


## A piece of one board, `wide` at most, its grain along the timber.
static func board(rng: RandomNumberGenerator, wide: float, long: float) -> Rect2:
	var across: float = minf(wide, BOARD) * OF_A_BOARD
	return Rect2(
		(rng.randi() % BOARDS + 0.5) * BOARD - across * 0.5, rng.randf() * BOARD_LONG, across, long
	)
