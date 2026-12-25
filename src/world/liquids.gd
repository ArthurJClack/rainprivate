extends Node
## What runs out of things and over the ground: fuel, oil, water, blood, paint; and fire, once somebody lights it. The puddles
## are src/world/spill.gd, the numbers data/liquids.json, what it looks like src/view/liquids_view.gd. docs/systems/liquids.md
##
## The host says what is spilled where and which square catches fire, each with the step of that puddle. Every machine runs the
## same puddles from it, a moment behind. Once a second the host sends a mark of each; whoever got something else asks for all of it.
##
## What fire does to people, cars and things is the host's alone.

const Spill := preload("res://src/world/spill.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Arms := preload("res://src/combat/arms.gd")
const Combat := preload("res://src/combat/combat.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Props := preload("res://src/props/props.gd")
const Underfoot := preload("res://src/world/underfoot.gd")
const Origin := preload("res://src/world/origin.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/liquids.json"
const EVERY := 6                   # ticks a step takes: 0.2 s
const MOST := 28                   # puddles
const JOIN := 300                  # squares: a bigger puddle doesn't take any more in
const FAR := 190.0                 # m at which somebody hears of one
const GONE := 260.0                # and at which nobody is left to see it
const REACH := 1.25                # m to light one
const LIGHT := 1 << 27             # what near() says for it
const POUR := 150                  # ml a step out of a can
const SEARS := 5.0                 # health a step in the flames
const ALIGHT := 20                 # steps clothes burn on
const COOKS := 34                  # steps a car stands in the fire before its tank goes
const HOT := 14                    # and wood until it falls apart
const JET := 1400                  # ml a step out of a hydrant that is gone
const BLEEDS := 1300               # ml, whoever dies

signal boomed(at: Vector3, power: float)       # everywhere
signal lighted(at: Vector3)                    # everywhere
signal dropped(kind: String, at: Vector3, high: float)     # everywhere: it falls on the ground here, from that high

static var table: Dictionary = {}

var world: Origin
var players: Players
var combat: Combat
var cars: Cars
var props: Props
var loads: Node = null             # src/smuggling/loads.gd
var minds: Node = null
var residents: Node = null
var weather: Node = null
var left: Node = null
var pools: Dictionary = {}         # number -> Spill
var flames: Dictionary = {}        # square -> [Spill, number in it], every machine
var alight: Dictionary = {}        # person -> steps they burn on, host
var torches: Array = []            # who burns, every machine
var by := 0                        # host: who lit the last fire
var used: Dictionary = {"booms": 0, "burned": 0, "wood": 0, "asked": 0, "slipped": 0}      # for tests
var _next := 1
var _host_step: Dictionary = {}    # client: number -> [step, mark] as the host had it
var _marks: Dictionary = {}        # client: number -> {step: mark}, our own lately
var _late: Dictionary = {}         # client: number -> {step: [events]}
var _knows: Dictionary = {}        # host: peer -> {number: true}
var _news: Dictionary = {}         # host: number -> events of this step
var _heat: Dictionary = {}         # host: "c" + car or "p" + prop -> steps in the fire
var _leaks: Dictionary = {}        # host: car -> {kind: [ml a step, ml left, where on the car, ml waiting]}
var _drums: Dictionary = {}        # host: number of a barrel -> [ml a step, ml that can run out, height, turn]
var _pours: Dictionary = {}        # host: peer -> load
var _wounds: Dictionary = {}       # host: person -> ml still to come
var _slips: Dictionary = {}        # person -> tick until which they don't fall again
var _dice: RandomNumberGenerator = null


static func prepare() -> void:
	if table.is_empty():
		table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))


func setup(p_world: Origin, p_players: Players, p_combat: Combat, p_cars: Cars, p_props: Props) -> void:
	prepare()
	world = p_world
	players = p_players
	combat = p_combat
	cars = p_cars
	props = p_props


func _ready() -> void:
	Underfoot.slick = {}
	Net.calls.on(&"spill", _told)
	Net.calls.on(&"spill_all", func(_from: int, d: Dictionary) -> void: _take(d))
	Net.calls.on(&"spill_mark", _compare)
	Net.calls.on(&"spill_ask", func(from: int, n: int) -> void:
		if Net.is_host() and pools.has(n):
			used.asked += 1
			Net.calls.send(&"spill_all", (pools[n] as Spill).pack(), from))
	Net.calls.on(&"boom", func(_from: int, x: Array) -> void: boomed.emit(Vector3(x[0], x[1], x[2]), float(x[3])))
	Net.calls.on(&"torches", func(_from: int, x: Array) -> void: torches = x)
	Net.calls.on(&"tank", func(_from: int, x: Array) -> void: _drain(int(x[0]), float(x[1])))
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).fuel = self)
	for b: Body in players.bodies.values():
		b.fuel = self
	Clock.tick.connect(_tick)
	if Net.is_host() and Game.state != null:
		_dice = Game.state.rng.stream("liquids")
		props.struck.connect(_pierced)
		props.broke.connect(func(i: int, _at: Vector3, _v: Vector3) -> void: _drums.erase(i))
		cars.bodywork.bent.connect(_holed)
		combat.struck.connect(_bullet)
		combat.hit.connect(_hurt)
		players.left.connect(func(peer: int) -> void:
			_knows.erase(peer)
			_pours.erase(peer))


func _exit_tree() -> void:
	Underfoot.slick = {}
	for n: StringName in [&"spill", &"spill_all", &"spill_mark", &"spill_ask", &"boom", &"tank", &"torches"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)


# ------------------------------------------------------------------------------------------------------------- the ground
## What lies under a square: things and people don't count, they come and go.
func _ground(from: Vector2i, to: Vector2i, h: int) -> Array:
	var y := h / 1000.0
	var side := Spill.SIDE
	var a := Vector3((from.x + 0.5) * side, y, (from.y + 0.5) * side)
	var b := Vector3((to.x + 0.5) * side, y, (to.y + 0.5) * side)
	if from != to and not _hit(a + Vector3.UP * 0.14, b + Vector3.UP * 0.14).is_empty():
		return [Spill.NONE, false]
	var down := _hit(b + Vector3.UP * (0.13 if from != to else 0.5), b + Vector3.DOWN * 4.0)
	if down.is_empty():
		return [Spill.NONE, false]
	return [roundi((down.position as Vector3).y * 200.0) * 5, String(Underfoot.surface(down.collider, int(down.shape), int(down.face_index), down.position)) in ["dirt", "grass", "forest_floor", "sand", "gravel", "mud", "leaves"]]


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(world.from_world(from.x, from.y, from.z), world.from_world(to.x, to.y, to.z), 1)
	var but: Array[RID] = []
	for k in 4:
		q.exclude = but
		var h := world.get_world_3d().direct_space_state.intersect_ray(q)
		if h.is_empty() or h.collider is StaticBody3D:
			return h
		but.append(h.rid)
	return {}


# ------------------------------------------------------------------------------------------------------------- what is spilled
## Host: that much of it lands here. world.
func spill(kind: String, at: Vector3, amount: int) -> void:
	if amount <= 0 or not Net.is_host() or players.solids != null and not players.solids.ready_at(at.x, at.z):
		return
	var c := Spill.square(at.x, at.z)
	var p := _pool_for(kind, c, at.y)
	if p == null:
		return
	_do(p, ["d", c.x, c.y, snappedf(at.y, 0.01), amount])


func _pool_for(kind: String, c: Vector2i, y: float) -> Spill:
	for p: Spill in pools.values():
		if p.kind != kind:
			continue
		if p.index.has(c):
			return p
		if p.squares.size() < JOIN:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				if p.index.has(c + d) and absf(p.high[p.index[c + d]] / 1000.0 - y) < 1.0:
					return p
	if pools.size() >= MOST:
		var old: Spill = null
		for p: Spill in pools.values():
			if p.lit.is_empty() and (old == null or p.total() < old.total()):
				old = p
		if old == null:
			return null
		_forget(old.id)
	var p := Spill.new(_next, kind, table.rows[kind])
	p.ground = _ground
	_next += 1
	pools[p.id] = p
	for peer: int in _knows:
		if _near(peer, Vector3(c.x * Spill.SIDE, y, c.y * Spill.SIDE)):
			_knows[peer][p.id] = true
			Net.calls.send(&"spill_all", p.pack(), peer)
	return p


## Host: this happens to a puddle now, here and on every machine that knows it.
func _do(p: Spill, e: Array) -> void:
	_apply(p, e)
	(_news.get_or_add(p.id, []) as Array).append(e)


func _apply(p: Spill, e: Array) -> void:
	match String(e[0]):
		"d":
			dropped.emit(p.kind, Vector3((int(e[1]) + 0.5) * Spill.SIDE, float(e[3]), (int(e[2]) + 0.5) * Spill.SIDE), 0.4)
			p.drop(Vector2i(int(e[1]), int(e[2])), float(e[3]), int(e[4]))
		"l":
			if int(e[1]) < p.squares.size():
				p.light(int(e[1]))
				var c := p.squares[int(e[1])]
				lighted.emit(Vector3((c.x + 0.5) * Spill.SIDE, p.high[int(e[1])] / 1000.0, (c.y + 0.5) * Spill.SIDE))
		"o":
			for i: int in e[1]:
				if i < p.squares.size():
					p.put_out(i)


func _forget(n: int) -> void:
	pools.erase(n)
	_news.erase(n)
	for peer: int in _knows:
		if (_knows[peer] as Dictionary).erase(n):
			Net.calls.send(&"spill", [n, -1, []], peer)


## Host: a spark. True if something caught fire.
func ignite(at: Vector3, r: float, who: int) -> bool:
	var best: Spill = null
	var number := -1
	var least := r * r
	for p: Spill in pools.values():
		if not p.burns():
			continue
		for i in _squares_near(p, at, r):
			var c := p.squares[i]
			var d := Vector2((c.x + 0.5) * Spill.SIDE - at.x, (c.y + 0.5) * Spill.SIDE - at.z).length_squared()
			if d < least + 0.25 and absf(p.high[i] / 1000.0 - at.y) < 1.2 and p.can_light(i):
				least = d
				best = p
				number = i
	if best == null:
		return false
	by = who
	_do(best, ["l", number])
	return true


static func _squares_near(p: Spill, at: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var a := Spill.square(at.x - r, at.z - r)
	var b := Spill.square(at.x + r, at.z + r)
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			var i := int(p.index.get(Vector2i(x, z), -1))
			if i >= 0:
				out.append(i)
	return out


## What lies at someone's feet: [kind, ml], the most of it, or [].
func under(at: Vector3, least: int = 60) -> Array:
	var c := Spill.square(at.x, at.z)
	var out: Array = []
	for p: Spill in pools.values():
		var i := int(p.index.get(c, -1))
		if i >= 0 and p.ml[i] >= least and absf(p.high[i] / 1000.0 - at.y) < 0.6 and (out.is_empty() or p.ml[i] > int(out[1])):
			out = [p.kind, p.ml[i]]
	return out


## 0: not on fire, 1: their clothes are, 2: and the ground they are on.
func ablaze(id: int, at: Vector3) -> int:
	return 0 if not alight.has(id) else (2 if burning(at) else 1)


func burning(at: Vector3, r: float = 0.4) -> bool:
	if flames.is_empty():
		return false
	var a := Spill.square(at.x - r, at.z - r)
	var b := Spill.square(at.x + r, at.z + r)
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			var f: Array = flames.get(Vector2i(x, z), [])
			if not f.is_empty() and at.y - (f[0] as Spill).high[int(f[1])] / 1000.0 < 1.6 and at.y - (f[0] as Spill).high[int(f[1])] / 1000.0 > -0.6:
				return true
	return false


## Host: water from a hose on what burns round there. share: of it that goes out. How many squares did.
func douse(at: Vector3, r: float, share: float) -> int:
	var out := 0
	for c: Vector2i in flames.keys():
		var f: Array = flames[c]
		var p: Spill = f[0]
		var i := int(f[1])
		if Vector2((c.x + 0.5) * Spill.SIDE - at.x, (c.y + 0.5) * Spill.SIDE - at.z).length_squared() > r * r or absf(p.high[i] / 1000.0 - at.y) > 2.5:
			continue
		if p.fire[i] != 0 and _dice.randf() < share:
			_do(p, ["o", PackedInt32Array([i])])
			out += 1
	for key: String in _heat.keys():       # what was about to go cools down again
		if _dice.randf() < share:
			_heat[key] = maxi(int(_heat[key]) - 6, 0)
	return out


# ------------------------------------------------------------------------------------------- asked by a body, on every machine
func near(b: Body) -> int:
	return LIGHT if b.mode == Body.Mode.GROUND and b.stance == Body.Stance.CROUCH and b.holds == 0 and b.arms.cur == Arms.Slot.FISTS and not _fuel_by(b).is_empty() else 0


func _fuel_by(b: Body) -> Array:
	for p: Spill in pools.values():
		if p.burns():
			for i in _squares_near(p, b.at() + b.forward() * 0.6, REACH):
				if p.can_light(i) and absf(p.high[i] / 1000.0 - b.at().y) < 1.0:
					return [p, i]
	return []


func handle(b: Body) -> Vector3:
	var f := _fuel_by(b)
	if f.is_empty():
		return Vector3.INF
	var c := (f[0] as Spill).squares[int(f[1])]
	return Vector3((c.x + 0.5) * Spill.SIDE, b.at().y + 0.1, (c.y + 0.5) * Spill.SIDE)


func use(b: Body) -> void:
	if not Net.is_host() or b.again:
		return
	var peer := int(players.bodies.find_key(b)) if players.bodies.values().has(b) else 0
	if ignite(b.at() + b.forward() * 0.7, REACH, Players.id_of(peer)) and minds != null:
		minds.deed("arson", Players.id_of(peer), b.at())


## Host: a can in somebody's hands, tipped or put upright again.
func pour(peer: int, l: RefCounted) -> void:
	if _pours.has(peer):
		_pours.erase(peer)
	else:
		_pours[peer] = l


## Is the can with that number (+ 1) being poured out? Only the host knows.
func tips(id: int) -> bool:
	return _pours.values().any(func(l: RefCounted) -> bool: return l.n + 1 == id)


func pouring(peer: int) -> bool:
	return _pours.has(peer)


# --------------------------------------------------------------------------------------------------------------- every tick
func _tick(_dt: float) -> void:
	var t0 := Cost.begin()
	var now := Clock.tick_count
	for n: int in pools.keys():
		if (now + n) % EVERY != 0:
			continue
		var p: Spill = pools[n]
		if not Net.is_host():
			_client_step(p)
			continue
		_send(p)
		p.go()
		if p.step % 5 == 0:
			_mark(p)
		if p.dry() and p.step > 50 and (not p.row.has("stains") and p.burnt.find(1) < 0 or p.step > 9000) or p.step % 25 == 0 and not _anybody(p):
			_forget(n)
	if now % EVERY == 1:
		_find_flames()
		_grease()
	if Net.is_host() and _dice != null:
		if now % 15 == 3:
			for peer: int in players.bodies:
				if peer != Net.my_peer() and Net.is_ready(peer):
					_catch_up(peer)
		if now % EVERY == 2:
			_run_out()
		if now % EVERY == 4 and not (flames.is_empty() and alight.is_empty() and _heat.is_empty() and torches.is_empty()):
			_scorch()
		if now % 3 == 0 and not Underfoot.slick.is_empty():
			_slip()
	Cost.end(&"liquids", t0)


func _find_flames() -> void:
	flames.clear()
	for p: Spill in pools.values():
		for i: int in p.lit:
			flames[p.squares[i]] = [p, i]


## Where tires and shoes have less to hold on to.
func _grease() -> void:
	var out: Dictionary = {}
	for p: Spill in pools.values():
		var g := float(p.row.grip)
		if g < 0.95:
			for i in p.squares.size():
				if p.ml[i] > 50 and p.fire[i] == 0 and (not out.has(p.squares[i]) or float(out[p.squares[i]][0]) > g):
					out[p.squares[i]] = [g, p.high[i] / 1000.0, float(p.row.slip)]
	Underfoot.slick = out


func _slip() -> void:
	var all := players.everyone()
	for id: int in all:
		var b: Body = all[id]
		if b.mode != Body.Mode.GROUND or b.stun > 0.0 or Clock.tick_count < int(_slips.get(id, 0)):
			continue
		var s: Array = Underfoot.slick.get(Spill.square(b.at().x, b.at().z), [])
		var v := Vector2(b.velocity.x, b.velocity.z).length()
		if not s.is_empty() and float(s[2]) > 0.0 and v > float(s[2]) and absf(float(s[1]) - b.at().y) < 0.4:
			_slips[id] = Clock.tick_count + 4 * Clock.TICK_HZ
			used.slipped += 1
			combat.knock(id, Vector3.UP * 1.2, 0.25)


# ------------------------------------------------------------------------------------------------------ what it runs out of
## A bullet hit a thing. Barrels run out as far down as the hole.
func _pierced(i: int, at: Vector3, energy: float) -> void:
	if String(props.list[i][0]) != "barrel" or energy < 200.0:
		return
	var kind := drum_of(i)
	if kind == "":
		return
	var xf := props.place(i)
	var y := (xf.affine_inverse() * at).y / 0.88
	var lies := absf(xf.basis.y.y) < 0.5
	var had := int((_kept() as Dictionary).get(i, int(table.drum) * 1000))
	var over := had - roundi(int(table.drum) * 1000 * (clampf(y, 0.0, 1.0) if not lies else clampf((at.y - xf.origin.y) / 0.58 + 0.5, 0.0, 1.0)))
	if over <= 0:
		return
	var d: Array = _drums.get_or_add(i, [0, 0, at.y, xf.affine_inverse() * at])
	d[0] = mini(int(d[0]) + 190, 900)
	d[1] = maxi(int(d[1]), over)
	d[3] = xf.affine_inverse() * at


## What is in a barrel, always the same for its number, "" = nothing.
static func drum_of(i: int) -> String:
	prepare()
	var roll := hash(i * 7919 + 13) % 100
	for b: Array in table.barrels:
		roll -= int(b[1])
		if roll < 0:
			return String(b[0])
	return ""


func _kept() -> Dictionary:
	return Game.state.left.get_or_add("drums", {})


## A bullet or a crash: is there a hole in the tank, the sump or the radiator?
func _holed(r: Cars.Row, b: PackedByteArray) -> void:
	if b.size() != Dents.BLOW or r.shape == null:
		return
	var s: Dictionary = Models.row(r.model).shape
	var p: Vector3 = r.shape.where(b)
	var low := p.y < float(s.belt) * 0.55 - float(s.ride)
	if b[0] == Dents.Kind.SHOT and b[10] == 255:
		if p.z > float(s.back) - 1.35 and low:
			leak(r, "gas", 90, p)
		elif p.z < float(s.nose) + 0.45:
			leak(r, "coolant", 45, p, 6000)
		elif p.z < float(s.nose) + 1.5 and low:
			leak(r, "oil", 30, p, 4200)
	elif b[0] == Dents.Kind.CRASH:
		var dv := Dents.speed_of(b)
		if dv > 9.0 and p.z < 0.0:
			leak(r, "coolant", 60, Vector3(0, 0, float(s.nose) + 0.4), 6000)
		if dv > 14.0:
			leak(r, "gas" if p.z > 0.0 else "oil", 50, Vector3(0, 0, float(s.back) - 0.9 if p.z > 0.0 else float(s.nose) + 1.2), 30000 if p.z > 0.0 else 4200)


## Host: it runs out of a car from now on. more: ml a step.
func leak(r: Cars.Row, kind: String, more: int, at: Vector3, holds: int = 0) -> void:
	if kind in ["gas", "oil"] and Models.row(r.model).has("electric"):
		return                         # it has neither
	var l: Dictionary = _leaks.get_or_add(r.id, {})
	if not l.has(kind):
		l[kind] = [0, holds if holds > 0 else roundi(fuel_of(r) * 1000.0), at, 0]
	l[kind][0] = mini(int(l[kind][0]) + more, 260)


## Liters in the tank, as far as we know.
static func fuel_of(r: Cars.Row) -> float:
	return r.car.fuel_l if r.car != null and not r.far else float(r.kept.get("fuel", 32.0))


func _run_out() -> void:
	for id: int in _leaks.keys():
		var r: Cars.Row = cars.rows.get(id)
		if r == null:
			_leaks.erase(id)
			continue
		var all: Dictionary = _leaks[id]
		for kind: String in all.keys():
			var l: Array = all[kind]
			var out := mini(int(l[0]), int(l[1]))
			l[1] = int(l[1]) - out
			l[3] = int(l[3]) + out
			if out == 0 and int(l[3]) == 0:
				all.erase(kind)
				continue
			if kind == "gas" and Clock.tick_count % 30 < EVERY:
				_tell_tank(r, out * 5 / 1000.0)
			if int(l[3]) >= 90 or out == 0:
				var at := r.xf() * ((l[2] as Vector3) * Vector3(0.8, 0, 1))
				spill(kind, Vector3(at.x, r.at.y, at.z), int(l[3]))
				l[3] = 0
		if all.is_empty():
			_leaks.erase(id)
	for i: int in _drums.keys():
		var d: Array = _drums[i]
		var out := mini(int(d[0]), int(d[1]))
		if out <= 0 or props.broken(i):
			_drums.erase(i)
			continue
		d[1] = int(d[1]) - out
		var kept := _kept()
		kept[i] = int(kept.get(i, int(table.drum) * 1000)) - out
		var hole := props.place(i) * (d[3] as Vector3)
		var mid := props.place(i) * Vector3(0, 0.44, 0)
		var off := ((hole - mid) * Vector3(1, 0, 1)).normalized() * 0.3
		spill(drum_of(i), Vector3(hole.x, mid.y - 0.3, hole.z) + off, out)
	for peer: int in _pours.keys():
		var b: Body = players.bodies.get(peer)
		var l: RefCounted = _pours[peer]
		if b == null or b.holds != l.n + 1 or b.mode != Body.Mode.GROUND or (l.rec.stacks as Array).is_empty():
			_pours.erase(peer)
			continue
		var s: Array = l.rec.stacks[-1]
		if s[0] != "gas":
			_pours.erase(peer)
			continue
		l.rec["poured"] = int(l.rec.get("poured", 0)) + POUR
		while int(l.rec.poured) >= 250 and int(s[1]) > 0:
			l.rec.poured = int(l.rec.poured) - 250
			s[1] = int(s[1]) - 1
		if int(s[1]) <= 0:
			(l.rec.stacks as Array).pop_back()
			_pours.erase(peer)
		if Clock.tick_count % 30 < EVERY or int(s[1]) <= 0:
			loads.bags.weigh(l)
		var at := b.at() + b.forward() * 0.45
		spill("gas", Vector3(at.x, b.at().y + 0.2, at.z), POUR)
	for i: int in props.moved:
		if props.flags(i) & Props.F.JET:
			var at := props.home[i].origin
			spill("water", at + Vector3(_dice.randf_range(-0.7, 0.7), 0.2, _dice.randf_range(-0.7, 0.7)), JET)
	for id: int in _wounds.keys():
		var b: Body = players.strays.get(id)
		if b == null or int(_wounds[id]) <= 0:
			_wounds.erase(id)
			continue
		_wounds[id] = int(_wounds[id]) - 40
		if b.is_on_floor():
			spill("blood", b.at() + Vector3.UP * 0.1, 40)


func _tell_tank(r: Cars.Row, liters: float) -> void:
	if r.far:
		Net.calls.send(&"tank", [r.id, liters], int(r.riders.get(0, 0)))
	else:
		_drain(r.id, liters)


func _drain(id: int, liters: float) -> void:
	var r: Cars.Row = cars.rows.get(id)
	if r == null:
		return
	if r.car != null:
		r.car.fuel_l = maxf(r.car.fuel_l - liters, 0.0)
	elif r.kept.has("fuel"):
		r.kept.fuel = maxf(float(r.kept.fuel) - liters, 0.0)


## Who dies bleeds.
func _hurt(id: int, _zone: int, _at: Vector3, _by: int, _took: float, health: float, sure: bool) -> void:
	if sure and health <= 0.0 and players.strays.has(id):
		_wounds[id] = BLEEDS


## Sparks where a bullet strikes: in a puddle, or on a car that stands in one.
func _bullet(at: Vector3, _normal: Vector3, material: String, what: String, bullet: Combat.Ballistics.Bullet) -> void:
	if bullet == null or what == "out" or pools.is_empty() or material == "flesh":
		return
	var r := 0.5 if material != "sheet_metal" else 1.6
	for p: Spill in pools.values():
		if p.burns() and _dice.randf() < float(p.row.catch) * (1.0 if material != "sheet_metal" else 0.5):
			for i in _squares_near(p, at, r):
				if p.can_light(i) and absf(p.high[i] / 1000.0 - at.y) < (0.3 if material != "sheet_metal" else 1.2):
					by = bullet.shooter
					_do(p, ["l", i])
					if minds != null:
						minds.deed("arson", bullet.shooter, at)
					return


# -------------------------------------------------------------------------------------------------- host: what fire does
func _scorch() -> void:
	# Puddles light each other, and water puts them out.
	for c: Vector2i in flames:
		var f: Array = flames[c]
		var mine: Spill = f[0]
		var i := int(f[1])
		for p: Spill in pools.values():
			if p == mine:
				continue
			var n := int(p.index.get(c, -1))
			if n < 0 or absi(p.high[n] - mine.high[i]) > 400:
				for d: Vector2i in Spill.NEXT:
					n = int(p.index.get(c + d, -1))
					if n >= 0 and p.can_light(n) and absi(p.high[n] - mine.high[i]) < 400 and mine.step - mine.fire[i] > 1:
						_do(p, ["l", n])
				continue
			if p.can_light(n) and mine.step - mine.fire[i] > 0:
				_do(p, ["l", n])
			elif p.kind == "water" and p.ml[n] > 260 and mine.fire[i] != 0:
				_do(mine, ["o", PackedInt32Array([i])])
	_rain_on_fire()
	var people := players.everyone()
	for id: int in people:
		var b: Body = people[id]
		if b.mode == Body.Mode.RIDE or b.stun >= Body.OUT and b.health <= 0.0:
			continue
		if burning(b.at()):
			alight[id] = ALIGHT
		if not alight.has(id):
			continue
		alight[id] = int(alight[id]) - (4 if b.stance == Body.Stance.PRONE or b.mode == Body.Mode.DOWN else 1) - int(weather != null and float(weather.values.rain) > 0.3)
		if int(alight[id]) <= 0 or b.mode == Body.Mode.SWIM or b.stun >= Body.OUT:
			alight.erase(id)
			continue
		used.burned += 1
		combat.burn(id, SEARS if burning(b.at()) else SEARS * 0.45, by)
	for id: int in alight.keys():
		if not people.has(id):
			alight.erase(id)
	if alight.keys() != torches:
		Net.calls.send(&"torches", alight.keys())
	if residents != null and not flames.is_empty():
		for l: Object in residents.close.values():
			if burning(l.at) and residents.flesh(l.one.id, l.at) != null:
				alight[l.one.id] = ALIGHT
		if Clock.tick_count % 30 < EVERY:
			var c: Vector2i = flames.keys()[_dice.randi() % flames.size()]
			residents.scare(Vector3(c.x * Spill.SIDE, 0, c.y * Spill.SIDE) + Vector3.UP * (flames[c][0] as Spill).high[int(flames[c][1])] / 1000.0, 16.0)
	var hot := {}
	for r: Cars.Row in cars.near_:
		if r.at.y < -50.0:
			continue
		var s: Dictionary = Models.row(r.model).shape
		for z: float in [float(s.nose) + 0.6, 0.0, float(s.back) - 0.6]:
			var p := r.xf() * Vector3(0, 0, z)
			if burning(p, 0.7):
				hot["c%d" % r.id] = [r, z]
		if r.npc and int(_heat.get("c%d" % r.id, 0)) >= 5:
			cars.bail(r)
	for key: String in hot:
		_heat[key] = int(_heat.get(key, 0)) + 1
		var r: Cars.Row = hot[key][0]
		if int(_heat[key]) >= COOKS and not _burnt(r):
			_heat.erase(key)
			explode(r, by)
	var seen := {}
	for c: Vector2i in flames:
		var f: Array = flames[c]
		var at := Vector3((c.x + 0.5) * Spill.SIDE, (f[0] as Spill).high[int(f[1])] / 1000.0, (c.y + 0.5) * Spill.SIDE)
		if (c.x + c.y) % 2 == 0:
			for i: int in props.about(at, 1.0):
				if not seen.has(i):
					seen[i] = true
					_cook(i, at, hot)
	for key: String in _heat.keys():
		if not hot.has(key):
			_heat[key] = int(_heat[key]) - 1
			if int(_heat[key]) <= 0:
				_heat.erase(key)


## Out in the open the rain gets it, sooner or later. Burning fuel swims on the water and takes the longest.
func _rain_on_fire() -> void:
	var rain: float = weather.values.rain if weather != null else 0.0
	if rain < 0.08 or flames.is_empty():
		return
	for f: Array in flames.values():
		var p: Spill = f[0]
		var i := int(f[1])
		if p.fire[i] == 0 or _dice.randf() > rain * float(p.row.get("rain", 0.12)) * EVERY * Clock.DT:
			continue
		var at := Vector3((p.squares[i].x + 0.5) * Spill.SIDE, p.high[i] / 1000.0, (p.squares[i].y + 0.5) * Spill.SIDE)
		if combat._wall(at + Vector3.UP * 0.4, at + Vector3.UP * 40.0).is_empty():
			_do(p, ["o", PackedInt32Array([i])])
			used.rained = int(used.get("rained", 0)) + 1


func _cook(i: int, at: Vector3, hot: Dictionary) -> void:
	if props.broken(i):
		return
	var p := props.place(i).origin
	if Vector2(p.x - at.x, p.z - at.z).length() > 0.75 or absf(p.y - at.y) > 1.2:
		return
	var row: Dictionary = props.row_of(i)
	var drum := String(props.list[i][0]) == "barrel" and drum_of(i) in ["gas", "diesel"] and int(_kept().get(i, 1000)) > 500
	if not drum and (not String(row.of) in ["wood", "drywall"] or float(row.break) <= 0.0):
		return
	var key := "p%d" % i
	hot[key] = []
	_heat[key] = int(_heat.get(key, 0)) + 1
	if int(_heat[key]) < (COOKS if drum else HOT):
		return
	_heat.erase(key)
	hot.erase(key)
	if drum:
		_kept()[i] = 0
		blast(p + Vector3.UP * 0.4, 0.75, by)
		spill(drum_of(i), p + Vector3.UP * 0.3, 9000)
		ignite(p, 1.5, by)
	else:
		used.wood += 1
		props.smash(i, Vector3.UP)
		spill("embers", p + Vector3.UP * 0.2, mini(roundi(float(row.mass) * 90.0), 2200))


static func _burnt(r: Cars.Row) -> bool:
	return r.theft.has("burnt")


## Host: its tank goes up.
func explode(r: Cars.Row, who: int) -> void:
	var liters := fuel_of(r)
	var at := r.at
	_leaks.erase(r.id)
	_drain(r.id, liters)
	if r.npc:
		cars.bail(r)
	if r.car != null and cars.ours(r):
		r.car.wake()
		r.car.apply_impulse(Vector3.UP * r.car.mass * 3.6, Vector3(0.3, 0, 0.5))
	cars.bodywork.shape(r)
	for p in [Dents.Part.HOOD, Dents.Part.TRUNK]:
		cars.bodywork.deal(r, Dents.lose(r.model, p, Dents.Hang.OFF))
	var s: Dictionary = Models.row(r.model).shape
	for side: float in [-1.0, 1.0]:
		cars.bodywork.deal(r, Dents.crash(r.model, Vector3(side * float(s.width) * 0.45, 0.3, float(s.back) - 0.9), Vector3(-side, 0.2, -0.3), 11.0, 0.9))
	for seat: int in r.riders:
		if int(r.riders[seat]) != Cars.NPC:
			combat.burn(Players.id_of(int(r.riders[seat])), 160.0, who)
	cars.burn(r)
	blast(at + Vector3.UP * 0.3, 1.0, who)
	spill("gas", at, mini(roundi(liters * 300.0), 9000) + 2500)
	ignite(at, 2.5, who)


## Host: a bang. power 1 = the tank of a car.
func blast(at: Vector3, power: float, who: int) -> void:
	used.booms += 1
	var reach := 9.0 * power
	var people := players.everyone()
	if residents != null:
		for l: Object in residents.close.values():
			if l.at.distance_to(at) < reach and not people.has(l.one.id):
				var b: Body = residents.flesh(l.one.id, at)
				if b != null:
					people[l.one.id] = b
	for id: int in people:
		var b: Body = people[id]
		var to := b.at() + Vector3.UP * 0.8 - at
		var d := to.length()
		if d > reach or b.mode == Body.Mode.RIDE:
			continue
		var k := pow(1.0 - d / reach, 1.4) * (1.0 if _hit(at + Vector3.UP * 0.5, b.at() + Vector3.UP * 1.2).is_empty() else 0.3)
		combat.knock(id, (to * Vector3(1, 0, 1)).normalized() * 9.0 * k * power + Vector3.UP * 4.5 * k, k)
		combat.burn(id, 135.0 * k * power, who)
	for r: Cars.Row in cars.near_:
		var d := r.at.distance_to(at)
		if d < reach and d > 0.5:
			if r.car != null and cars.ours(r):
				r.car.wake()
				r.car.apply_impulse(((r.at - at).normalized() + Vector3.UP * 0.5) * r.car.mass * 5.0 * (1.0 - d / reach) * power, Vector3(0, 0.3, 0))
			if d < reach * 0.6:
				var back := r.xf().affine_inverse()
				var p := (back * at).normalized() * Vector3(float(Models.row(r.model).shape.width) * 0.5, 0.3, 2.0)
				cars.bodywork.deal(r, Dents.crash(r.model, p, back.basis * (r.at - at).normalized(), 9.0 * (1.0 - d / reach), 0.8))
			_heat["c%d" % r.id] = int(_heat.get("c%d" % r.id, 0)) + roundi(COOKS * 0.5 * (1.0 - d / reach))
	for i: int in props.about(at, reach * 0.9):
		if props.broken(i):
			continue
		var p := props.place(i).origin
		var d := p.distance_to(at)
		if d > reach * 0.9:
			continue
		var e := 26000.0 * power * pow(1.0 - d / reach, 2.0)
		var row: Dictionary = props.row_of(i)
		if float(row.break) > 0.0 and e > float(row.break):
			props.smash(i, (p - at).normalized() * 6.0)
		elif float(row.hold) * 260.0 < e:
			props.shove(i, ((p - at).normalized() + Vector3.UP * 0.6) * sqrt(2.0 * e * 0.12 * float(row.mass)))
	if minds != null and who != 0:
		minds.deed("explosion", who, at)
	if residents != null:
		residents.scare(at, 95.0)
	for peer: int in players.bodies:
		if (peer == Net.my_peer() or Net.is_ready(peer)) and (players.bodies[peer] as Body).at().distance_to(at) < 900.0:
			Net.calls.send(&"boom", [at.x, at.y, at.z, power], peer)


# ------------------------------------------------------------------------------------------------------------ the network
func _near(peer: int, at: Vector3) -> bool:
	var b: Body = players.bodies.get(peer)
	return b != null and b.at().distance_to(at) < FAR


func _middle(p: Spill) -> Vector3:
	return Vector3(p.squares[0].x * Spill.SIDE, p.high[0] / 1000.0, p.squares[0].y * Spill.SIDE) if not p.squares.is_empty() else Vector3.INF


func _anybody(p: Spill) -> bool:
	var at := _middle(p)
	return at != Vector3.INF and players.bodies.values().any(func(b: Body) -> bool: return b.at().distance_to(at) < GONE)


func _catch_up(peer: int) -> void:
	var known: Dictionary = _knows.get_or_add(peer, {})
	for n: int in pools:
		var p: Spill = pools[n]
		if not known.has(n) and not p.squares.is_empty() and _near(peer, _middle(p)) and not _news.has(n):
			known[n] = true
			Net.calls.send(&"spill_all", p.pack(), peer)


## What happened to it since its last step.
func _send(p: Spill) -> void:
	if not _news.has(p.id):
		return
	var e: Array = _news[p.id]
	_news.erase(p.id)
	for peer: int in _knows:
		if (_knows[peer] as Dictionary).has(p.id) and Net.is_ready(peer):
			Net.calls.send(&"spill", [p.id, p.step, e], peer)


func _mark(p: Spill) -> void:
	for peer: int in _knows:
		if (_knows[peer] as Dictionary).has(p.id) and Net.is_ready(peer):
			Net.calls.send(&"spill_mark", [p.id, p.step, p.mark()], peer)


func _take(d: Dictionary) -> void:
	if Net.is_host() or not table.rows.has(d.get("kind", "")):
		return
	var n := int(d.id)
	var p: Spill = pools.get(n)
	if p == null:
		p = Spill.new(n, String(d.kind), table.rows[d.kind])
		p.ground = _ground
		pools[n] = p
	p.unpack(d)
	_marks[n] = {}
	for s: int in (_late.get(n, {}) as Dictionary).keys():
		if s < p.step:
			(_late[n] as Dictionary).erase(s)


func _told(_from: int, x: Array) -> void:
	if Net.is_host():
		return
	var n := int(x[0])
	if int(x[1]) < 0:
		pools.erase(n)
		_late.erase(n)
		_marks.erase(n)
		return
	if not pools.has(n):
		return
	var p: Spill = pools[n]
	if int(x[1]) <= p.step:
		for e: Array in x[2]:
			_apply(p, e)
	else:
		((_late.get_or_add(n, {}) as Dictionary).get_or_add(int(x[1]), []) as Array).append_array(x[2])


## Never past what the host may still say something about: one step behind the last word, and a little faster when far behind.
func _client_step(p: Spill) -> void:
	var host: Array = _host_step.get(p.id, [])
	var behind := 1 if host.is_empty() else int(host[0]) + roundi((Clock.tick_count - int(host[1])) / float(EVERY)) - p.step
	for k in clampi(behind - 1 if not host.is_empty() else 1, 0, 3):
		var late: Dictionary = _late.get(p.id, {})
		for e: Array in late.get(p.step, []):
			_apply(p, e)
		late.erase(p.step)
		p.go()
		if p.step % 5 == 0:
			var m: Dictionary = _marks.get_or_add(p.id, {})
			m[p.step] = p.mark()
			m.erase(p.step - 60)
			_judge(p.id, p.step)


var _said: Dictionary = {}         # client: number -> {step: mark}, the host's

func _compare(_from: int, x: Array) -> void:
	if Net.is_host() or not pools.has(int(x[0])):
		return
	var n := int(x[0])
	_host_step[n] = [int(x[1]), Clock.tick_count]
	var s: Dictionary = _said.get_or_add(n, {})
	s[int(x[1])] = int(x[2])
	s.erase(int(x[1]) - 60)
	_judge(n, int(x[1]))


func _judge(n: int, step: int) -> void:
	var a: Variant = (_marks.get(n, {}) as Dictionary).get(step)
	var b: Variant = (_said.get(n, {}) as Dictionary).get(step)
	if a != null and b != null and int(a) != int(b):
		_marks[n] = {}
		_said[n] = {}
		used.asked += 1
		Net.calls.send(&"spill_ask", n)
