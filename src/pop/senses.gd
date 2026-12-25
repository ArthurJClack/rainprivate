extends RefCounted
## What a pair of eyes and ears makes out. Numbers in, numbers out; walls are the caller's business.

const FAR := 78.0                  # m at which a person is still something in broad daylight
const DARK := 0.42                 # of that, without any light
const MIDDLE := deg_to_rad(38.0)   # to either side: looking at it
const EDGE := deg_to_rad(98.0)     # to either side: out of the corner of an eye
const LAMP := 11.0                 # m a street lamp helps
## How much detail (0 .. 1) it takes to tell each thing about someone.
const COVERS := 0.3                # detail a covered face takes more
const NEEDS := {"top": 0.05, "build": 0.10, "hat": 0.18, "mask": 0.18, "bag": 0.15, "coat": 0.16, "pants": 0.25, "blood": 0.3, "dye": 0.12, "hair": 0.42, "eyes": 0.5, "ink": 0.5, "beard": 0.7, "face": 0.82}


## These say less than the rest: that much fits half the city, so they don't count when somebody is compared with a description ...
const VAGUE := ["coat", "eyes", "blood", "mask", "cover", "who"]
## ... and these are gone in a moment, so it can still be the same person without them.
const LOOSE := ["bag", "eyes", "blood", "dye", "mask", "cover", "who"]

static var air := 1.0               # what is left of FAR in this weather (src/world/weather.gd)
static var din := 0.0               # 0 .. 1, what rain and wind cover of a noise


static func clear_air() -> void:
	air = 1.0
	din = 0.0


## 0 .. 1: how well someone at `at` shows. light: 0 dark .. 1 day, clear: what the weather leaves of it, small: 1 standing, 0.5 lying down.
static func detail(eye: Vector3, at: Vector3, light: float, clear: float, small: float = 1.0) -> float:
	return clampf(1.0 - eye.distance_to(at) / reach(light, clear, small), 0.0, 1.0)


static func reach(light: float, clear: float, small: float = 1.0) -> float:
	return FAR * lerpf(DARK, 1.0, clampf(light, 0.0, 1.0)) * clampf(clear, 0.0, 1.0) * small


## 0 .. 1: is it in view? yaw: where the head points.
static func in_view(eye: Vector3, yaw: float, at: Vector3) -> float:
	var d := (at - eye) * Vector3(1, 0, 1)
	if d.length() < 1.3:
		return 1.0                     # felt more than seen
	var off := absf(angle_difference(yaw, atan2(-d.x, -d.z)))
	return 1.0 if off < MIDDLE else 1.0 - smoothstep(MIDDLE, EDGE, off)


## Is a noise that carries `loud` m heard from there? A wall between takes half of that away, rain and wind their share.
static func hears(d: float, loud: float, wall: bool) -> bool:
	return d < loud * (0.5 if wall else 1.0) * (1.0 - din)


## 0 .. 1 at night: near a lamp or not. lamps: Vector2 list of those around.
static func lit(at: Vector3, lamps: Array) -> float:
	var best := 0.12
	for l: Vector2 in lamps:
		best = maxf(best, 0.7 * (1.0 - smoothstep(LAMP * 0.4, LAMP, l.distance_to(Vector2(at.x, at.z)))))
	return best


## What can be told about someone who wears `says` (src/clothing/outfit.gd) with that much detail.
static func made_out(says: Dictionary, how_well: float) -> Dictionary:
	var out := {}
	for k: String in NEEDS:
		if k != "face" and how_well >= float(NEEDS[k]) and says.has(k):
			out[k] = says[k]
	# The more of a face is covered the closer one has to be, and with three quarters of it gone nobody can tell.
	var face: Variant = says.get("face", says.get("who"))
	if face != null and how_well >= float(NEEDS.face) + COVERS * float(says.get("cover", 0.0)):
		out.face = face
	return out
