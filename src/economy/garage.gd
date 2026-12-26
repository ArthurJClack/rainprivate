extends Node
## Lowtide Auto, under the viaduct: Birdie buys cars whose owners aren't asked, sells gadgets, and makes a car somebody
## else's: trackers out, other paint, another plate and title. data/vehicles/buyers.json, docs/systems/theft.md.
##
## The host decides; whoever stands there is sent `board`: who is buying, and what can be done for the car they brought.
## The list of buyers is one for everybody.

const Cast := preload("res://src/story/cast.gd")
const Theft := preload("res://src/vehicles/security/theft.gd")
const Gear := preload("res://src/vehicles/security/gear.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Radio := preload("res://src/police/radio.gd")
const Combat := preload("res://src/combat/combat.gd")
const Town := preload("res://src/traffic/town.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/vehicles/buyers.json"
const GROUP := Cast.FIRST / Cast.ROLES - 1      # nobody's story
const ROLE := 4                    # Birdie's place in the cast of data/story/intro.json
const ROWS := 4                    # tools at once: there are five buttons to say something with
const NEAR := 3.4                  # m to talk
const TOLD := 30.0                 # m within which the board is kept up to date
const PAGES := {"car": "THIS CAR", "gear": "TOOLS", "want": "WHO'S BUYING"}

signal told()                      # any machine: `board` changed

static var table: Dictionary = {}

var players: Players
var cars: Cars
var town: Town
var theft: Theft
var loads: Loads
var people: Cast
var board: Dictionary = {}         # our own: {wants: [[name, model, color, pay], ...], car: {...} or {}, gear: [[what, price, ok], ...], find: $ or 0}
var _from := 0                     # which of the tools comes first on that page
var page := ""                     # our own: which part of it we look at
var dice: RandomNumberGenerator
var _state: Dictionary = {}        # part of the save: {wants: [{who, model, color, pay, until}]}
var _sent: Dictionary = {}
var _quiet := 0.0
var _down: Array[Cars.Row] = []     # sold, and still on its way off a deck


static func id() -> int:
	return Cast.id_of(GROUP, ROLE)


static func prepare() -> Dictionary:
	if table.is_empty():
		table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return table


func setup(p_town: Town, p_theft: Theft, p_loads: Loads, combat: Combat) -> void:
	prepare()
	town = p_town
	theft = p_theft
	loads = p_loads
	cars = theft.cars
	players = theft.players
	people = Cast.new()
	people.players = players
	people.combat = combat
	theft.wants = wanted


func _ready() -> void:
	process_physics_priority = -10
	Net.calls.on(&"board", func(_from: int, x: Dictionary) -> void:
		board = x
		told.emit())
	Net.calls.on(&"garage_do", _asked, true)
	if not Net.is_host() or Game.state == null:
		return
	dice = Game.state.rng.stream("garage")
	_state = Game.state.people.get_or_add("garage", {})
	_state.get_or_add("wants", [])
	_fill()
	people.set_scene(GROUP, {ROLE: [place(), float(table.place.yaw)]})
	Clock.tick.connect(_tick)


func _exit_tree() -> void:
	Net.calls.off(&"board")
	Net.calls.off(&"garage_do")
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	if Net.is_host():
		people.clear()
	theft.wants = Callable()


## Where Birdie stands, on whatever the ground is there.
func place() -> Vector3:
	var p: Dictionary = table.place
	return Vector3(float(p.x), float(p.y), float(p.z))


# ------------------------------------------------------------------------------------------------------------- who is buying
func wanted(model: String) -> bool:
	return (board.get("wants", []) if not Net.is_host() else _list()).any(func(w: Array) -> bool: return w[1] == model)


func _list() -> Array:
	return (_state.wants as Array).map(func(w: Dictionary) -> Array: return [w.who, w.model, int(w.color), int(w.pay)])


func _price(model: String) -> float:
	return float((Lock.table().cars as Dictionary).get(model, {"price": 4000}).price)


func _fill() -> void:
	var list: Array = _state.wants
	for i in range(list.size() - 1, -1, -1):
		if Clock.game_s > float(list[i].until):
			list.remove_at(i)
	var models: Array = Array(Models.ids()).filter(func(m: String) -> bool: return int(Models.row(m).parked) > 0 and not list.any(func(w: Dictionary) -> bool: return w.model == m))
	while list.size() < int(table.wants) and not models.is_empty():
		var m: String = models.pop_at(dice.randi() % models.size())
		var names: Array = (table.names as Array).filter(func(n: String) -> bool: return not list.any(func(w: Dictionary) -> bool: return w.who == n))
		var color := dice.randi() % (Models.row(m).colors as Array).size() if dice.randf() < 0.4 else -1
		var pay := _price(m) * dice.randf_range(float(table.want[0]), float(table.want[1])) * (1.0 + (float(table.color) if color >= 0 else 0.0))
		list.append({"who": names[dice.randi() % names.size()], "model": m, "color": color, "pay": maxi(roundi(pay / 10.0) * 10, int(table.least) * 2), "until": Clock.game_s + dice.randf_range(float(table.days[0]), float(table.days[1])) * 86400.0})


# ------------------------------------------------------------------------------------------------------------ the car out front
## The one somebody brought: what hangs on a strap or stands on a deck behind the car they came in, or else the closest that
## a player was in last.
func brought(peer: int) -> Cars.Row:
	var best: Cars.Row = null
	var least := float(table.place.reach)
	var at := place()
	for r: Cars.Row in cars.near_:
		if r.trip != null or r.npc or Models.trailer(r.model) or Models.boat(r.model) and r.pulled == null or not _came_with(r) or r.vel.length() > 0.8 or r.theft.get("mine", Wallet.key_of(peer)) != Wallet.key_of(peer) or Models.row(r.model).shape.has("police") or loads.closed.has(r.id) or _down.has(r):
			continue
		var d := r.at.distance_to(at)
		if _towed(r) and d < float(table.place.reach):
			d -= float(table.place.reach)      # that is what they are here for
		if d < least:
			least = d
			best = r
	return best


## On a strap or up on something.
static func _towed(r: Cars.Row) -> bool:
	return r.pulled != null


## Did a player drive it here, or whatever it hangs on?
func _came_with(r: Cars.Row) -> bool:
	for n in Cars.Towing.MOST + 1:
		if r == null or r.used >= 0.0:
			return r != null
		r = cars.rows.get(r.pulled.by) if r.pulled != null else null
	return false


## 0 a wreck .. 1 as new.
static func shape(r: Cars.Row) -> float:
	return r.shape.worth() if r.shape != null else 1.0


## What it brings: [$, why (want, off, parts), number on the list]
func offer(r: Cars.Row) -> Array:
	var is_hot := theft.hot(r)
	var list: Array = _state.wants
	var pay := _price(r.model) * float(table.parts if is_hot else table.off)
	var why := "parts" if is_hot else "off"
	var k := -1
	if not is_hot and shape(r) > 0.35:
		for i in list.size():
			if list[i].model == r.model and (int(list[i].color) < 0 or int(list[i].color) == r.color):
				pay = float(list[i].pay)
				why = "want"
				k = i
	pay *= lerpf(0.3, 1.0, shape(r))
	if not theft.bugs(r).is_empty():
		pay *= 1.0 - float(table.calling)
	return [maxi(roundi(pay / 5.0) * 5, int(table.least)), why, k]


# ------------------------------------------------------------------------------------------------------------- what we ask
## What there is to pick from, on the machine of whoever stands there: [text, ...]
func options() -> Array:
	var car: Dictionary = board.get("car", {})
	match page:
		"car":
			if car.is_empty():
				page = ""
			else:
				return ["SELL IT, $%d%s" % [int(car.pay), {"want": " (ON THE LIST)", "parts": " (FOR PARTS)", "off": ""}[car.why]], "PULL THE TRACKERS, $%d" % int(car.pull), "RESPRAY, $%d" % int(car.paint), "NEW PLATE AND PAPERS, $%d" % int(car.papers),
					"IT'S YOURS" if bool(car.mine) else ("MAKE IT MINE, $%d" % int(car.own) if not bool(car.hot) else "TOO HOT TO REGISTER: PAPERS FIRST")]
		"gear":
			var all_: Array = board.get("gear", [])
			if _from >= all_.size():
				_from = 0
			return all_.slice(_from, _from + ROWS).map(func(g: Array) -> String: return "%s, $%d" % [Gear.row(String(g[0])).name, int(g[1])] if bool(g[2]) else "%s: BRING %d CARS FIRST" % [Gear.row(String(g[0])).name, int(Gear.row(String(g[0])).sold)]) + (["SHOW ME THE REST"] if all_.size() > ROWS else [])
		"want":
			return (board.get("wants", []) as Array).map(func(w: Array) -> String: return "%s: %s%s, $%d" % [w[0], (_color(w[1], int(w[2])) + " ") if int(w[2]) >= 0 else "", String(Models.row(w[1]).name).to_upper(), int(w[3])])
	var out: Array = []
	for k: String in _pages():
		out.append(PAGES[k] if k != "car" else "THIS %s" % String(Models.row(String(car.model)).name).to_upper())
	if int(board.get("find", 0)) > 0:
		out.append("FIND MY CAR, $%d" % int(board.find))
	return out


static func _color(model: String, n: int) -> String:
	var list: Array = Models.row(model).colors
	return Radio.color_word(Color(String(list[n % list.size()]))).to_upper()


func _pages() -> Array:
	var out: Array = ["want"]
	if not (board.get("gear", []) as Array).is_empty():
		out.push_front("gear")
	if not (board.get("car", {}) as Dictionary).is_empty():
		out.push_front("car")
	return out


## Number i of options(). true: the talk goes on.
func pick(i: int) -> bool:
	if page == "":
		if i < _pages().size():
			page = _pages()[i]
			_from = 0
			return true
		ask("find")
		return false
	match page:
		"car": ask(["sell", "pull", "paint", "papers", "own"][clampi(i, 0, 4)])
		"gear":
			if i >= mini(ROWS, (board.gear as Array).size() - _from):
				_from = _from + ROWS if _from + ROWS < (board.gear as Array).size() else 0
				return true
			ask("gear_" + String(board.gear[_from + i][0]))
	page = ""
	return false


func ask(what: String) -> void:
	Net.calls.send(&"garage_do", what)


func _asked(peer: int, x: Variant) -> void:
	if not x is String or not players.bodies.has(peer) or not Net.is_host():
		return
	var b: Body = players.bodies[peer]
	if people.near(id(), b.at()) > NEAR + 1.0 or b.health <= 0.0:
		return
	var what := String(x)
	if what == "hello":
		say("hello")
		return
	_quiet = 0.0
	if int(theft.police.heat_of(peer)) > 0:
		say("cops")
		return
	if what.begins_with("gear_"):
		_sell_gear(peer, what.trim_prefix("gear_"))
	elif what == "find":
		_find(peer)
	else:
		_work(peer, what)
	_inform(peer)


func say(what: String) -> void:
	if _quiet > 0.0 and what == "hello":
		return
	_quiet = 3.0
	var list: Array = table.lines[what]
	var text := String(list[randi() % list.size()])
	Net.calls.send(&"line", [id(), text, 1.6 + text.length() * 0.055])


func _pays(peer: int, sum: int) -> bool:
	if not Wallet.pay(peer, sum, &"garage"):
		say("short")
		return false
	return true


func _sell_gear(peer: int, what: String) -> void:
	if not (Gear.tools().gear as Dictionary).has(what) or theft.gear_of(peer) & int(Gear.row(what).bit):
		return
	if theft.sold(peer) < int(Gear.row(what).sold):
		say("trust")
	elif _pays(peer, int(Gear.row(what).price)):
		theft.give(peer, what)
		theft.note(peer, "%s, IN YOUR POCKET" % Gear.row(what).name)
		say("gear")


func _find(peer: int) -> void:
	if theft.lost(peer).is_empty():
		return
	var s := _free_curb()
	if s.is_empty():
		return
	if _pays(peer, int(table.work.find)):
		var r := theft.bring_back(peer, s)
		theft.note(peer, "YOUR CAR: %s" % Theft._way((players.bodies[peer] as Body).at(), r.at))
		say("done")


func _free_curb() -> Dictionary:
	return theft.curb(place())


func _work(peer: int, what: String) -> void:
	var r := brought(peer)
	if r == null or not r.riders.is_empty():
		return
	var work: Dictionary = table.work
	match what:
		"sell":
			if not (loads.manifest.get(r.id, []) as Array).is_empty():
				say("full")
				return
			var o := offer(r)
			if int(o[2]) >= 0:
				(_state.wants as Array).remove_at(int(o[2]))
				_fill()
			Wallet.change(peer, int(o[0]), &"car")
			theft.brought_one(peer)
			theft.note(peer, "SOLD FOR $%d" % int(o[0]))
			Events.post(&"car_sold", [r.id, peer, int(o[0])])
			say("wreck" if shape(r) < 0.35 else ("parts" if o[1] == "parts" else "sold"))
			_take_away(r)
		"pull":
			if _pays(peer, int(work.pull)):
				var n := theft.clean(r)
				theft.note(peer, "%d TRACKER%s OUT OF IT" % [n, "" if n == 1 else "S"] if n > 0 else "NOTHING IN IT. YOU PAID FOR PEACE OF MIND")
				say("done")
		"paint":
			if _pays(peer, int(work.paint)):
				var n := (Models.row(r.model).colors as Array).size()
				if n > 1:
					r.color = (r.color + 1 + dice.randi() % (n - 1)) % n
				cars._keep(r)
				say("done")
		"papers":
			if _pays(peer, int(work.papers)):
				r.theft.vin = (r.id & 0xffffff) ^ (dice.randi() & 0xffffff | 1)
				Dossier.other[r.id] = int(r.theft.vin)
				Dossier.bare.erase(r.id)
				r.life.erase("p")
				r.life.erase("h")
				r.theft.erase("told")      # that was another car
				if theft.bugs(r).is_empty():
					theft.calling.erase(r.id)
				r.owner = -1
				theft.note(peer, "IT IS %s NOW" % Dossier.plate(r.id))
				cars._keep(r)
				say("done")
		"own":
			if r.theft.has("mine") or theft.hot(r):
				return
			if _pays(peer, int(work.own)):
				theft.make_own(peer, r)
				say("mine")


## Somebody of Birdie's drives it off.
func _take_away(r: Cars.Row) -> void:
	theft.calling.erase(r.id)
	if r.tows != 0:                    # what it pulled stays here
		cars.towing.cut(r.tows)
	if r.decked != 0:
		cars.towing.cut(r.decked)
	if r.pulled != null:
		if r.pulled.kind == Cars.Towing.DECK and not Models.bare(r.model) and cars.towing.clear_behind(r):
			cars.towing.lower(r.id)    # down the ramp first
			r.theft.erase("mine")
			r.used = -1.0
			r.keep = true
			_down.append(r)
			return
		cars.towing.cut(r.pulled.what)
		if Models.bare(r.model) or r.car == null:
			cars.remove(r.id)
			return
	r.theft.erase("mine")
	r.sec = 0
	if r.shape != null and (r.shape.lost_wheels() > 0 or shape(r) < 0.35) or r.car == null:
		cars.remove(r.id)
		return
	r.used = -1.0
	r.npc = true
	r.keep = false
	town.set_off(r)


# ----------------------------------------------------------------------------------------------------------------- a tick
func _physics_process(dt: float) -> void:
	if Net.is_host() and dice != null:
		people.step(dt)


func _tick(_dt: float) -> void:
	var t0 := Cost.begin()
	_quiet -= Clock.DT
	if Clock.tick_count % 2 == 0:
		for a: Cast.Actor in people.all.values():
			if a.body != null:
				people.tell(a)
	if Clock.tick_count % 15 == 7:
		people.look()
		for peer: int in players.bodies:
			if (players.bodies[peer] as Body).at().distance_to(place()) < TOLD:
				_inform(peer)
	for r: Cars.Row in _down.duplicate():
		if not cars.rows.has(r.id):
			_down.erase(r)
		elif r.pulled == null:
			_down.erase(r)
			_take_away(r)
	if Clock.tick_count % 900 == 13:
		_fill()
	Cost.end(&"garage", t0)


func _inform(peer: int) -> void:
	if not Net.is_ready(peer) and peer != Net.my_peer():
		return
	var r := brought(peer)
	var car := {}
	var work: Dictionary = table.work
	if r != null and r.riders.is_empty():
		var o := offer(r)
		car = {"model": r.model, "pay": o[0], "why": o[1], "pull": work.pull, "paint": work.paint, "papers": work.papers, "own": work.own, "mine": r.theft.has("mine"), "hot": theft.hot(r)}
	var gear: Array = []
	for what: String in Gear.tools().gear:
		var g := Gear.row(what)
		if theft.gear_of(peer) & int(g.bit) == 0:
			gear.append([what, int(g.price), theft.sold(peer) >= int(g.sold)])
	var now := {"wants": _list(), "car": car, "gear": gear, "find": int(work.find) if not theft.lost(peer).is_empty() else 0}
	if _sent.get(peer) != now:
		_sent[peer] = now.duplicate(true)
		Net.calls.send(&"board", now, peer)
