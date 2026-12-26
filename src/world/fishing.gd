extends Node
## Fishing with a rod: cast, wait for a bite, strike, and get it in without the line breaking. From a boat that lies still, with
## the rods it has, or from wherever one stands at the water with one of one's own. A stand at every dock sells rods and buys
## fish. The host decides what bites and who wins; everybody sees the lines. data/water/fishing.json, docs/systems/fishing.md

const Body := preload("res://src/actors/body.gd")
const Players := preload("res://src/actors/players.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Berths := preload("res://src/vehicles/boat/berths.gd")
const Combat := preload("res://src/combat/combat.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Sea := preload("res://src/world/sea.gd")
const Cost := preload("res://src/core/cost.gd")
const PATH := "res://data/water/fishing.json"
enum S { WAIT, BITE, FIGHT, UP }
const EVERY := 3                   # ticks between two words to everybody
const STAND := 1.5                 # m from the stand
const SHOWN := 2.6                 # s it hangs on the line for everybody to see
const TETHER := 1.4                # m one can shuffle about with a line out
const OUT := 34.0                  # m of line there is
const SLACK := 3.2                 # s without any pull until it is off the hook
const DAY := 86400.0

signal noted(text: String)         # our own screen
signal pulled(peer: int, what: int)      # every machine: 0 a cast lands, 1 a bite, 2 it is up, 3 the line breaks

class Line:
	var peer := 0
	var from := Vector3.ZERO       # where they stood, in the boat's own space when they sit in one
	var at := Vector3.ZERO         # the float
	var s := S.WAIT
	var t := 0.0                   # s until the next thing
	var dip := 0.0                 # s left of a nibble
	var fish := ""
	var lb := 0.0
	var far := 0.0                 # m of line out
	var pull := 0.0                # 0 .. 1: at 1 it breaks
	var runs := false
	var turn := 0.0                # s until it changes its mind
	var tired := 0.0
	var slack := 0.0
	var held := false

static var table: Dictionary = {}

var players: Players
var cars: Cars
var combat: Combat
var weather: Node = null
var docks: Array = []
var _stalls: Array = []
var luck := ""                     # tests, pictures: that is what bites
var lines: Dictionary = {}         # host: peer -> Line
var seen: Dictionary = {}          # every machine: peer -> [x, z, state, pull 0 .. 1, m out, fish, lb, dip]
var mine: Dictionary = {}          # our own: {rod, fish: [[what, lb], ...], best: {what: lb}}
var _kept: Dictionary = {}         # host: key -> the same, and day, n


static func prepare() -> void:
	if table.is_empty():
		table = JSON.parse_string(FileAccess.get_file_as_string(PATH))


func setup(p_players: Players, p_cars: Cars, p_combat: Combat) -> void:
	prepare()
	players = p_players
	cars = p_cars
	combat = p_combat
	docks = players.spots.data.get("docks", [])


func _ready() -> void:
	Net.calls.on(&"fish_use", func(from: int, x: Variant) -> void: _use(from, float(x)), true)
	Net.calls.on(&"fish_reel", func(from: int, x: Variant) -> void:
		if lines.has(from):
			(lines[from] as Line).held = bool(x), true)
	Net.calls.on(&"fish_stop", func(from: int, _x: Variant) -> void: _off(from), true)
	Net.calls.on(&"fish_shop", func(from: int, _x: Variant) -> void: _deal(from), true)
	Net.calls.on(&"fish_lines", func(_from: int, x: Dictionary) -> void: seen = x)
	Net.calls.on(&"fish_mine", func(_from: int, x: Dictionary) -> void: mine = x)
	Net.calls.on(&"fish_note", func(_from: int, x: String) -> void: noted.emit(x))
	Net.calls.on(&"fish_pulled", func(_from: int, x: Array) -> void: pulled.emit(int(x[0]), int(x[1])))
	Clock.tick.connect(_tick)
	if not Net.is_host() or Game.state == null:
		return
	_kept = Game.state.people.get_or_add("fishing", {})
	Net.player_ready.connect(_tell)
	players.left.connect(func(peer: int) -> void: _off(peer))
	_tell.call_deferred(Net.my_peer())


func _exit_tree() -> void:
	for n: StringName in [&"fish_use", &"fish_reel", &"fish_stop", &"fish_shop", &"fish_lines", &"fish_mine", &"fish_note", &"fish_pulled"]:
		Net.calls.off(n)
	Clock.tick.disconnect(_tick)
	if Net.player_ready.is_connected(_tell):
		Net.player_ready.disconnect(_tell)


# ------------------------------------------------------------------------------------------------ what everybody works out
## The stand of each dock, world, without the height: src/world/docks.gd puts it on the deck.
static func stands(rows: Array) -> Array:
	return Berths.stalls(rows)


## Where a float would land if they cast that way now, or INF.
func spot(b: Body, yaw: float) -> Vector3:
	if b.health <= 0.0 or b.stun > 0.0 or b.holds != 0 or b.aiming or b.arms.raised > 0.0:
		return Vector3.INF
	var at := b.at()
	if b.mode == Body.Mode.RIDE:
		var r: Cars.Row = cars.rows.get(b.ride)
		if r == null or not Models.boat(r.model) or b.way_t < 1.0 or b.way_high or r.vel.length() > 0.9 or Models.row(r.model).shape.has("police"):
			return Vector3.INF
	elif b.mode != Body.Mode.GROUND or b.arms.armed() or b.velocity.length() > 0.5 or at.y > Sea.level + 7.0 or b.aboard != 0:
		return Vector3.INF
	var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))
	for m: float in table.cast:
		var p := at + dir * m
		if Sea.level - Sea.ground(p.x, p.z) > 1.2 and not Berths.beside(docks, p, 0.7) and _open(b, p):
			return Vector3(p.x, Sea.level, p.z)
	return Vector3.INF


## Nothing in between: no wall, no boat, no rail higher than a rod.
func _open(b: Body, p: Vector3) -> bool:
	var skip: Array[RID] = [b.get_rid()]
	if b.mode == Body.Mode.RIDE and (cars.rows[b.ride] as Cars.Row).car != null:
		skip.append((cars.rows[b.ride] as Cars.Row).car.get_rid())
	return combat._wall(b.at() + Vector3.UP * 2.1, p + Vector3.UP * 0.35, skip).is_empty()


func has_rod(b: Body) -> bool:
	return b.mode == Body.Mode.RIDE or bool(mine.get("rod", false))


## The stand somebody is at, or -1.
func at_stand(b: Body) -> int:
	if b.mode != Body.Mode.GROUND or b.holds != 0 or b.at().y > Sea.level + 2.0:      # asked every frame, all over town
		return -1
	if _stalls.is_empty():
		_stalls = stands(docks)
	for i in _stalls.size():
		if Vector2(b.at().x - float(_stalls[i].x), b.at().z - float(_stalls[i].z)).length() < STAND:
			return i
	return -1


static func worth(list: Array) -> int:
	var sum := 0.0
	for f: Array in list:
		sum += float(f[1]) * float(table.fish[f[0]].price)
	return ceili(sum)


# ---------------------------------------------------------------------------------------------------------------- the host
func _of(peer: int) -> Dictionary:
	var k: Dictionary = _kept.get_or_add(Wallet.key_of(peer), {"rod": false, "fish": [], "best": {}, "day": 0, "n": 0})
	var day := int(Clock.game_s / DAY)
	if int(k.day) != day:
		k.day = day
		k.n = 0
	return k


func _tell(peer: int) -> void:
	var k := _of(peer)
	Net.calls.send(&"fish_mine", {"rod": k.rod, "fish": k.fish, "best": k.best}, peer)


func _note(peer: int, text: String) -> void:
	Net.calls.send(&"fish_note", text, peer)


## More than anybody may take home in a day, and still with them.
func over(peer: int) -> bool:
	return int(_of(peer).n) > int(table.limit) and not (_of(peer).fish as Array).is_empty()


func take(peer: int) -> void:
	_of(peer).fish = []
	_tell(peer)


## The button: a cast, the strike, or the line in again.
func _use(peer: int, yaw: float) -> void:
	var b: Body = players.bodies.get(peer)
	if b == null:
		return
	if lines.has(peer):
		var l: Line = lines[peer]
		if l.s == S.BITE:
			l.s = S.FIGHT
			l.pull = 0.3
			l.runs = true
			l.turn = 0.5
			l.held = true
		elif l.s == S.WAIT:            # too early, or enough of it
			_off(peer)
		return
	var k := _of(peer)
	if b.mode != Body.Mode.RIDE and not bool(k.rod):
		return
	if (k.fish as Array).size() >= int(table.cooler):
		_note(peer, "YOUR COOLER IS FULL")
		return
	var at := spot(b, yaw)
	if at == Vector3.INF:
		return
	var l := Line.new()
	l.peer = peer
	l.from = _stands(b)
	l.at = at
	l.far = Vector2(at.x - b.at().x, at.z - b.at().z).length()
	l.t = _patience()
	lines[peer] = l
	Net.calls.send(&"fish_pulled", [peer, 0])
	_share()


## Theirs, against the boat when they sit in one.
func _stands(b: Body) -> Vector3:
	return Vector3.ZERO if b.mode == Body.Mode.RIDE else b.at()


func _off(peer: int) -> void:
	if lines.erase(peer):
		_share()


func _patience() -> float:
	var h := fposmod(Clock.game_s, DAY) / 3600.0
	var many := 1.0 + 0.35 * absf(Sea.rising)      # they feed while the water moves
	for x: Array in table.busy:
		if h >= float(x[0]) and h < float(x[1]):
			many *= float(x[2])
	return Game.state.rng.stream("fishing").randf_range(float(table.wait[0]), float(table.wait[1])) / many


## What is down there that would bite now.
func _bites(l: Line, boat: bool) -> String:
	if luck != "":
		return luck
	var h := fposmod(Clock.game_s, DAY) / 3600.0
	var deep := Sea.level - Sea.ground(l.at.x, l.at.z)
	var some: Array = []
	var sum := 0.0
	for f: String in table.fish:
		var row: Dictionary = table.fish[f]
		if deep < float(row.deep[0]) or deep > float(row.deep[1]) or bool(row.get("boat", false)) and not boat:
			continue
		if row.has("from"):
			var a := float(row.from[0])
			var z := float(row.from[1])
			if (h < a or h > z) if a < z else (h < a and h > z):
				continue
		sum += float(row.weight)
		some.append([f, sum])
	var x := Game.state.rng.stream("fishing").randf() * sum
	for s: Array in some:
		if x <= float(s[1]):
			return s[0]
	return "kelp"


func _tick(dt: float) -> void:
	if not Net.is_host() or lines.is_empty():
		return
	var t0 := Cost.begin()
	for peer: int in lines.keys():
		_step(lines[peer], dt)
	if Clock.tick_count % EVERY == 0:
		_share()
	Cost.end(&"fishing", t0)


func _step(l: Line, dt: float) -> void:
	var b: Body = players.bodies.get(l.peer)
	if b == null or b.health <= 0.0 or b.stun > 0.0 or b.aiming or not b.mode in [Body.Mode.RIDE, Body.Mode.GROUND] or b.mode == Body.Mode.RIDE and (b.way_high or b.velocity.length() > 1.6) \
			or (l.from == Vector3.ZERO) != (b.mode == Body.Mode.RIDE) or l.from != Vector3.ZERO and _stands(b).distance_to(l.from) > TETHER:
		_off(l.peer)
		return
	var dice := Game.state.rng.stream("fishing")
	l.t -= dt
	l.dip = maxf(l.dip - dt, 0.0)
	match l.s:
		S.WAIT:
			if l.t < 5.0 and l.dip <= 0.0 and dice.randf() < dt * 0.55:      # it has a look at it first
				l.dip = 0.35
			if l.t <= 0.0:
				l.fish = _bites(l, b.mode == Body.Mode.RIDE)
				var row: Dictionary = table.fish[l.fish]
				l.lb = snappedf(lerpf(float(row.lb[0]), float(row.lb[1]), pow(dice.randf(), 2.2)), 0.1)
				l.s = S.BITE
				l.t = float(table.strike)
				Net.calls.send(&"fish_pulled", [l.peer, 1])
		S.BITE:
			if l.t < -0.25:            # and what the way to us and back takes
				l.s = S.WAIT
				l.t = _patience() * 0.7
		S.FIGHT:
			_fight(l, b, dt, dice)
		S.UP:
			if l.t <= 0.0:
				_off(l.peer)


func _fight(l: Line, b: Body, dt: float, dice: RandomNumberGenerator) -> void:
	var row: Dictionary = table.fish[l.fish]
	var heavy := inverse_lerp(float(row.lb[0]), float(row.lb[1]), l.lb)
	var strong := float(row.strong) * lerpf(0.75, 1.1, heavy)
	l.turn -= dt
	if l.turn <= 0.0:
		l.runs = not l.runs
		l.turn = dice.randf_range(0.8, 2.1) if l.runs else dice.randf_range(1.0, 2.4) * (1.0 + l.tired)
		if l.runs:
			l.tired = minf(l.tired + 0.075, 0.55)
	var pull := strong * (1.0 if l.runs else 0.28) * (1.0 - l.tired)
	if l.held:
		l.far -= float(table.reel) * (1.0 - 0.85 * minf(pull, 1.0)) * dt
		l.pull += (pull * 1.75 - 0.24) * dt
		l.slack = 0.0
	else:
		l.far += pull * 3.4 * dt
		l.pull -= 0.75 * dt
		l.slack = l.slack + dt if l.pull <= 0.0 else 0.0
	l.pull = clampf(l.pull, 0.0, 1.0)
	if l.pull >= 1.0 or l.far > OUT:
		_note(l.peer, "THE LINE BROKE")
		Net.calls.send(&"fish_pulled", [l.peer, 3])
		_off(l.peer)
		return
	if l.slack > SLACK:
		_note(l.peer, "IT GOT AWAY")
		_off(l.peer)
		return
	# The float comes in with it, to and fro.
	var at := b.at()
	var to := Vector3(l.at.x - at.x, 0.0, l.at.z - at.z).normalized()
	to = to.rotated(Vector3.UP, sin(l.t * 1.3) * 0.5 * pull * dt)
	l.at = Vector3(at.x, 0.0, at.z) + to * maxf(l.far, 1.6)
	if l.far <= 2.0:
		l.s = S.UP
		l.t = SHOWN
		_lands(l)


func _lands(l: Line) -> void:
	var row: Dictionary = table.fish[l.fish]
	var k := _of(l.peer)
	Net.calls.send(&"fish_pulled", [l.peer, 2])
	if float(row.price) <= 0.0:
		_note(l.peer, "CAUGHT %s" % row.name)
		return
	(k.fish as Array).append([l.fish, l.lb])
	k.n = int(k.n) + 1
	if l.lb > float((k.best as Dictionary).get(l.fish, 0.0)):
		k.best[l.fish] = l.lb
	_note(l.peer, "CAUGHT %s, %.1f LB" % [row.name, l.lb])
	_tell(l.peer)


## At the stand: what is in the cooler for cash, or a rod.
func _deal(peer: int) -> void:
	var b: Body = players.bodies.get(peer)
	if b == null or at_stand(b) < 0:
		return
	var k := _of(peer)
	if not (k.fish as Array).is_empty():
		var sum := worth(k.fish)
		k.fish = []
		Wallet.change(peer, sum, &"fish")
		_note(peer, "SOLD FOR $%d" % sum)
	elif not bool(k.rod):
		if not Wallet.pay(peer, int(table.rod), &"rod"):
			_note(peer, "NOT ENOUGH ON YOU")
			return
		k.rod = true
		_note(peer, "A ROD OF YOUR OWN")
	_tell(peer)


func _share() -> void:
	var out := {}
	for peer: int in lines:
		var l: Line = lines[peer]
		out[peer] = [snappedf(l.at.x, 0.01), snappedf(l.at.z, 0.01), l.s, snappedf(l.pull, 0.01), snappedf(l.far, 0.1), l.fish if l.s >= S.FIGHT else "", l.lb, l.dip > 0.0]
	Net.calls.send(&"fish_lines", out)
