extends RefCounted
## What all of the HUD shares: how big it is drawn (the picture's height times hud/size) and its colors.

const INK := Color(0.92, 0.94, 0.92)
const LOW := Color(1.0, 0.45, 0.25)
const GO := Color(1.0, 0.72, 0.28)
const BLUE := Color(0.42, 0.62, 1.0)
const DARK := Color(0.02, 0.03, 0.03, 0.55)
const LEAST := 0.8
const MOST := 1.6


## Pixels per unit of a 720 line picture, at the text size the player chose.
static func k(c: Control) -> float:
	return c.size.y / 720.0 * clampf(float(Settings.value("hud/size")), LEAST, MOST)
