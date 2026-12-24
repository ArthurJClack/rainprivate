extends Node
## The first hour (data/story/intro.json): off the ferry, away from the repo truck, a room, a bag, a first run. Nobody gets
## taught anything: each step needs one more thing the game can do, and going wrong costs a short way back.
##
## The host plays it, a group at a time: whoever is new starts one, a friend who joins a new player's world is in theirs.
## Where a group stands is in the save (Game.state.story), so it goes on where it left off. A client is told its own line on
## screen, where that is, and what people say. Steps never run out of time. docs/systems/story.md

const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Chaser := preload("res://src/police/chaser.gd")
const Combat := preload("res://src/combat/combat.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Runs := preload("res://src/smuggling/runs.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Safehouse := preload("res://src/home/safehouse.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Cast := preload("res://src/story/cast.gd")
const Sea := preload("res://src/world/sea.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/story/intro.json"
const EVERY := 3                   # ticks between two looks at it
const AWAY := 90.0                 # m that the truck gives up at
const AWAY_FOR := 5.0              # s
const SOONEST := 30.0              # s it lasts at least
const HOOK := 8.5                  # m from which it takes a car that stands
const HOOK_FOR := 4.0              # s
const TIRES := 45.0                # s until the one in the truck starts to lose heart
const HIDDEN := 90.0               # m from everyone where things may vanish

class Group:
	var rec: Dictionary            # {id, step, who: [character, ...], cars: {which: car id}, bag}
	var step: Dictionary
	var t := 0.0                   # s in this step
	var line := -1                 # the one being said
	var quiet := 0.0               # s until the next
	var started := false           # to talk
	var far := 0.0                 # s the truck has been out of reach
	var hook := 0.0                # s it has had us
	var chaser: Chaser = null
	var trail := PackedVector3Array()
	var robbed := false

signal told()                      # any machine: `me` changed
signal line(id: int, who: String, text: String, s: float)      # any machine: someone says that to us
signal message(who: String, text: String)       # any machine: our phone
signal noted(text: String)         # any machine

static var table: Dictionary = {}
static var on := false             # does a new player start on the ferry? The menu says so; tests and pictures start in the room

var placed := Callable()           # a server's: (peer) -> they already stand where they left
var players: Players
var cars: Cars
var combat: Combat
var loads: Loads
var runs: Runs
var home: Safehouse
var police: Node
var phone: Node = null             # src/phone/phone.gd: whoever is done with the first hour gets texts
var room: Rooms.Room
var me: Dictionary = {}            # our own: {step, goal, at: [] or [x, y, z], car, ike, no}; {} = not in it
var messages: Array = []           # ours: [who, text]
var groups: Array[Group] = []      # host
var folk := Cast.new()
var _state: Dictionary = {}
var _sent: Dictionary = {}         # peer -> what they were told last
var _leaving: Array[int] = []      # cars to take away once nobody looks


static func prepare() -> void:
	if table.is_empty():
		table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))


static func index(id: String) -> int:
	prepare()
	for i in (table.steps as Array).size():
		if String(table.steps[i].id) == id:
			return i
	return -1


static func role(who: String) -> int:
	return (table.cast as Dictionary).keys().find(who)


static func cast_name(id: int) -> String:
	prepare()
	return String((table.cast as Dictionary).values()[Cast.role_of(id)].name)


func setup(p_combat: Combat, p_cars: Cars, p_loads: Loads, p_runs: Runs, p_home: Safehouse, p_police: Node) -> void:
	prepare()
	combat = p_combat
	players = combat.players
	cars = p_cars
	loads = p_loads
	runs = p_runs
	home = p_home
	police = p_police
	room = home.room
	folk.players = players
	folk.combat = combat


func _ready() -> void:
	process_physics_priority = -10
	Net.calls.on(&"story", func(_from: int, x: Dictionary) -> void:
		me = x
		told.emit())
	Net.calls.on(&"story_line", func(_from: int, x: Array) -> void: line.emit(int(x[0]), String(x[1]), String(x[2]), float(x[3])))
	Net.calls.on(&"story_msg", func(_from: int, x: Array) -> void: _got(x))
	Net.calls.on(&"story_note", func(_from: int, x: String) -> void: noted.emit(x))
	Net.calls.on(&"story_do", _asked, true)
	if not Net.is_host() or Game.state == null:
		return
	_state = Game.state.story
	for rec: Dictionary in _state.get_or_add("groups", []):
		var g := Group.new()
		g.rec = rec
		g.step = table.steps[maxi(index(String(rec.step)), 0)]
		groups.append(g)
	players.entered.connect(_arrive)
	combat.back.connect(func(id: int) -> void: _again(id))
	police.freed.connect(func(id: int) -> void: _again(id))
	home.rested.connect(_rested)
	runs.settled.connect(_paid)
	loads.bags.pocketed.connect(_robbed)
	Clock.tick.connect(_tick)
	for peer: int in players.bodies.keys():
		_arrive(peer)


func _exit_tree() -> void:
	for n: StringName in [&"story", &"story_line", &"story_msg", &"story_note", &"story_do"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	folk.clear()


# --------------------------------------------------------------------------------------------------------------- who is in it
func group_of(key: String) -> Group:
	for g in groups:
		if (g.rec.who as Array).has(key):
			return g
	return null


## Everyone of a group who is here.
func mates(g: Group) -> Array[int]:
	var out: Array[int] = []
	for peer: int in players.bodies:
		if (g.rec.who as Array).has(Wallet.key_of(peer)):
			out.append(peer)
	return out


func _finished() -> Dictionary:
	return _state.get_or_add("done", {})


func _arrive(peer: int) -> void:
	var key := Wallet.key_of(peer)
	var g := group_of(key)
	if g != null:
		if not (placed.is_valid() and bool(placed.call(peer))):
			_put(g, peer)              # where they left off
		return
	if _finished().has(key):
		_messages(peer)
		return
	if not on:
		return
	var host := group_of(Wallet.key_of(Net.my_peer())) if peer != Net.my_peer() and players.mine() != null else null
	if host != null:                   # a friend of someone who is in the middle of it: beside them, in the same scene
		(host.rec.who as Array).append(key)
		return
	if peer != Net.my_peer() and players.mine() != null:
		_finished()[key] = true        # the host has long been through it
		return
	g = Group.new()
	var id := int(_state.get("next", 1))
	_state["next"] = id + 1
	g.rec = {"id": id, "step": "", "who": [key], "cars": {}, "bag": 0}
	(_state.get_or_add("groups", []) as Array).append(g.rec)
	groups.append(g)
	_to(g, String(table.steps[0].id))
	_put(g, peer)


## To where this step begins.
func _put(g: Group, peer: int) -> void:
	var i := index(String(g.step.id))
	while i >= 0 and not (table.steps[i] as Dictionary).has("start"):
		i -= 1
	if i < 0:
		return
	var s: Array = table.steps[i].start
	var b: Body = players.bodies[peer]
	var side := (g.rec.who as Array).find(Wallet.key_of(peer)) * 1.1
	if b.mode != Body.Mode.GROUND:
		if b.mode == Body.Mode.RIDE:
			b._step_down()
		b.rise()
	b.velocity = Vector3.ZERO
	b.put(Vector3(float(s[0]), float(s[1]) + 0.1, float(s[2]) + side))
	b.yaw = float(s[3])
	b.look_yaw = b.yaw


## On their feet again after they were shot, drowned or arrested: a short way back, not the whole one.
func _again(id: int) -> void:
	if Players.is_city(id) or not players.bodies.has(Players.peer_of(id)):
		return
	var peer := Players.peer_of(id)
	var g := group_of(Wallet.key_of(peer))
	if g == null or not g.step.has("start"):
		return
	var others := mates(g).any(func(p: int) -> bool: return p != peer and (players.bodies[p] as Body).mode == Body.Mode.RIDE)
	if g.step.has("back") and not others:
		_fail(g)
	else:
		_put(g, peer)


func _fail(g: Group) -> void:
	_scrap(g, "ikes")
	_scrap(g, "repo")
	_to(g, String(g.step.back))
	for peer in mates(g):
		_put(g, peer)


func leave(peer: int) -> void:
	var g := group_of(Wallet.key_of(peer))
	if g != null:
		(g.rec.who as Array).erase(Wallet.key_of(peer))
		_finish(peer)
		if (g.rec.who as Array).is_empty():
			_end(g)


func _finish(peer: int) -> void:
	_finished()[Wallet.key_of(peer)] = true
	_messages(peer)


func _messages(peer: int) -> void:
	for m: Array in table.messages:
		Net.calls.send(&"story_msg", m, peer)
		if phone != null:
			phone.apps.burnr.call(&"once", peer, "s:" + String(m[0]).to_lower(), String(m[0]).capitalize(), String(m[1]))


func _got(x: Array) -> void:
	var m := [String(x[0]), String(x[1])]
	if not messages.has(m):
		messages.append(m)
		message.emit(m[0], m[1])


func _end(g: Group) -> void:
	for which: String in g.rec.cars:
		var r: Cars.Row = cars.rows.get(int(g.rec.cars[which]))
		if r != null:
			r.mate = false
			r.keep = false
			r.signals = 0
			if which != "ikes":
				_leaving.append(r.id)      # Ike's car is ours now, more or less
	folk.set_scene(int(g.rec.id), {})
	(_state.groups as Array).erase(g.rec)
	groups.erase(g)


# ------------------------------------------------------------------------------------------------------------- step by step
func _to(g: Group, id: String) -> void:
	g.rec.step = id
	g.step = table.steps[index(id)]
	g.t = 0.0
	g.line = -1
	g.quiet = 0.4
	g.started = false
	g.far = 0.0
	g.hook = 0.0
	g.robbed = false
	_leave_truck(g)
	Events.post(&"story_step", [int(g.rec.id), id])


func _next(g: Group) -> void:
	var i := index(String(g.step.id)) + 1
	if i < (table.steps as Array).size():
		_to(g, String(table.steps[i].id))


func _tick(_dt: float) -> void:
	if groups.is_empty() and _leaving.is_empty() and folk.all.is_empty():
		return
	var t0 := Cost.begin()
	if Clock.tick_count % 2 == 0:
		folk.share()
	if Clock.tick_count % EVERY == 0:
		for g: Group in groups.duplicate():
			_run(g, EVERY * Clock.DT)
		folk.look()
		for peer: int in players.bodies:
			_inform(peer)
		for id: int in _leaving.duplicate():
			var r: Cars.Row = cars.rows.get(id)
			if r == null or not r.riders.is_empty():
				_leaving.erase(id)         # somebody took it: theirs
			elif _off(r.at) > HIDDEN:
				_leaving.erase(id)
				cars.remove(id)
	Cost.end(&"story", t0)


func _physics_process(dt: float) -> void:
	if not folk.all.is_empty():
		var t0 := Cost.begin()
		folk.step(dt)
		Cost.end(&"story", t0)


func _off(at: Vector3) -> float:
	var d := INF
	for b: Body in players.bodies.values():
		d = minf(d, b.at().distance_to(at))
	return d


func _closest(who: Array[int], at: Vector3) -> float:
	var d := INF
	for p in who:
		d = minf(d, ((players.bodies[p] as Body).at() - at).length())
	return d


## Where a step is, world.
func where(s: Dictionary) -> Vector3:
	if s.has("in"):
		return room.spot(s["in"])
	return Vector3(float(s.at[0]), float(s.at[1]), float(s.at[2])) if s.has("at") else Vector3.INF


func _places(g: Group) -> Dictionary:
	var out := {}
	for who: String in g.step.get("here", {}):
		var p: Array = g.step.here[who]
		out[role(who)] = [room.spot([p[0], p[1]]), room.yaw + float(p[2])] if p.size() == 3 else [Vector3(float(p[0]), float(p[1]), float(p[2])), float(p[3])]
	var w := String(g.step.get("wave", ""))
	if w != "" and out.has(role(w)):
		(out[role(w)] as Array).append(not g.started)
	return out


func _run(g: Group, dt: float) -> void:
	var who := mates(g)
	if who.is_empty():
		folk.set_scene(int(g.rec.id), {})
		_scrap(g, "repo")
		return
	var s := g.step
	g.t += dt
	folk.set_scene(int(g.rec.id), _places(g))
	_set_cars(g, s)
	var at := where(s)
	match String(s.do):
		"reach":
			_talk(g, dt, who)
			var on_wheels := bool(s.get("stop", false)) and _row(g, "ikes") != null and _row(g, "ikes").vel.length() > 1.0
			if _closest(who, at) < float(s.r) and not on_wheels:
				_next(g)
		"talk":
			g.started = g.started or _closest(who, at) < float(s.get("r", 9.0))
			if g.started and _talk(g, dt, who):
				_next(g)
		"drive":
			var r := _row(g, "ikes")
			if r != null and r.riders.has(0) and who.has(int(r.riders[0])):
				_next(g)
		"lose":
			_talk(g, dt, who)
			_chase(g, dt, who)
		"rest":
			_talk(g, dt, who)
		"fetch":
			_talk(g, dt, who)
			_fetch(g, who)
		"run":
			_talk(g, dt, who)
			_offer(g, who)
		"side":
			_talk(g, dt, who)
			if g.robbed and who.all(func(p: int) -> bool: return int(police.heat_of(p)) == 0):
				_next(g)
		"over":
			for p in who:
				_finish(p)
			for key: String in g.rec.who:
				_finished()[key] = true
			_end(g)


## Says what there is to say, a line after the other. True once it is all said.
func _talk(g: Group, dt: float, who: Array[int]) -> bool:
	g.quiet -= dt
	if g.quiet > 0.0:
		return false
	var lines: Array = g.step.lines
	g.line += 1
	if g.line >= lines.size():
		g.line = lines.size()
		return true
	var l: Array = lines[g.line]
	var text := String(l[1])
	g.quiet = 1.5 + text.length() * 0.055
	_say(who, int(g.rec.id), String(l[0]), text, g.quiet)
	return false


func _say(who: Array[int], group: int, from: String, text: String, s: float) -> void:
	for p in who:
		Net.calls.send(&"story_line", [Cast.id_of(group, role(from)), String(table.cast[from].name), text, s], p)


# ------------------------------------------------------------------------------------------------------------------ the cars
func _row(g: Group, which: String) -> Cars.Row:
	return cars.rows.get(int((g.rec.cars as Dictionary).get(which, 0)))


## The ones this step is about are there, and where they belong if nobody has them.
func _set_cars(g: Group, s: Dictionary) -> void:
	var i := index(String(s.id))
	if i <= index("ashore"):
		var r := _car(g, "found")
		if r != null:
			var loud := String(s.get("alarm", "")) == "found"
			r.signals = Cars.F.LEFT | Cars.F.RIGHT if loud else 0
			if loud and fmod(g.t, 1.0) < 0.5:
				r.honk = 0.25
	elif (g.rec.cars as Dictionary).has("found"):
		_leaving.append(int(g.rec.cars.found))
		if _row(g, "found") != null:
			_row(g, "found").used = 0.0
			_row(g, "found").keep = false
		g.rec.cars.erase("found")
	if s.has("car"):
		var r := _car(g, String(s.car))
		if r != null:
			r.mate = bool(s.get("ride", false)) and not r.riders.has(1)
	if s.has("chaser"):
		_car(g, String(s.chaser), true)


func _car(g: Group, which: String, manned: bool = false) -> Cars.Row:
	var r := _row(g, which)
	var c: Dictionary = table.cars[which]
	if r != null and r.riders.is_empty() and r.at.y < Sea.level - 1.5:
		cars.remove(r.id)              # in the harbor
		r = null
	if r != null:
		r.keep = true
		return r
	var at := Vector3(float(c.at[0]), float(c.at[1]), float(c.at[2]))
	for o: Cars.Row in cars.rows.values():
		var d := (o.at - at).rotated(Vector3.UP, -float(c.at[3]))
		if absf(d.x) < 2.0 and absf(d.z) < 5.5 and absf(d.y) < 3.0:      # someone in the next lane isn't in the way
			if not o.riders.is_empty() or o.npc and o.trip == null or o.keep:
				return null                # in a moment
			if o.trip == null:
				cars.remove(o.id)
				break
			return null
	r = cars.add(String(c.model), int(c.color), at, float(c.at[3]))
	r.keep = true
	r.npc = manned
	g.rec.cars[which] = r.id
	return r


## Gone, with whoever sits in it left standing.
func _scrap(g: Group, which: String) -> void:
	var r := _row(g, which)
	if r != null:
		r.pilot = null
		cars.remove(r.id)
	(g.rec.cars as Dictionary).erase(which)
	if which == "repo":
		g.chaser = null


## Done chasing: it stands there until nobody looks.
func _leave_truck(g: Group) -> void:
	if g.chaser == null:
		return
	g.chaser.halt = true
	g.chaser = null
	var r := _row(g, "repo")
	if r != null:
		r.keep = false
		r.used = 0.0                   # if the game ends first, a tow truck has it
		_leaving.append(r.id)
	(g.rec.cars as Dictionary).erase("repo")


func _chase(g: Group, dt: float, who: Array[int]) -> void:
	var r := _row(g, "ikes")
	var t := _row(g, "repo")
	if r == null or t == null:
		return
	if g.chaser == null:
		g.chaser = Chaser.new()
		g.chaser.setup(cars.world)
		g.chaser.pilot.side = 2.6          # it turns like a barn
		t.pilot = g.chaser
		t.npc = true
		g.trail = PackedVector3Array([t.at, Vector3(t.at.x, t.at.y, lerpf(t.at.z, r.at.z, 0.8)), r.at])     # down the lane, not along the parked ones
	if not t.npc or t.riders.has(0):
		_next(g)                       # pulled him out of it. That works too
		return
	if g.trail[-1].distance_to(r.at) > 3.0:
		g.trail.append(r.at)
	g.chaser.fast = maxf(float(table.cars.repo.fast) - maxf(g.t - TIRES, 0.0) * 0.1, 10.0)
	var d := t.at.distance_to(r.at)
	if r.vel.length() < 1.3:
		g.chaser.fast = minf(g.chaser.fast, maxf(d * 0.5, 3.0))          # he wants the car whole
	elif d < 13.0:
		g.chaser.fast = minf(g.chaser.fast, r.vel.length() * 0.88)       # on their bumper, not in it
	g.chaser.lead = r.at if d < 55.0 else Vector3.INF
	g.chaser.lead_v = r.vel
	g.chaser.halt = d < HOOK - 1.0 and r.vel.length() < 1.3      # got it: he gets the hook out
	if d >= 26.0 and int(g.t / dt) % 5 == 0:
		g.chaser.follow(g.trail, t.at)
	g.far = g.far + dt if d > AWAY or g.chaser.tries >= 9 and d > 45.0 else 0.0
	var driven := r.riders.has(0) and who.has(int(r.riders[0]))
	g.hook = g.hook + dt if d < HOOK and r.vel.length() < 1.3 and g.t > 5.0 else 0.0
	if g.far > AWAY_FOR and g.t > SOONEST and driven:
		_next(g)
	elif g.hook > HOOK_FOR:
		for p in who:
			Net.calls.send(&"story_note", String(table.caught), p)
		_fail(g)


# ----------------------------------------------------------------------------------------------------------- bag, run, store
func _bag(g: Group) -> Loads.Load:
	var l: Loads.Load = loads.all.get(int(g.rec.bag))
	if l == null:
		var b: Array = g.step.bag
		var at := Vector3(float(b[1]), float(b[2]), float(b[3]))
		# Somebody else's may be lying there. Side by side, or we pick up theirs and wonder why nothing happens.
		for i in 6:
			if not loads.all.values().any(func(o: Loads.Load) -> bool: return loads.place(o).distance_to(at) < 0.6):
				break
			at.x += 0.8
		l = loads.make(String(b[0]), at, float(b[4]))
		if l == null:
			return null
		for x: Array in b[5]:
			loads.bags.put_in(l, String(x[0]), int(x[1]))
		g.rec.bag = l.id
	return l


func _fetch(g: Group, who: Array[int]) -> void:
	var l := _bag(g)
	if l == null:
		return
	var at := loads.place(l)
	if at.y < Sea.level - 3.0:
		loads.destroy(l, "sunk")
	elif int(l.rec.car) == 0 and room.holds(at + Vector3.UP * 0.3):
		for p in who:
			Wallet.change(p, int(g.step.pays), &"story")
		_next(g)


## Has somebody of ours got it?
func _has(g: Group, l: Loads.Load) -> bool:
	if int(l.rec.car) != 0:
		return true
	return mates(g).any(func(p: int) -> bool: return (players.bodies[p] as Body).holds == l.n + 1 or (players.bodies[p] as Body).slung == l.n + 1)


func _offer(g: Group, who: Array[int]) -> void:
	if who.any(func(p: int) -> bool: return not runs._of(Wallet.key_of(p)).is_empty()):
		return
	runs.offer_first(g.step.offer)


func _rested(peer: int) -> void:
	var g := group_of(Wallet.key_of(peer))
	if g != null and String(g.step.do) == "rest":
		_next(g)


func _paid(peers: Array) -> void:
	for p: int in peers:
		var g := group_of(Wallet.key_of(p))
		if g != null and String(g.step.do) in ["run", "side"]:
			_next(g)
			return


func _robbed(peer: int, _sum: int, _by: String) -> void:
	var g := group_of(Wallet.key_of(peer))
	if g != null and String(g.step.do) == "side":
		g.robbed = true


# ------------------------------------------------------------------------------------------------------------- what we ask
## What there is to pick from in front of one of them, on every machine.
func options(id: int) -> Array:
	return [String(table.no)] if bool(me.get("no", false)) and Cast.role_of(id) == role("wren") else []


## i = -1: go on, or just hello.
func ask(id: int, i: int) -> void:
	Net.calls.send(&"story_do", [id, i])


func skip() -> void:
	Net.calls.send(&"story_do", [0, -9])


func _asked(peer: int, x: Variant) -> void:
	if not x is Array or (x as Array).size() != 2 or not x[0] is int or not x[1] is int or not players.bodies.has(peer):
		return
	var g := group_of(Wallet.key_of(peer))
	if int(x[1]) == -9:
		if g != null:
			leave(peer)
			var s := Safehouse.start(room)
			var b: Body = players.bodies[peer]
			if b.mode == Body.Mode.RIDE:
				b._step_down()
			b.put(Vector3(float(s.x), float(s.y) + 0.1, float(s.z)))
		return
	var id := int(x[0])
	if not folk.all.has(id) or folk.near(id, (players.bodies[peer] as Body).at()) > 4.0:
		return
	var from := String((table.cast as Dictionary).keys()[Cast.role_of(id)])
	if g != null and Cast.group_of(id) == int(g.rec.id):
		if g.line < (g.step.lines as Array).size() and (g.started or String(g.step.do) != "talk"):
			g.quiet = 0.0              # heard that
			return
		if int(x[1]) == 0 and String(g.step.do) == "side" and from == "wren":
			_next(g)
			return
	var say: Array = table.remind[from]
	var text := String(say[randi() % say.size()])
	Net.calls.send(&"story_line", [id, String(table.cast[from].name), text, 1.5 + text.length() * 0.055], peer)


func _inform(peer: int) -> void:
	if not Net.is_ready(peer) and peer != Net.my_peer():
		return
	var g := group_of(Wallet.key_of(peer))
	var now := {}
	if g != null:
		var s := g.step
		var at := where(s)
		if String(s.do) == "fetch":
			var l := _bag(g)
			at = room.spot([0.8, -1.5]) if l == null or _has(g, l) else loads.place(l)
		elif String(s.do) == "rest":
			at = room.spot(room.row.bed)
		elif String(s.do) == "drive" and _row(g, "ikes") != null:
			at = _row(g, "ikes").at + Vector3.UP * 0.8
		var mate := _row(g, "ikes")
		now = {"step": s.id, "goal": s.goal, "at": [] if at == Vector3.INF else [snappedf(at.x, 1.0), snappedf(at.y, 0.5), snappedf(at.z, 1.0)],
			"car": mate.id if mate != null else 0, "ike": Cast.id_of(int(g.rec.id), role("ike")), "no": String(s.do) == "side", "talk": String(s.do) == "talk" and g.started}
	if police != null:
		if g != null and index(String(g.step.id)) < index("short"):
			police.stops.spared[peer] = true       # nobody gets a ticket in the first minutes
		else:
			police.stops.spared.erase(peer)
	if _sent.get(peer, {}) != now:
		_sent[peer] = now.duplicate(true)
		Net.calls.send(&"story", now, peer)
