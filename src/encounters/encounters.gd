extends Node
## Small things that happen near players: somebody is robbed, a bag is snatched, a wallet lies there, a drunk wants to talk.
## The people in them live here and go on with their day afterwards, and remember who helped them and who didn't.
##
## What can happen is rows in data/encounters/scenes.json, no code: who is in it, and beats. A beat says what each of them does
## (`set`), what is said, what a player can answer (`offers`) and which event leads to which beat (`on`). In here is what those
## words mean. docs/systems/encounters.md
##
## The host plays them; everybody is told which beat a scene is in and who is who (`shows`), and reads the rest from the same rows.

const Residents := preload("res://src/pop/residents.gd")
const Life := Residents.Life
const M := Residents.M
const Strays := preload("res://src/pop/strays.gd")
const Minds := preload("res://src/pop/minds.gd")
const Tempers := preload("res://src/pop/tempers.gd")
const Works := preload("res://src/traffic/works.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cmd := preload("res://src/actors/cmd.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Persist := preload("res://src/core/persist.gd")
const Cost := preload("res://src/core/cost.gd")
const TABLE := "res://data/encounters/scenes.json"
const DT := 1.0 / 60.0
const EVERY := 3                   # ticks between two looks at what is going on
const MOST := 3                    # scenes at once
const APART := 90.0                # m between two
const LONG := 9.0                  # m of sidewalk they need
const WAKE := 24.0                 # m, unless the row says otherwise
const WAITS := 70.0                # s they wait for somebody to come by
const REACH := 3.4                 # m from which one can answer
const HAIL := 8.0                  # and out of a car
const FAR := 17.0                  # m: somebody has walked away
const TOOK := 3.5                  # m from money that is gone within which a player has it
const LOST := 62.0                 # m from every player where whoever runs has got away
const LATELY := 5                  # that many others before the same one again
const POSES := {"wave": 1, "point": 2, "talk": Residents.TALK, "phone": Residents.PHONE, "hands": Residents.HANDS, "fists": Residents.FISTS, "hurt": Residents.HURT}

signal noted(text: String)         # our own screen
signal sent(at: Vector3)           # our own map gets a mark there
signal began(id: String)           # host
signal turned(id: String, beat: String)

## Somebody in one.
class Actor:
	var role := ""
	var l: Life
	var bad := false
	var order: Array = ["stand", "", ""]
	var there := false             # where they were told to go
	var told := false              #   and the scene knows
	var t := 0.0                   # s with this order
	var legs := Works.Person.new()
	var path := PackedVector3Array()       # stroll
	var k := 0
	var slot := 0                  # the gun they have out
	var had := ""                  # the one they really own
	var aimed := 0.0               # s somebody has held a gun on them
	var fear := 0.0                # s until they can be scared again
	var riding := false
	var left := false              # not in it any more

	func body(players: Players) -> Body:
		return players.strays.get(l.one.id)

class Scene:
	var n := 0
	var id := ""
	var row: Dictionary
	var beat := ""
	var t := 0.0
	var awake := false
	var at := Vector3.ZERO
	var peer := 0                  # whom it is about
	var cast: Dictionary = {}      # role -> Actor
	var purse := 0
	var holder := ""               # who has it
	var loot := 0                  # its number in persist.gd while it lies there
	var loot_at := Vector3.INF
	var car := 0
	var empty := 0.0               # s nobody has been at the wheel
	var goal := Vector3.INF
	var lines: Array = []          # [s until, role, text]
	var over := false

static var _table: Dictionary = {}

var players: Players
var residents: Residents
var minds: Minds
var tempers: Tempers
var social: Node = null
var police: Node = null
var combat: Node = null
var intent: Node = null
var lifecycle: Node = null
var ward: Node = null
var cash: Node = null
var burglary: Node = null
var left: Persist = null
var cars: Cars = null
var town: Node = null
var stands: Node = null
var story: Node = null
var auto := true                   # begins some by itself
var scenes: Array[Scene] = []      # host
var shows: Dictionary = {}         # everywhere: number -> {id, beat, cast: {role: person}, purse, mark, car, rider}
var count := {}                    # for tests: row -> how often
var _dice: RandomNumberGenerator
var _wait: Dictionary = {}         # peer -> s
var _next := 1
var _villains: Dictionary = {}     # person -> tick until which hurting them is a good deed


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


func _ready() -> void:
	Net.calls.on(&"enc", _told)
	Net.calls.on(&"enc_note", func(_from: int, x: String) -> void: noted.emit(x))
	Net.calls.on(&"enc_goal", func(_from: int, x: Vector3) -> void: sent.emit(x))
	Net.calls.on(&"enc_do", _asked, true)
	if not Net.is_host() or Game.state == null:
		return
	auto = OS.get_environment("RAINSHADOW_STILL") == ""
	_dice = Game.state.rng.stream("encounters")
	Clock.tick.connect(_tick)
	Net.player_ready.connect(_welcome)
	combat.hit.connect(_hit)
	combat.out_cold.connect(_cold)
	left.went.connect(_went)
	if social != null:
		social.scene = _spoken
		social.heroes = _heroes


func _exit_tree() -> void:
	for n: StringName in [&"enc", &"enc_note", &"enc_goal", &"enc_do"]:
		Net.calls.off(n)
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
		Net.player_ready.disconnect(_welcome)
	if social != null:
		social.scene = Callable()
		social.heroes = Callable()
	for s in scenes:
		s.cast.clear()
	scenes.clear()


# ------------------------------------------------------------------------------------------------------------- everywhere
## [n, id, beat, {role: person}, purse, mark, car, who rides in it], or [n]: that was it.
func _told(_from: int, x: Array) -> void:
	if x.size() == 1:
		shows.erase(int(x[0]))
	else:
		shows[int(x[0])] = {"id": String(x[1]), "beat": String(x[2]), "cast": x[3], "purse": int(x[4]), "mark": x[5], "car": int(x[6]), "rider": int(x[7])}


## Is this somebody who is in one right now?
func casts(id: int) -> bool:
	for n: int in shows:
		if ((shows[n].cast as Dictionary).values()).has(id):
			return true
	return false


## What we can answer from here: [[scene, which, text, person], ...]. money: what we have on us.
func offers(me: Body, tick: float, money: int) -> Array:
	var out: Array = []
	if shows.is_empty() or me.health <= 0.0 or not me.mode in [Body.Mode.GROUND, Body.Mode.RIDE]:
		return out
	var rides := me.mode == Body.Mode.RIDE
	var best := INF
	for n: int in shows:
		var x: Dictionary = shows[n]
		var list: Array = _beat(x.id, x.beat).get("offers", [])
		if list.is_empty() or not (x.cast as Dictionary).has(list[0].role):
			continue
		var id := int(x.cast[list[0].role])
		if not Game.people.has(id) or combat.is_down(id):
			continue
		var p := Game.people.position(id, tick)
		var d := Vector3(p[0], p[1], p[2]).distance_to(me.at())
		if d > (HAIL if rides else REACH) or d >= best:
			continue
		var mine: Array = []
		for i in list.size():
			var o: Dictionary = list[i]
			if bool(o.get("ride", false)) != rides and (rides or o.has("ride")) or rides and not has_seat(cars.rows.get(me.ride), me.spot):
				continue
			if o.get("cost") is float and money < int(o.cost):
				continue
			mine.append([n, i, String(o.text).format({"sum": int(x.purse)}), id])
		if not mine.is_empty():
			best = d
			out = mine
	return out


func answer(o: Array) -> void:
	Net.calls.send(&"enc_do", [int(o[0]), String(shows[o[0]].beat), int(o[1])])


## Can whoever sits at the wheel take somebody along?
static func has_seat(r: Cars.Row, spot: int) -> bool:
	return r != null and spot == 0 and r.vel.length() < 1.2 and not r.mate and not r.riders.has(1) and not Cars.Models.bike(r.model) and Cars.Models.seats(r.model).size() > 1


## Where to put dots on the map: world, only what is close.
func marks(from: Vector3, tick: float) -> Array:
	var out: Array = []
	for n: int in shows:
		var x: Dictionary = shows[n]
		if not bool((table().scenes[x.id] as Dictionary).get("mark", false)) or int(x.car) != 0:
			continue
		var at: Vector3 = x.mark
		if at == Vector3.INF:
			var id := int((x.cast as Dictionary).values()[0]) if not (x.cast as Dictionary).is_empty() else 0
			if not Game.people.has(id):
				continue
			var p := Game.people.position(id, tick)
			at = Vector3(p[0], p[1], p[2])
		if at.distance_to(from) < 80.0:
			out.append(at)
	return out


static func _beat(id: String, beat: String) -> Dictionary:
	return (table().scenes[id].beats as Dictionary).get(beat, {})


# --------------------------------------------------------------------------------------------------------- the host: telling
func _say_all(s: Scene) -> void:
	Net.calls.send(&"enc", _word(s))


func _word(s: Scene) -> Array:
	var who: Dictionary = {}
	var rider := 0
	for role: String in s.cast:
		var a: Actor = s.cast[role]
		if not a.left:
			who[role] = a.l.one.id
		if a.riding:
			rider = a.l.one.id
	return [s.n, s.id, s.beat, who, s.purse, s.loot_at, s.car, rider]


func _welcome(peer: int) -> void:
	for s in scenes:
		if s.awake:
			Net.calls.send(&"enc", _word(s), peer)


func note(peer: int, text: String) -> void:
	Net.calls.send(&"enc_note", text, peer)


# ------------------------------------------------------------------------------------------------- the host: when and where
func _tick(dt: float) -> void:
	if Game.state == null or Clock.tick_count % EVERY != 0:
		return
	var t0 := Cost.begin()
	var long := dt * EVERY
	for s: Scene in scenes.duplicate():
		_play(s, long)
	if auto and Clock.tick_count % 30 == 0:
		for peer: int in players.bodies:
			_think_of_one(peer, 30.0 * dt)
	if Clock.tick_count % 1800 == 0:
		for id: int in _villains.keys():
			if int(_villains[id]) < Clock.tick_count:
				_villains.erase(id)
	Cost.end(&"encounters", t0)


func _think_of_one(peer: int, dt: float) -> void:
	var t := table()
	if not _wait.has(peer):
		_wait[peer] = float(t.first)
	_wait[peer] = float(_wait[peer]) - dt
	if float(_wait[peer]) > 0.0:
		return
	_wait[peer] = 4.0                  # no good moment, or no good place: soon again
	if not idle(peer):
		return
	var id := _choose(peer)
	if id != "" and start(id, peer) != null:
		_wait[peer] = _dice.randf_range(float(t.every[0]), float(t.every[1]))


## Has somebody nothing better to do right now?
func idle(peer: int) -> bool:
	var b: Body = players.bodies.get(peer)
	if b == null or b.health <= 0.0 or not b.mode in [Body.Mode.GROUND, Body.Mode.RIDE] or scenes.size() >= MOST or b.velocity.length() > 24.0:
		return false
	if police != null and (int(police.heat_of(peer)) > 0 or police.book.case_of(Players.id_of(peer)) != null):
		return false
	if story != null and story.group_of(Wallet.key_of(peer)) != null:
		return false
	for s in scenes:
		if s.at.distance_to(b.at()) < APART:
			return false
	for r: Variant in residents.rooms.values():
		if r.holds(b.at()):
			return false
	return residents.walks.off(b.at()) < 25.0


static func on_now(row: Dictionary, game_s: float) -> bool:
	var h := fposmod(game_s / 3600.0, 24.0)
	return h >= float(row.hours[0]) and h < float(row.hours[1]) or h + 24.0 < float(row.hours[1])


## Could that happen to them now?
func fits(row: Dictionary, peer: int) -> bool:
	var b: Body = players.bodies[peer]
	if not on_now(row, Clock.game_s) or b.mode == Body.Mode.RIDE and (bool(row.get("on_foot", false)) or float(row.get("wake", WAKE)) == 0.0):
		return false
	if Wallet.has(peer) < int(row.get("cash", 0)):
		return false
	return not row.has("goal") or ward != null and ward.closest(b.at()) != null


func _choose(peer: int) -> String:
	var last: Array = (Game.state.people.get_or_add("encounters", {}) as Dictionary).get_or_add("last", [])
	var may: Array = []
	for id: String in table().scenes:
		if not last.has(id) and fits(table().scenes[id], peer):
			may.append([float(table().scenes[id].weight), id])
	return _pick(may) if not may.is_empty() else ""


## [[weight, x], ...], or just x.
func _pick(list: Variant) -> String:
	if not list is Array:
		return String(list)
	var sum := 0.0
	for e: Array in list:
		sum += float(e[0])
	var k := _dice.randf() * sum
	for e: Array in list:
		k -= float(e[0])
		if k <= 0.0:
			return String(e[1])
	return String(list[-1][1])


## A stretch of sidewalk near them that nobody is looking at: points, the first is where it happens. [] = none right now.
func _somewhere(peer: int) -> PackedVector3Array:
	var b: Body = players.bodies[peer]
	var walks := residents.walks
	var from := walks.nearest(b.at())
	var corners := walks.corners_by(b.at())
	var ahead := Vector3(-sin(b.look_yaw), 0, -cos(b.look_yaw)) if b.mode != Body.Mode.RIDE or b.velocity.length() < 3.0 else (b.velocity * Vector3(1, 0, 1)).normalized()
	var near := float(table().at[0])
	var far := float(table().at[1]) * (1.5 if b.mode == Body.Mode.RIDE else 1.0)
	var best := PackedVector3Array()
	var most := -INF
	if corners.is_empty():
		return best
	for n in 6:
		var ids := walks.route(from, corners[_dice.randi() % corners.size()])
		var run := PackedVector3Array()    # from one crossing to the next
		for k in ids.size() + 1:
			if k == ids.size() or k > 0 and walks.crossing(ids[k - 1], ids[k]) != null:
				var long := _length(run)
				if long > LONG + 1.0:
					var m := _dice.randf() * (long - LONG)
					var p := _along(run, m)
					var d := p.distance_to(b.at())
					if d >= near and d <= far and not _seen(p) and (players.solids == null or players.solids.ready_at(p.x, p.z)):
						var good := (p - b.at()).normalized().dot(ahead) + _dice.randf() * 0.5
						if good > most:
							most = good
							best = PackedVector3Array([p, _along(run, m + LONG)])
				run = PackedVector3Array()
			if k < ids.size():
				run.append(walks.at[ids[k]])
	return best


static func _length(pts: PackedVector3Array) -> float:
	var sum := 0.0
	for i in range(1, pts.size()):
		sum += pts[i - 1].distance_to(pts[i])
	return sum


static func _along(pts: PackedVector3Array, m: float) -> Vector3:
	for i in range(1, pts.size()):
		var d := pts[i - 1].distance_to(pts[i])
		if m <= d and d > 0.0:
			return pts[i - 1].lerp(pts[i], m / d)
		m -= d
	return pts[-1]


## Would a player see somebody turn up there?
func _seen(p: Vector3) -> bool:
	for b: Body in players.bodies.values():
		var to := p - b.at()
		if to.length() < float(table().at[0]) * 0.8:
			return true
		if to.length() > 90.0 or to.normalized().dot(Vector3(-sin(b.look_yaw), 0, -cos(b.look_yaw))) < 0.25:
			continue
		if (combat._wall(b.at() + Vector3.UP * 1.6, p + Vector3.UP * 1.3) as Dictionary).is_empty():
			return true
	return false


## Begins one near them. at: there, whoever looks. null: not now.
func start(id: String, peer: int, at: PackedVector3Array = PackedVector3Array()) -> Scene:
	var row: Dictionary = table().scenes[id]
	if at.is_empty():
		at = _somewhere(peer)
	if at.is_empty():
		return null
	var cast: Dictionary = {}
	for role: String in row.cast:
		var l := _find(row.cast[role], cast.values())
		if l == null:
			return null
		cast[role] = l
	var s := Scene.new()
	s.n = _next
	_next += 1
	s.id = id
	s.row = row
	s.peer = peer
	s.at = at[0]
	if row.has("purse"):
		s.purse = _dice.randi_range(int(row.purse[0]), int(row.purse[1]))
	if row.has("share"):
		s.purse = clampi(roundi(Wallet.has(peer) * _dice.randf_range(float(row.share[0]), float(row.share[1])) / 10.0) * 10, 20, int(row.most))
	var way := (at[1] - at[0]).normalized() if at.size() > 1 else Vector3.RIGHT
	for role: String in cast:
		var a := Actor.new()
		a.role = role
		a.l = cast[role]
		a.bad = bool(row.cast[role].get("bad", false))
		a.had = a.l.one.gun
		var off := 0.0 if s.cast.is_empty() else float(row.cast[role].get("near", 7.0))
		var other: Actor = null if s.cast.is_empty() else s.cast.values()[0]
		s.cast[role] = a
		if not _bring(a, at[0] + way * off, atan2(-way.x, -way.z)):
			_end(s)
			return null
		if other != null:              # until somebody comes by they are only two people in the street
			a.order = ["stand", other.role, ""]
			other.order = ["stand", role, ""]
	scenes.append(s)
	var mem: Dictionary = Game.state.people.get_or_add("encounters", {})
	var last: Array = mem.get_or_add("last", [])
	last.append(id)
	while last.size() > LATELY:
		last.pop_front()
	count[id] = int(count.get(id, 0)) + 1
	began.emit(id)
	return s


## Somebody who could be that, whom nobody misses where they are.
func _find(want: Dictionary, but: Array) -> Life:
	var n := residents.lives.size()
	var from := _dice.randi() % n
	for k in mini(n, 900):
		var l := residents.lives[(from + k * 7) % n]
		if not l.mode in [M.IN, M.WALK] or l.plan.is_empty() or l.away != "" or l.post >= 0 or l.fled or l.scared > 0.0 or l.due != 0 or but.has(l) or minds.busy.has(l) or l.one.age < 18:
			continue
		if residents.close.has(l.one.id) or tempers.rows.has(l) or lifecycle != null and lifecycle.patients.has(l):
			continue
		if stands != null and stands.all.any(func(x: RefCounted) -> bool: return x.life == l) or bool(want.get("idle", false)) and l.one.work >= 0:
			continue
		var good := true
		for key: String in want:
			if key == "age":
				good = good and l.one.age >= int(want.age[0]) and l.one.age <= int(want.age[1])
			elif l.one.traits.has(key):
				good = good and float(l.one.traits[key]) >= float(want[key][0]) and float(l.one.traits[key]) <= float(want[key][1])
		if good:
			return l
	return null


## Into the street there, with a body that does what the scene says.
func _bring(a: Actor, at: Vector3, yaw: float) -> bool:
	var l := a.l
	residents._work(l, -1)
	residents._leave_seat(l)
	residents._vanish(l)
	l.held = 0.0
	l.gesture = 0
	residents._follow(l, PackedVector3Array([at]), PackedInt64Array(), PackedVector3Array())
	l.yaw = yaw
	if residents.flesh(l.one.id, at) == null:
		return false
	minds.busy[l] = true
	residents.steady[l] = Clock.tick_count + 600 * Clock.TICK_HZ
	return _lead(a)


func _lead(a: Actor) -> bool:
	a.legs = Works.Person.new()
	return residents.strays.lead(a.l.one.id, _mind.bind(a), func(b: Body) -> void: combat.fire(a.l.one.id, b, b.shot))


func _scene_of(a: Actor) -> Scene:
	for s in scenes:
		if s.cast.get(a.role) == a:
			return s
	return null


# ------------------------------------------------------------------------------------------------------ the host: what happens
func _play(s: Scene, dt: float) -> void:
	if not players.bodies.has(s.peer):
		var other := _nearest(s.at)
		if other == 0:
			_end(s)
			return
		s.peer = other
	s.t += dt
	var near := _nearest(s.at)
	var d := (players.bodies[near] as Body).at().distance_to(s.at)
	if not s.awake:
		var wake := float(s.row.get("wake", WAKE))
		if wake > 0.0 and (players.bodies[near] as Body).mode == Body.Mode.RIDE:
			wake *= 1.8
		if wake == 0.0 or d < wake:
			s.awake = true
			s.peer = near if wake > 0.0 else s.peer
			_go(s, "start")
		elif s.t > WAITS or d > 100.0 or s.cast.values().any(func(a: Actor) -> bool: return a.l.mode != M.BODY):
			_end(s)
		return
	for e: Array in s.lines.duplicate():
		e[0] = float(e[0]) - dt
		if float(e[0]) <= 0.0:
			s.lines.erase(e)
			var a: Actor = s.cast[e[1]]
			if not a.left and not combat.is_down(a.l.one.id):
				if a.riding:           # out of the car, or nobody would hear it
					Net.calls.send(&"line", [s.car, String(e[2]), 1.8 + String(e[2]).length() * 0.055])
				else:
					minds.say(a.l, String(e[2]))
	for role: String in s.cast:
		_look_after(s, s.cast[role], dt)
		if s.over:
			return
	var on: Dictionary = _beat(s.id, s.beat).get("on", {})
	for key: String in on:
		var part := key.split(" ")
		match part[0]:
			"time":
				if s.t >= float(on[key][0]):
					_turn(s, on[key][1])
					return
			"near", "far":
				var a: Actor = s.cast[part[1]]
				if a.left:
					continue
				var at := _at(a)
				if part[0] == "near":
					var peer := _nearest(at)
					if (players.bodies[peer] as Body).at().distance_to(at) < float(on[key][0]):
						s.peer = peer
						_turn(s, on[key][1])
						return
				elif (players.bodies[s.peer] as Body).at().distance_to(at) > FAR:
					_turn(s, on[key])
					return
			"loot":
				if s.loot != 0:
					_turn(s, on[key])
					return
	if s.car != 0:
		_ride(s, dt)


## What happens to each of them, whether or not this beat waits for it.
func _look_after(s: Scene, a: Actor, dt: float) -> void:
	if a.left or a.riding:
		return
	var id := a.l.one.id
	var b := a.body(players)
	a.t += dt
	a.fear -= dt
	if combat.is_down(id):
		a.left = true
		_falls(s, a)
		_happens(s, "dead", a, 0)
		return
	if a.l.mode != M.BODY or b == null or b.at().distance_to((players.bodies[_nearest(b.at())] as Body).at()) > LOST:
		_let(a)
		if s.holder == a.role:
			s.holder = ""
		_happens(s, "gone", a, 0)
		return
	if a.order[0] == "fight":
		var r: Tempers.Row = tempers.rows.get(a.l)
		if a.t > 0.3 and (r == null or r.how == Tempers.How.NONE):
			var foe: Body = players.bodies.get(s.peer)
			var won := foe != null and (foe.health <= 0.0 or foe.mode == Body.Mode.DOWN)
			a.order = ["stand", "you", ""]
			_lead(a)
			_happens(s, "won" if won else "over", a, 0)
		return
	if not residents.strays.led(id) and b.mode == Body.Mode.GROUND:      # something else got hold of them for a moment
		_lead(a)
	if a.there and a.order[0] in ["go", "door", "board"]:
		if a.order[0] == "board":
			_aboard(s, a)
			return
		if not a.told:
			a.told = true
			if _happens(s, "there", a, 0):
				return
	# A gun held on them, or bullets.
	var by := _covers(b)
	a.aimed = a.aimed + dt if by != 0 else maxf(a.aimed - dt, 0.0)
	if a.fear <= 0.0 and (a.aimed > 0.45 or intent != null and float(intent.strain(id)) >= 0.8):
		a.fear = 2.5
		a.aimed = 0.0
		if by == 0 and intent.nerves.has(id):
			by = Players.peer_of(int(intent.nerves[id].by))
		_happens(s, "scared", a, by)


## Which player holds a gun on them. 0: nobody.
func _covers(b: Body) -> int:
	for peer: int in players.bodies:
		if players.bodies[peer].arms.armed() and intent != null and intent._covered(b, Players.id_of(peer), 20.0):
			return peer
	return 0


func _nearest(at: Vector3) -> int:
	var best := 0
	var least := INF
	for peer: int in players.bodies:
		var d := (players.bodies[peer] as Body).at().distance_squared_to(at)
		if d < least:
			least = d
			best = peer
	return best


func _at(a: Actor) -> Vector3:
	var b := a.body(players)
	return b.at() if b != null else a.l.at


## An event. true: this beat, or the whole scene, has something to say to it.
func _happens(s: Scene, what: String, a: Actor, peer: int) -> bool:
	if s.over or not s.awake:
		return false
	var key := what + " " + a.role if a != null else what
	var on: Dictionary = _beat(s.id, s.beat).get("on", {})
	var next: Variant = on.get(key, (s.row.get("always", {}) as Dictionary).get(key))
	if next == null:
		return what == "dead" and _happens(s, "gone", a, peer)
	if next is String and next == "":
		return true
	if peer != 0 and players.bodies.has(peer):
		s.peer = peer
	_turn(s, next)
	return true


func _turn(s: Scene, next: Variant) -> void:
	_go(s, _pick(next))


func _go(s: Scene, beat: String) -> void:
	if s.over:
		return
	if beat == "end":
		_end(s)
		return
	s.beat = beat
	s.t = 0.0
	turned.emit(s.id, beat)
	var x := _beat(s.id, beat)
	for e: Array in x.get("do", []):
		_do(s, e)
		if s.over:
			return
	var wait := 0.0
	for e: Array in x.get("say", []):
		var list: Array = s.row.says[e[1]]
		s.lines.append([wait, String(e[0]), String(list[_dice.randi() % list.size()]).format({"sum": s.purse})])
		wait += 1.3
	for role: String in x.get("set", {}):
		_order(s, s.cast[role], x.set[role])
	_say_all(s)


func _order(s: Scene, a: Actor, order: Array) -> void:
	if a.left or a.riding:
		return
	if a.order[0] == "fight" and tempers.rows.has(a.l):
		tempers.stop(a.l, false)
	a.order = order
	a.there = false
	a.told = false
	a.t = 0.0
	a.path = PackedVector3Array()
	if order[0] == "fight":
		var gun: bool = order.size() > 2 and order[2] == "gun" and a.slot != 0
		if gun:
			a.l.one.gun = "tillicum_six"
		if not tempers._fight(a.l, Players.id_of(s.peer), Tempers.How.GUN if gun else Tempers.How.FISTS):
			a.order = ["away"]
			_lead(a)
		return
	_lead(a)


func _let(a: Actor) -> void:
	if a.left:
		return
	a.left = true
	a.l.one.gun = a.had
	if a.bad:
		_villains[a.l.one.id] = Clock.tick_count + 45 * Clock.TICK_HZ
	minds.busy.erase(a.l)
	residents.steady.erase(a.l)
	a.l.fled = false
	a.l.scared = 0.0
	if tempers.rows.has(a.l):
		tempers.stop(a.l, true)
	for x in residents.strays.list:
		if x.id == a.l.one.id and x.body.stun < Body.OUT:
			x.lead = Callable()
			x.cool = true
			x.pose = 0
			x.body.arms.cur = 0


func _end(s: Scene) -> void:
	if s.over:
		return
	s.over = true
	if s.car != 0:
		_alight(s)
	for a: Actor in s.cast.values():
		if a.role == s.holder and a.bad:
			a.l.one.cash += s.purse    # it can be picked from their pocket
		_let(a)
	scenes.erase(s)
	if s.awake:
		Net.calls.send(&"enc", [s.n])


# --------------------------------------------------------------------------------------------------------------- what is done
func _do(s: Scene, e: Array) -> void:
	var a: Actor = s.cast.get(e[1]) if e.size() > 1 and e[1] is String else null
	var b := a.body(players) if a != null else null
	var peer := s.peer
	match String(e[0]):
		"arm":
			if b != null:
				b.arms.take(String(e[2]), 6, 0)
				a.slot = b.arms.has(String(e[2]))
		"disarm":
			a.slot = 0
			if b != null:
				b.arms.cur = 0
		"toss":
			a.slot = 0
			if b != null:
				intent.drop(a.l.one.id)
		"take":
			s.holder = String(e[1])
			(s.cast[e[2]] as Actor).l.one.cash = maxi((s.cast[e[2]] as Actor).l.one.cash - s.purse, 0)
		"hold":
			s.holder = String(e[1])
		"shove":
			var v: Actor = s.cast[e[2]]
			combat.stagger(v.l.one.id, (_at(v) - _at(a)).normalized() * 3.4, 0.5)
		"drop":
			_falls(s, a)
		"lay":
			_lay(s, _at(a))
		"pay":
			var sum := mini(_dice.randi_range(int(e[2][0]), int(e[2][1])), Wallet.room(peer))
			if sum > 0:
				Wallet.change(peer, sum, &"thanks")
				note(peer, "$%d" % sum)
		"win":
			var sum := mini(int(e[2]), Wallet.room(peer))
			Wallet.change(peer, sum, &"won")
			note(peer, "$%d" % sum)
		"loot":
			Wallet.change(peer, mini(s.purse, Wallet.room(peer)), &"robbery")
			note(peer, "$%d" % s.purse)
		"like":
			if a != null and players.bodies.has(peer):
				minds.deed_seen(String(e[2]), a.l, peer, 0.95)
		"deed":
			minds.deed(String(e[1]), Players.id_of(peer), (players.bodies[peer] as Body).at())
		"note":
			note(peer, String(e[1]))
		"goods":
			var list: Array = e[1]
			var g: Array = list[_dice.randi() % list.size()]
			if burglary != null:
				(burglary._swag(peer) as Array).append([String(g[0]), int(g[1])])
				burglary._tell_swag(peer)
			note(peer, "%s, WORTH ABOUT $%d" % [g[0], int(g[1])])
		"fence":
			var r: Object = cash.fence_near(_at(a)) if cash != null else null
			var says: Array = s.row.says["fence" if r != null else "no_fence"]
			s.lines.append([0.0, a.role, String(says[_dice.randi() % says.size()]).format({"place": String(r.of.name) if r != null else ""})])
			if r != null:
				Net.calls.send(&"enc_goal", r.at, peer)
		"goal":
			var p: Object = ward.closest((players.bodies[peer] as Body).at()) if ward != null else null
			s.goal = p.room.at if p != null else Vector3.INF
			if p != null:
				Net.calls.send(&"enc_goal", s.goal, peer)
		"offend":
			if lifecycle != null:
				lifecycle.offend(a.l, String(e[2]))
		"sick":
			if lifecycle != null and not a.left:
				lifecycle.sick(a.l)
			_let(a)
		"hospital":
			if lifecycle != null and not a.left:
				_let(a)
				lifecycle.hospital(a.l)
		"alight":
			_alight(s)


## Whoever had the money doesn't any more: it lies there.
func _falls(s: Scene, a: Actor) -> void:
	if s.holder == a.role:
		s.holder = ""
		_lay(s, _at(a) + Vector3(0.4, 0, 0.2))


func _lay(s: Scene, at: Vector3) -> void:
	var under: Dictionary = combat._wall(at + Vector3.UP * 0.8, at + Vector3.DOWN * 3.0)
	if not under.is_empty():
		at = under.at
	s.loot = left.put("money", at + Vector3.UP * 0.02, 0.0, {"sum": s.purse, "things": 0, "_goods": [], "_of": ""})
	s.loot_at = at if s.loot != 0 else Vector3.INF


func _went(n: int, t: Dictionary, why: String) -> void:
	for s: Scene in scenes.duplicate():
		if s.loot != n:
			continue
		s.loot = 0
		s.loot_at = Vector3.INF
		var peer := _nearest(t.at)
		if why == "taken" and peer != 0 and (players.bodies[peer] as Body).at().distance_to(t.at) < TOOK:
			s.peer = peer
			if not _happens(s, "took", null, peer):
				_say_all(s)
		elif not _happens(s, "lost", null, 0):
			_say_all(s)


# ----------------------------------------------------------------------------------------------------------- what players do
func _asked(peer: int, x: Variant) -> void:
	if not Net.is_host() or not x is Array or (x as Array).size() != 3 or not x[0] is int or not x[1] is String or not x[2] is int:
		return
	var b: Body = players.bodies.get(peer)
	for s: Scene in scenes.duplicate():
		if s.n != int(x[0]) or s.beat != String(x[1]) or b == null or b.health <= 0.0:
			continue
		var list: Array = _beat(s.id, s.beat).get("offers", [])
		var i := int(x[2])
		if i < 0 or i >= list.size():
			return
		var o: Dictionary = list[i]
		var a: Actor = s.cast[o.role]
		var rides := b.mode == Body.Mode.RIDE
		if a.left or _at(a).distance_to(b.at()) > (HAIL if rides else REACH) + 1.5 or rides != bool(o.get("ride", false)):
			return
		if rides:
			var r := cars.of(peer)
			if not has_seat(r, b.spot):
				return
			s.car = r.id
		if o.has("cost"):
			var price := mini(s.purse, Wallet.has(peer)) if o.cost is String else int(o.cost)
			if not Wallet.pay(peer, price, &"street"):
				note(peer, "NOT ENOUGH ON YOU")
				return
			if o.cost is String:
				s.purse = price
		s.peer = peer
		_turn(s, o.to)
		return


## social.gd: a word across the street. true: we take it from here.
func _spoken(id: int, peer: int, way: String) -> bool:
	for s in scenes:
		for a: Actor in s.cast.values():
			if a.l.one.id == id and not a.left and a.order[0] != "fight":
				_happens(s, way, a, peer)
				return true
	return false


## social.gd: somebody got hurt who had it coming. "" = no opinion.
func _heroes(id: int, deadly: bool) -> String:
	var bad := int(_villains.get(id, 0)) > Clock.tick_count
	for s in scenes:
		for a: Actor in s.cast.values():
			bad = bad or a.bad and s.awake and a.l.one.id == id and s.beat != "start"
	return "" if not bad else ("self_defense" if deadly else "rescue")


func _hit(id: int, _zone: int, _at_: Vector3, by: int, took: float, health: float, sure: bool) -> void:
	if not sure or by == 0 or by == id or took <= 0.0 or health <= 0.0 or Players.is_city(by):
		return
	for s: Scene in scenes.duplicate():
		for a: Actor in s.cast.values():
			if a.l.one.id == id and not a.left:
				_happens(s, "hit", a, Players.peer_of(by))
				return


func _cold(id: int, by: int) -> void:
	for s: Scene in scenes.duplicate():
		for a: Actor in s.cast.values():
			if a.l.one.id == id and not a.left:
				_falls(s, a)
				_happens(s, "down", a, Players.peer_of(by) if not Players.is_city(by) else 0)
				return


# --------------------------------------------------------------------------------------------------------------------- a ride
func _seat_at(r: Cars.Row) -> Vector3:
	return r.xf() * (Cars.Models.seats(r.model)[1].out as Vector3)


## They are in, and nobody in the street any more.
func _aboard(s: Scene, a: Actor) -> void:
	var r: Cars.Row = cars.rows.get(s.car)
	if r == null or not has_seat(r, 0):
		s.car = 0
		a.there = false
		return
	a.riding = true
	r.mate = true
	residents.send_away(a.l, "riding", Clock.game_s + 7200.0)
	s.empty = 0.0
	_happens(s, "aboard", null, 0)


func _ride(s: Scene, dt: float) -> void:
	var a: Actor = null
	for x: Actor in s.cast.values():
		a = x if x.riding else a
	if a == null:
		return
	var r: Cars.Row = cars.rows.get(s.car)
	if r == null or r.at.distance_to((players.bodies[_nearest(r.at)] as Body).at()) > 60.0:
		_happens(s, "left", null, 0)
		return
	s.at = r.at
	s.empty = 0.0 if r.riders.has(0) else s.empty + dt
	if s.goal != Vector3.INF and r.vel.length() < 1.5 and Vector2(r.at.x - s.goal.x, r.at.z - s.goal.z).length() < 30.0:
		_happens(s, "arrived", null, int(r.riders.get(0, 0)))
	elif s.empty > 6.0:
		_happens(s, "left", null, 0)


func _alight(s: Scene) -> void:
	var r: Cars.Row = cars.rows.get(s.car)
	s.car = 0
	for a: Actor in s.cast.values():
		if not a.riding:
			continue
		a.riding = false
		var at := s.at
		if r != null:
			r.mate = false
			at = _seat_at(r)
		if s.over:                     # nobody is there to see it
			a.l.back = Clock.game_s
			minds.busy.erase(a.l)
			residents.steady.erase(a.l)
			a.left = true
			continue
		residents._up(a.l)
		if not _bring(a, at, 0.0):
			a.left = true
			minds.busy.erase(a.l)


# ----------------------------------------------------------------------------------------------------------- the host: bodies
## Where `what` is: a role, `you`, or the money. INF: nowhere.
func _place(s: Scene, what: String) -> Vector3:
	match what:
		"": return Vector3.INF
		"you":
			var b: Body = players.bodies.get(s.peer)
			return b.at() if b != null else Vector3.INF
		"loot": return s.loot_at
	var a: Actor = s.cast.get(what)
	return _at(a) if a != null and not a.riding else Vector3.INF


## One physics step of somebody in a scene.
func _mind(b: Body, a: Actor) -> Cmd:
	var c := Cmd.new()
	c.yaw = b.look_yaw
	c.aim_yaw = c.yaw
	c.slot = a.slot
	var s := _scene_of(a)
	var x: Strays.Stray = null
	for y in residents.strays.list:
		if y.id == a.l.one.id:
			x = y
	if s == null or x == null:
		return c
	x.pose = 0
	var o := a.order
	var to := _place(s, String(o[1])) if o.size() > 1 else Vector3.INF
	match String(o[0]):
		"stand":
			_stands(c, b, x, a, to, String(o[2]) if o.size() > 2 else "")
		"go":
			if to == Vector3.INF:
				a.there = true
			elif not a.there or b.at().distance_to(to) > float(o[2]) + 2.0:
				if _walks(c, b, a, to, float(o[2]), o.size() > 3 and String(o[3]) == "run"):
					a.there = true
			if a.there and to != Vector3.INF and c.move == Vector2.ZERO:
				town.works._face(c, b, to)
		"follow":
			if to != Vector3.INF and _walks(c, b, a, to, float(o[2]), b.at().distance_to(to) > 4.0):
				_stands(c, b, x, a, to, String(o[3]) if o.size() > 3 else "")
		"aim":
			_aims(c, b, to)
		"away":
			var from := _place(s, "you")
			x.from = from if from != Vector3.INF else s.at
			c = residents.strays._mind(x, b.at())
			c.slot = 0
			if fmod(a.t, 9.0) > 4.5:   # nobody can keep that up: somebody fast catches them
				c.buttons &= ~Cmd.B.SPRINT
		"stroll":
			if a.path.is_empty():
				a.path = _round(b.at())
				a.k = 0
			if _walks(c, b, a, a.path[a.k], 0.7, false):
				a.k = (a.k + 1) % a.path.size()
		"sway":
			var home := s.at - b.at()
			if to != Vector3.INF and fmod(a.t, 5.0) < 3.4:
				_stands(c, b, x, a, to, "talk")
			else:
				c.yaw = sin(a.t * 0.9 + a.l.one.slot) * 2.2 + (atan2(-home.x, -home.z) if Vector2(home.x, home.z).length() > 2.5 else a.l.one.slot * 1.3)
				c.move = Vector2(0.3 * sin(a.t * 2.3), 0.55)
				c.buttons = Cmd.B.WALK
		"board":
			var r: Cars.Row = cars.rows.get(s.car)
			if r != null and _walks(c, b, a, _seat_at(r), 0.9, true):
				a.there = true
		"door":
			if s.goal == Vector3.INF or _walks(c, b, a, s.goal, 2.4, true):
				a.there = true
	x.from = b.at()                    # or strays.gd thinks they have run far enough
	return c


func _stands(c: Cmd, b: Body, x: Strays.Stray, a: Actor, to: Vector3, pose: String) -> void:
	c.move = Vector2.ZERO
	c.buttons = 0
	if to != Vector3.INF:
		town.works._face(c, b, to)
	if POSES.has(pose):
		x.pose = int(POSES[pose])
		if pose == "talk" and fmod(a.t, 4.0) > 2.6 or pose == "wave" and fmod(a.t, 3.0) > 1.6 or pose == "point" and fmod(a.t, 4.0) > 2.2:
			x.pose = 0


## There? Slow, unless it is urgent.
func _walks(c: Cmd, b: Body, a: Actor, to: Vector3, near: float, run: bool) -> bool:
	if town.works.lead(c, b, a.legs, to, near):
		return true
	c.buttons = Cmd.B.WALK if not run else (Cmd.B.SPRINT if b.at().distance_to(to) > 9.0 else 0)
	return false


func _aims(c: Cmd, b: Body, to: Vector3) -> void:
	if to == Vector3.INF:
		return
	var aim := to + Vector3.UP * 1.25 - b.barrel()
	c.aim_yaw = atan2(-aim.x, -aim.z)
	c.aim_pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
	c.yaw = c.aim_yaw
	c.pitch = c.aim_pitch
	c.buttons = Cmd.B.AIM


## Along the sidewalk and back, without crossing a street.
func _round(at: Vector3) -> PackedVector3Array:
	var walks := residents.walks
	var from := walks.nearest(at)
	var out := PackedVector3Array()
	var corners := walks.corners_by(at)
	for n in 6:
		if corners.is_empty():
			break
		var ids := walks.route(from, corners[_dice.randi() % corners.size()])
		var some := PackedVector3Array()
		for k in ids.size():
			if k > 0 and walks.crossing(ids[k - 1], ids[k]) != null:
				break
			some.append(walks.at[ids[k]])
		if some.size() > out.size() or some.size() == out.size() and some.size() > 1 and some[-1].distance_to(at) > out[-1].distance_to(at):
			out = some
	if out.is_empty():
		out.append(at)
	var back := out.duplicate()
	back.reverse()
	out.append_array(back)
	return out
