class_name UiPalette
extends RefCounted
## Colours shared by every screen, so the HUD and menus read as one design.

## Main accent: the glow of embers. Own actions, highlights, warnings.
const EMBER: Color = Color(1.0, 0.48, 0.14)
const EMBER_HOT: Color = Color(1.0, 0.76, 0.38)
## Friendly accent: squad mates and safe states.
const TEAL: Color = Color(0.27, 0.9, 0.84)
## Primary text.
const BONE: Color = Color(0.94, 0.91, 0.86)
## Secondary text and inactive marks.
const ASH: Color = Color(0.66, 0.63, 0.6)
## Backing plates behind text.
const SOOT: Color = Color(0.035, 0.035, 0.045, 0.78)
const DANGER: Color = Color(1.0, 0.27, 0.2)
## Dark edge drawn under bright marks so they read against any background.
const OUTLINE: Color = Color(0.0, 0.0, 0.0, 0.55)

## One colour per squad slot, in roster order.
const SQUAD: Array[Color] = [
	Color(0.27, 0.9, 0.84),
	Color(1.0, 0.6, 0.2),
	Color(0.72, 0.56, 1.0),
	Color(0.62, 0.92, 0.36),
]


static func squad_color(slot: int) -> Color:
	return SQUAD[posmod(slot, SQUAD.size())]
