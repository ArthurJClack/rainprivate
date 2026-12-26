extends Node
## Street lamps the way a city has them. Each has a sensor of its own, so they come on one by one at dusk, stay on until it is a good
## deal lighter than that, and come on under a black sky by day. Most streets have white LEDs by now, the rest orange sodium lamps,
## which take minutes to warm up; a worn out one goes out when it is hot, cools down and starts over. A sensor that fails leaves its
## lamp on, all day. A bullet puts one out: people see less there, until the city has been by.
##
## A wooden power pole that is down leaves the lamps round it without power until it stands again.
##
## Nothing about this is sent or saved but the broken ones (`DARK` of src/props/props.gd): the rest follows from where a lamp stands,
## the light and the clock, the same on every machine. docs/systems/lamps.md

const Props := preload("res://src/props/props.gd")
const Poles := preload("res://src/props/poles.gd")
const Combat := preload("res://src/combat/combat.gd")
const Weather := preload("res://src/world/weather.gd")
const Days := preload("res://src/pop/days.gd")
enum Fault { NONE, DEAD, CYCLES, STAYS_ON, FLICKERS, PURPLE }
const SODIUM := Color(1.0, 0.50, 0.16)
const WARM := Color(1.0, 0.76, 0.50)         # LED, 3000 K
const COOL := Color(0.86, 0.94, 1.0)         # LED, 4000 K
const PURPLE := Color(0.50, 0.28, 1.0)       # an LED whose phosphor came off
const COLD := Color(0.85, 0.42, 0.40)        # sodium that has just been lit
const DISTRICT := 340.0            # m, the piece of town that got its LEDs at the same time
const NEW := 0.62                  # share of those that have
const ON := 0.30                   # daylight (Weather.bright) at which a sensor closes, more or less,
const SPREAD := 0.07
const OFF := 1.75                  #   and how many times that it takes to open again
const WARMS := 0.05                # daylight further down until a sodium lamp is at full strength
const HEAD := 0.45                 # m around it a bullet counts
const RANGE := 90.0
const FIXED_AT := 10.0             # o'clock: the city has been round the dark ones by then
const UNSEEN := 150.0              # m, unless somebody is there
const OUT := 62.0                  # m round a power pole that is down there is no light
const POLES := 24                  # looked at each tick, one after the other
const STEP := 7.0                  # m along a shot between two looks around

signal power(lamps: Array)         # these lost it or have it again

class Lamp:
	var i := 0                     # its number in props
	var sodium := false
	var hue := Color.WHITE
	var fault := Fault.NONE
	var on_at := ON
	var salt := 0.0                # 0 .. 1

var props: Props
var combat: Combat
var weather: Weather = null
var all: Dictionary = {}           # number -> Lamp
var out: Dictionary = {}           # lamps without power -> true
var _wooden := PackedInt32Array()  # the power poles, numbers in props
var _down: Dictionary = {}         # those that are down
var _turn := 0
var _round := 0                    # which morning the city was last here


func setup(p_props: Props, p_combat: Combat, p_weather: Weather) -> void:
	props = p_props
	combat = p_combat
	weather = p_weather
	for i in props.list.size():
		if is_lamp(props.list[i][0]):
			all[i] = made(i, props.home[i].origin)
		elif String(props.list[i][0]).begins_with("powerpole"):
			_wooden.append(i)
	check_poles(_wooden)


func _ready() -> void:
	if combat != null:
		combat.shot.connect(_shot)
	props.changed.connect(func(i: int) -> void:
		if String(props.list[i][0]).begins_with("powerpole"):
			check_poles([i]))
	_round = morning_of(Clock.game_s)
	Clock.tick.connect(_tick)


func _tick(_dt: float) -> void:
	if not _wooden.is_empty():         # for what the host said, and for those that were put up again
		_turn = _turn + POLES if _turn + POLES < _wooden.size() else 0
		check_poles(_wooden.slice(_turn, _turn + POLES))
	if Clock.tick_count % 300 != 17 or not Net.is_host():
		return
	var today := morning_of(Clock.game_s)
	if today > _round and mend():
		_round = today


## Off its bolts, or so far over that it might as well be.
func is_down(i: int) -> bool:
	return props.flags(i) & Props.F.LOOSE != 0 or props.lean(i) > 0.75


## Which of these poles are down by now, and which lamps does that leave dark?
func check_poles(some: PackedInt32Array) -> void:
	var news := false
	for i: int in some:
		if is_down(i) != _down.has(i):
			news = true
			if _down.has(i):
				_down.erase(i)
			else:
				_down[i] = true
	if not news:
		return
	var was := out
	out = {}
	for i: int in _down:
		var at := props.home[i].origin
		for n: int in props.about(at, OUT):
			if all.has(n) and props.home[n].origin.distance_to(at) < OUT:
				out[n] = true
	power.emit(was.keys().filter(func(n: int) -> bool: return not out.has(n)) + out.keys().filter(func(n: int) -> bool: return not was.has(n)))


static func morning_of(game_s: float) -> int:
	return floori((game_s - FIXED_AT * Days.H) / Days.DAY)


## Host: new lamps in the ones that were shot out, where nobody watches. Are they all done?
func mend() -> bool:
	var done := true
	for i: int in all:
		if props.flags(i) != Props.F.DARK:
			continue
		var at := props.home[i].origin
		if props.players.bodies.values().any(func(b: Object) -> bool: return (b.at() as Vector3).distance_to(at) < UNSEEN):
			done = false
		else:
			props.put_back(i)
	return done


## A row of data/props.json that hangs a light over the street.
static func is_lamp(kind: Variant) -> bool:
	return (Props.rows[kind] as Dictionary).has("head")


## What stands there, from the place alone.
static func made(i: int, at: Vector3) -> Lamp:
	var l := Lamp.new()
	l.i = i
	var town := absi(hash(Vector2i(floori(at.x / DISTRICT), floori(at.z / DISTRICT)))) % 1000 / 1000.0
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(Vector2i(roundi(at.x * 10.0), roundi(at.z * 10.0)))
	l.sodium = town >= NEW
	if dice.randf() < 0.04:            # one that was swapped by itself, or forgotten
		l.sodium = not l.sodium
	l.hue = SODIUM if l.sodium else (WARM if town < NEW * 0.55 else COOL)
	l.salt = dice.randf()
	l.on_at = ON + dice.randf_range(-SPREAD, SPREAD)
	var luck := dice.randf()
	if luck < 0.015:
		l.fault = Fault.DEAD
	elif luck < 0.03:
		l.fault = Fault.STAYS_ON
	elif luck < 0.06:
		l.fault = Fault.CYCLES if l.sodium else Fault.FLICKERS
	elif luck < 0.075 and not l.sodium:
		l.fault = Fault.PURPLE
	return l


## How bright one is, 0 .. 1. bright: what its sensor sees, 0 .. 1; morning: the light is on its way up; t: s, any clock.
static func level(l: Lamp, bright: float, morning: bool, t: float) -> float:
	if l.fault == Fault.DEAD:
		return 0.0
	var at := l.on_at * (OFF if morning else 1.0)
	if bright >= at and l.fault != Fault.STAYS_ON:
		return 0.0
	var k := 1.0
	if l.sodium and not morning and l.fault != Fault.STAYS_ON:
		k = clampf((at - bright) / WARMS, 0.0, 1.0)
		k = lerpf(0.12, 1.0, k * k)
	match l.fault:
		Fault.CYCLES:                  # burns, goes out, cools, starts dim
			var round_ := 38.0 + 50.0 * l.salt
			var u := fposmod(t + l.salt * 900.0, round_)
			k *= 0.0 if u < round_ * 0.28 else lerpf(0.10, 1.0, smoothstep(0.28, 0.62, u / round_))
		Fault.FLICKERS:                # its driver is going: fine for a while, then a fit of it
			if fposmod(t * 0.07 + l.salt * 7.0, 1.0) < 0.45:
				k *= 1.0 if hash(floori(t * 11.0) + l.i * 7919) % 100 < 58 else 0.08
	return k


static func color(l: Lamp, how: float) -> Color:
	if l.fault == Fault.PURPLE:
		return PURPLE
	return COLD.lerp(l.hue, smoothstep(0.1, 0.7, how)) if l.sodium else l.hue


## Does it need looking at all the time, or only when the daylight changes?
static func restless(l: Lamp) -> bool:
	return l.fault == Fault.CYCLES or l.fault == Fault.FLICKERS


## 0 .. 1, now: also 0 for one that lies in the street, was shot out or has no power.
func now(i: int) -> float:
	if out.has(i) or props.flags(i) & (Props.F.LOOSE | Props.F.BROKEN | Props.F.AWAY | Props.F.DARK) != 0 or props.lean(i) > Poles.DARK:
		return 0.0
	return level(all[i], weather.bright if weather != null else 1.0, morning(), seconds())


func morning() -> bool:
	return weather != null and weather.hour() < Weather.NOON


static func seconds() -> float:
	return Clock.tick_count * Clock.DT


## World: where its light comes from.
func head(i: int) -> Vector3:
	var h: Array = props.row_of(i).head
	return props.spot(i, Vector3(float(h[0]), float(h[1]), float(h[2]))).origin


# ------------------------------------------------------------------------------------------------------------ shooting them
func _shot(_id: int, _gun: String, from: Vector3, rays: PackedVector3Array, _mine: bool) -> void:
	for ray in rays:
		if ray.y > -0.35:
			var i := hit(from, ray)
			if i >= 0:
				put_out(i)


## The lamp a bullet from there meets first, -1: none.
func hit(from: Vector3, ray: Vector3) -> int:
	var best := -1
	var near := RANGE
	var seen: Dictionary = {}
	var s := 0.0
	while s < RANGE:
		for i: int in props.about(from + ray * s, STEP):
			if seen.has(i) or not all.has(i):
				continue
			seen[i] = true
			if props.flags(i) & (Props.F.BROKEN | Props.F.AWAY | Props.F.DARK) != 0:
				continue
			var to := head(i) - from
			var along := to.dot(ray)
			if along > 0.0 and along < near and (to - ray * along).length() < HEAD:
				near = along
				best = i
		s += STEP
	if best >= 0 and combat != null and not combat._wall(from, from + ray * maxf(near - 0.6, 0.0)).is_empty():
		return -1
	return best


func put_out(i: int) -> void:
	if props.flags(i) & Props.F.DARK == 0:
		props.darken(i, head(i))
