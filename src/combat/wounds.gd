extends RefCounted
## One person's health. A bullet hurts by the energy it leaves in them and where; a bad one keeps bleeding until it stops
## by itself. Host-owned. Treating wounds, armor and hospitals build on this (1.8b, 2.x).

const Targets := preload("res://src/combat/targets.gd")
const FULL := 100.0
const ZONE := {"head": 3.4, "chest": 1.0, "belly": 0.8, "arm_l": 0.4, "arm_r": 0.4, "leg_l": 0.48, "leg_r": 0.48}
const PER_ROOT_J := 1.75           # health per square root of a joule left in the chest
const HEAL_AFTER := 6.0            # s without a hit
const HEAL := 9.0                  # health a second after that, up to where the last bad wound left you
const BLEED_FOR := 9.0             # s

var health := FULL
var worst := FULL                  # healing by itself stops here
var bleeding := 0.0                # health a second
var bad: Dictionary = {}           # zone -> times hit
var safe := false                  # in cuffs: nothing hurts them until they are out again
var _since := 99.0
var _bleed_left := 0.0
var _lately := 0.0                 # health lost in the last blow, which may be nine pellets
var _lately_for := 0.0


func down() -> bool:
	return health <= 0.0


## Health a bullet takes that arrives with this many joules.
static func harm(zone: int, energy: float) -> float:
	return sqrt(energy) * PER_ROOT_J * float(ZONE[Targets.ZONES[zone]])


## window: s in which hits count as one blow.
func hurt(zone: int, amount: float, window: float = 0.2) -> float:
	if safe:
		return 0.0
	var z: String = Targets.ZONES[zone]
	bad[z] = int(bad.get(z, 0)) + 1
	health = maxf(health - amount, 0.0)
	worst = maxf(worst - amount * 0.35, 25.0)
	_since = 0.0
	_lately = _lately + amount if _lately_for > 0.0 else amount
	if _lately_for <= 0.0:
		_lately_for = window
	if amount > 18.0:
		bleeding = minf(bleeding + amount * 0.03, 4.0)
		_bleed_left = BLEED_FOR
	return amount


func blow() -> float:
	return _lately


## They went over: the next blow starts from nothing.
func spent() -> void:
	_lately = 0.0


func step(dt: float) -> void:
	_lately_for -= dt
	if down():
		return
	_since += dt
	if _bleed_left > 0.0:
		_bleed_left -= dt
		health = maxf(health - bleeding * dt, 0.0)
	else:
		bleeding = 0.0
		if _since > HEAL_AFTER and health < worst:
			health = minf(health + HEAL * dt, worst)


## Something warm: more than resting alone gives back.
func eat(amount: float) -> void:
	if not down():
		worst = minf(worst + amount, FULL)
		health = minf(health + amount * 0.5, worst)


## A shot leg slows you down, for a while: 1 = fine.
func legs() -> float:
	return 0.75 if (bad.has("leg_l") or bad.has("leg_r")) and _since < 20.0 else 1.0


func mend() -> void:
	health = FULL
	worst = FULL
	bleeding = 0.0
	_bleed_left = 0.0
	bad.clear()
