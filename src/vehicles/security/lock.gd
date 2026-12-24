extends RefCounted
## What keeps one car from being taken, as 16 bits in its row (src/vehicles/cars.gd Row.sec), and how long each way of
## taking it needs. Rules and numbers only (data/security.json), the same on every machine. 0 = open, key in it: any car
## a player has started, and all traffic.

const Models := preload("res://src/vehicles/models.gd")
const Gear := preload("res://src/vehicles/security/gear.gd")
const PATH := "res://data/security.json"
const TIER := 7                    # the lowest three bits: 0 .. 4, and
const CABLE := 5                   #   a bicycle, through the wheel and round a post
const LOCKED := 8
const VISOR := 16                  # the key lies in the sun visor
const COLD := 32                   # it won't start without a key or some wires
const TRIED := 64                  # somebody tried the handle: what it is isn't a secret any more
const ALARM := 128                 # going off
const BAR := 256                   # a bar across the wheel
const CLAMP := 512                 # and one on a wheel
const KILL := 1024                 # a hidden switch: hot-wired it dies again after a moment
const DOG := 2048
const CAM := 4096                  # films whoever gets in
const HOT := 8192                  # runs on wires
const SEEN := 16384                # we know about the immobilizer
const STUCK := 32768               # and that a slim jim finds nothing in there
const EXTRAS := {"bar": BAR, "clamp": CLAMP, "kill": KILL, "dog": DOG, "cam": CAM}

const NAMES := {LOCKED: "LOCKED", VISOR: "VISOR KEY", COLD: "NO KEY", ALARM: "ALARM", BAR: "BAR", CLAMP: "CLAMP", KILL: "KILL SWITCH", DOG: "DOG", CAM: "CAMERA", HOT: "HOT-WIRED"}

const TRY := 0.5                   # s at the handle
const SMASH := 1.0                 # s for the glass, and
const BREAKS := 0.55               #   how far into that it goes
const CLICK := 0.6                 # s in which to let go
const AGAIN := 0.25                # where a slim jim starts over after a miss
const KEY := 0.6                   # s to start it the way it was meant
const FAIL := 2.2                  # s until an immobilizer has said no
const BEND := 5.0                  # s more for the bar
const FIND := 3.0                  # s to find a hidden switch
const DIES := 14.0                 # s a car with one runs on wires

static var _table: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _table


static func tier_of(model: String, year: int) -> int:
	var t := 1
	for y: Variant in table().until:
		t += int(year > int(y))
	return mini(t + int(float(_row(model).price) > float(table().dear)), 4)


static func _row(model: String) -> Dictionary:
	return table().cars.get(model, {"years": [2000, 2000], "price": 5000})


## A car somebody owns. careless 0 .. 1: who forgets things; pay: $ a week.
static func roll(model: String, careless: float, pay: float, dice: RandomNumberGenerator) -> int:
	var y: Array = _row(model).years
	var t := tier_of(model, dice.randi_range(int(y[0]), int(y[1])))
	var sec := COLD | LOCKED
	if Models.bike(model):             # nothing to open: the fork locks, or a disc does
		if careless > 1.0 - float(table().forget) * 0.6:
			return 0
		if Models.pedal(model):
			return COLD | TRIED | CABLE
		sec = COLD | TRIED
		if dice.randf() < float(table().fork):
			sec |= BAR
		if dice.randf() < float(table().disc):
			sec |= CLAMP
		return sec | mini(t, 2 if t < 4 else 4)
	if careless > 1.0 - float(table().forget):
		sec &= ~LOCKED
		if dice.randf() < float(table().visor):
			sec |= VISOR
			t = 0
		elif t == 1:
			t = 0
	for e: String in table().extras:
		var x: Dictionary = table().extras[e]
		if sec & LOCKED and t >= int(x.from) and dice.randf() < minf(float(x.often) * pay / float(table().pay), 0.9):
			sec |= int(EXTRAS[e])
	return sec | t


## 0 .. 1, always the same for one car.
static func grain(id: int, what: int) -> float:
	return fposmod(sin(float(id & 0xffffff) * 12.9898 + what * 78.233) * 43758.5453, 1.0)


## s with a slim jim, 0 = it can't be done. knack 0 .. 1.
static func slim(id: int, sec: int, knack: float) -> float:
	var s: Array = table().tiers[sec & TIER].slim
	return 0.0 if s.is_empty() else lerpf(float(s[0]), float(s[1]), grain(id, 1)) * (1.0 - 0.45 * knack)


## Where on the way the pin gives, 0 .. 1.
static func click(id: int) -> float:
	return lerpf(0.5, 0.82, grain(id, 2))


## s of holding the button until it runs, or until we know it won't. own: we have its key. gear: src/vehicles/security/gear.gd.
static func start(id: int, sec: int, own: bool, knack: float, gear: int = 0) -> float:
	if own:
		return KEY
	var tool := clones(sec, gear)
	if not tool.is_empty():
		return float(tool.s) + (BEND if sec & BAR else 0.0)
	if sec & HOT and sec & KILL:       # it ran, and died
		return FIND
	var more := BEND if sec & BAR else 0.0
	if sec & VISOR:
		return KEY + more
	var s: Array = table().tiers[sec & TIER].wire
	return more + (FAIL if s.is_empty() else lerpf(float(s[0]), float(s[1]), grain(id, 3)) * (1.0 - 0.3 * knack))


static func wires(sec: int) -> bool:
	return not (table().tiers[sec & TIER].wire as Array).is_empty()


## The gadget that makes a key for it, {} = none of ours, or it needs none.
static func clones(sec: int, gear: int) -> Dictionary:
	return {} if gear & (Gear.CLONER | Gear.PRO) == 0 or sec & COLD == 0 or sec & (HOT | VISOR) != 0 or wires(sec) else Gear.cloner(sec & TIER, gear)


static func alarmed(sec: int) -> bool:
	return bool(table().tiers[sec & TIER].alarm) and sec & COLD != 0


## What the button in the driver's seat does, "" = nothing. The second one is what there is to read instead.
## gear: what we have on us. jam: s its system stays shut after a miss. app: the owner can still switch it off from afar.
static func word(sec: int, own: bool, gear: int = 0, jam: float = 0.0, app: bool = false) -> Array:
	if sec & COLD == 0 and app and not own and gear & Gear.PHONE:
		return ["CUT IT OFF FROM THE OWNER'S PHONE", ""]
	if sec & COLD == 0:
		return ["", "WHEEL CLAMP: IT WON'T MOVE" if sec & CLAMP else ""]
	if own:
		return ["START IT", ""]
	if sec & HOT:
		return ["FIND THE HIDDEN SWITCH", "SOMETHING CUT THE ENGINE"]
	if sec & VISOR:
		return ["TAKE THE KEY FROM THE VISOR", "STEERING LOCK" if sec & BAR else ""]
	if jam > 0.0 and not wires(sec):
		return ["", "SYSTEM LOCKED FOR %d:%02d" % [int(jam) / 60, int(jam) % 60]]
	if not clones(sec, gear).is_empty():
		return ["CLONE THE KEY: LET GO AT EVERY BEEP", ""]
	if sec & SEEN:
		return ["", "IMMOBILIZER: NEEDS THE KEY"]
	if sec & TIER == CABLE:
		return ["WORK THE CABLE LOCK OPEN", ""]
	return ["BREAK THE BAR, HOT-WIRE IT" if sec & BAR else "HOT-WIRE IT", ""]
