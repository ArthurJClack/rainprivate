extends RefCounted
## The part of the police that floats: rounds, stops, searches and chases on the water. An agency whose row in
## data/police/agencies.json says `afloat` has boats for cars, and police.gd leaves all they do to this. Its officers stay
## aboard: they come alongside and do the rest from there. Host only. docs/systems/afloat.md

const Skipper := preload("res://src/vehicles/boat/skipper.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Berths := preload("res://src/vehicles/boat/berths.gd")
const Afloat := preload("res://src/traffic/afloat.gd")
const Stops := preload("res://src/police/stops.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Life := preload("res://src/vehicles/life/life.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Loads := preload("res://src/smuggling/loads.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Senses := preload("res://src/pop/senses.gd")
const Minds := preload("res://src/pop/minds.gd")
const Combat := preload("res://src/combat/combat.gd")
const Guns := preload("res://src/combat/guns.gd")
const Book := preload("res://src/police/book.gd")
const RADAR := 240.0               # m at which they still have a boat on the screen, day or night
const AWAKE := 520.0               # m from a player within which their boat is a boat; further off it is a place on the map
const CRUISE := 9.5                # m/s on their rounds
const HAILS := 90.0                # m a loudhailer carries
const GIVE := 17.0                 # s somebody has to slow down, once hailed
const REACH := 9.5                 # m between two boats that lie side by side, middle to middle
const HANDS := 6.5                 # m from which a swimmer is fished out
const SHORE := 60.0                # m they keep when somebody has gone ashore
const SHOOTS := 62.0               # m
const SPLASH := [170.0, 85.0]      # m from which they see something go overboard, by day and in the dark
const HOOK := 6.0                  # m from which a case in the water is fished out
const HOOK_FOR := 2.2              # s that takes

var police: Node = null
var water: Afloat = null           # src/traffic/afloat.gd
var fishing: Node = null           # src/world/fishing.gd
var docks: Array = []              # places.json
var said: Dictionary = {}          # for tests: what was called over the water -> how often
var _boxes: Dictionary = {}        # unit -> what they saw go into the water, or found there: ids of loads
var _hook: Dictionary = {}         # unit -> [s at the one they are after, s with the hook on it]
var _next: Dictionary = {}         # unit -> [s of its next shot, shots left in this burst]
var _last: Dictionary = {}         # "car what" -> s, police.now()
var _bumped: Dictionary = {}       # peer -> s, police.now()


func setup(p_police: Node, p_water: Afloat) -> void:
	police = p_police
	water = p_water
	docks = police.players.spots.data.get("docks", [])
	police.cars.hit.connect(_felt)


func leave() -> void:
	police = null
	water = null
	fishing = null
	_next.clear()
	_boxes.clear()
	_hook.clear()


func watch(loads: Loads) -> void:
	loads.overboard.dumped.connect(_dumped)


static func sails(b: Body, cars: Cars) -> bool:
	return Afloat.sails(b, cars)


## Out on the water: not on a dock, not under a pier.
func at_sea(at: Vector3) -> bool:
	return at.y < 2.6 and Skipper.wet(at.x, at.z)


## 0 .. 1: a boat they can't see by eye is still a dot on a screen.
func radar(e: Array, b: Body) -> float:
	if not sails(b, police.cars):
		return 0.0
	var skip: Array[RID] = []
	for r: Cars.Row in [(e[0] as RefCounted).row, police.cars.rows.get(b.ride)]:
		if r != null and r.car != null:
			skip.append(r.car.get_rid())
	return 0.045 if police.combat._wall((e[2] as Vector3) + Vector3.UP * 1.6, b.at() + Vector3.UP * 1.2, skip).is_empty() else 0.0


# -------------------------------------------------------------------------------------------------------------- the boat
func run(u: RefCounted, dt: float) -> void:
	var s: Dictionary = police.S
	if u.state == s.LOST:
		_launch(u)
		return
	var r: Cars.Row = u.row
	var b := r.car as Boat
	if b != null and b.fill > 0.8 or not r.npc:      # it goes down, or somebody threw them out of it
		if r.npc:
			police.cars.bail(r)
		_adrift(u)
		return
	if u.helm == null:
		u.helm = Skipper.new()
		u.helm.id = r.id
		u.helm.others = water.others
	var awake: bool = police._off(r.at) < AWAKE + (60.0 if r.pilot != null else 0.0)
	r.pilot = u.helm if awake else null
	if b != null and police.minds.weather != null:
		b.light_mode = 1 if police.minds.weather.dark else 0
	match int(u.state):
		s.BEAT: _round(u)
		s.PULL: _pull(u, dt)
		s.RESPOND, s.CHASE: _after(u, dt)
		_: police._go(u, s.RESPOND if u.case != null else s.BEAT)
	if not awake and u.state != s.LOST and u.row != null:
		_coast(u, dt)


## Nobody near: from place to place as the crow flies, without a boat to work out.
func _coast(u: RefCounted, dt: float) -> void:
	var h: Skipper = u.helm
	var r: Cars.Row = u.row
	if h.to == Vector3.INF:
		return
	var on := (h.to - r.at) * Vector3(1, 0, 1)
	h.there = on.length() < h.reach
	if h.there:
		return
	r.vel = on.normalized() * minf(h.speed, float(Models.row(r.model).boat.top) * 0.9)
	r.at += r.vel * dt
	r.at.y = Boat.rest(Models.row(r.model), r.at).y
	r.q = Quaternion(Vector3.UP, atan2(-on.x, -on.z))
	if Clock.tick_count % 15 == 0 and Game.cars.has(r.id):
		Game.cars.set_motion(r.id, r.at.x, r.at.y, r.at.z, r.vel, Cars.trip_look(r, 0.0, 0.0, false), 5.0)


## A new one leaves for its rounds, where nobody sees it come from.
func _launch(u: RefCounted) -> void:
	if u.ask > 0.0 or not u.off and u.t < u.force.wait(police.now()) or police._off_shift(u):
		return
	u.ask = 2.0
	var at := _somewhere(u, 420.0)
	if at == Vector3.INF:
		return
	u.helm = null
	police._man(u, water.boat(String(u.force.row.car), at, police.dice.randf() * TAU, int(u.force.row.color)))
	u.off = false


func _somewhere(u: RefCounted, away: float) -> Vector3:
	var b: Array = u.force.row.beats[u.beat]
	for n in 12:
		var p := Vector3(police.dice.randf_range(float(b[1]), float(b[3])), 0.0, police.dice.randf_range(float(b[2]), float(b[4])))
		if Skipper.wet(p.x, p.z) and police._off(p) > away:
			return p
	return Vector3.INF


func _adrift(u: RefCounted) -> void:
	var r: Cars.Row = u.row
	police._lose(u)
	r.pilot = null
	r.windows &= ~Cars.BEACON
	water.loose.append(r)


func _still(u: RefCounted) -> void:
	var h: Skipper = u.helm
	h.prey = null
	h.shove = false
	h.line = false
	h.stay = true


func _head(u: RefCounted, to: Vector3, speed: float, reach: float = 16.0) -> void:
	var h: Skipper = u.helm
	h.prey = null
	h.shove = false
	h.line = false
	h.stay = false
	h.to = to
	h.speed = speed
	h.reach = reach


# ----------------------------------------------------------------------------------------------------------- the rounds
func _round(u: RefCounted) -> void:
	var h: Skipper = u.helm
	if _fishes(u):
		return
	if u.ask > 0.0:
		return
	u.ask = 1.0
	if police._off_shift(u) and police._off(u.row.at) > 300.0:
		police._go_home(u)
		return
	if h.to != Vector3.INF and not h.there and not h.stay and h.prey == null and u.t < 240.0:
		return
	u.t = 0.0
	var to := Vector3.INF
	# Now and then they have a look at who is out there.
	var out: Array = police.players.bodies.values().filter(func(b: Body) -> bool: return at_sea(b.at()) and b.at().distance_to(u.row.at) < 1500.0)
	if not out.is_empty() and police.dice.randf() < 0.4:
		var b: Body = out[police.dice.randi() % out.size()]
		var a: float = police.dice.randf() * TAU
		var p: Vector3 = b.at() + Vector3(cos(a), 0, sin(a)) * police.dice.randf_range(40.0, 170.0)
		if Skipper.wet(p.x, p.z):
			to = p
	for n in 10:
		if to != Vector3.INF:
			break
		var p := _somewhere(u, 0.0)
		if p != Vector3.INF and p.distance_to(u.row.at) < 900.0 and Skipper.open_way(u.row.at, p):
			to = p
	if to != Vector3.INF:
		_head(u, to, CRUISE)


## Somebody at the helm of a boat, in sight or on the screen: is anything wrong with them?
func look(u: RefCounted, peer: int, b: Body, d: float) -> void:
	var st: Stops = police.stops
	var id := Players.id_of(peer)
	if st.spared.has(peer) or not sails(b, police.cars) or b.spot != 0 or b.way_t < 1.0 or police.now() < float(st._rest.get(id, 0.0)):
		return
	var r: Cars.Row = police.cars.rows[b.ride]
	if Models.row(r.model).shape.has("police"):
		return
	for other: RefCounted in police.units:
		if other.stop != null and other.stop.car == r.id:
			return
	var a: Dictionary = u.force.row.stops
	var dice: RandomNumberGenerator = police.dice
	var v := r.vel.length()
	st._fast[peer] = float(st._fast.get(peer, 0.0)) + 0.2 if v > float(a.speed) and r.at.x > float(a.wake) else 0.0
	var why := ""
	if float(st._fast[peer]) > 1.4:
		why = "wake"
	elif police.minds.weather != null and police.minds.weather.dark and v > 3.0 and r.look.size() > 16 and r.look[16] & 3 == 0 and d < 160.0:
		why = "lights"
	elif d < 48.0 and police.loads != null and Loads.in_the_open(r.model) and police.loads.manifest.has(r.id) and dice.randf() < float(a.curious):
		why = "cargo"
	elif d < police.READS + 10.0 and not u.force.book.on_file({}, {}, police.plate(r.id)).is_empty():
		why = "plate"
	elif d < 30.0 and Clothes.soil_of(id, Clothes.DYE) >= Clothes.SHOWS and dice.randf() < 0.25:
		why = "dye"
	elif d < 40.0 and dice.randf() < 0.06 and st._like(u.force, Senses.made_out(Minds.worn(id), 0.5)):
		why = "look"
	elif d < 40.0 and police.identity != null and police.identity.strange.has(peer) and dice.randf() < 0.12:
		why = "mask"
	elif d < 45.0 and fishing != null and fishing.over(peer) and dice.randf() < 0.12:
		why = "catch"
	elif d < 70.0 and v > 1.0 and dice.randf() < float(a.check):
		why = "check"
	if why != "":
		st.begin(u, peer, r, why)


## Over the loudhailer, to whoever is near enough.
func hail(u: RefCounted, what: String, again: float = 9.0) -> void:
	if u.row == null:
		return
	var key := "%d %s" % [u.id, what]
	if police.now() < float(_last.get(key, -1.0)):
		return
	_last[key] = police.now() + again
	said[what] = int(said.get(what, 0)) + 1
	var list: Array = police._lines.get(what + "_sea", police._lines[what])
	var text := String(list[randi() % list.size()])
	Net.calls.send(&"line", [u.id, text, 1.8 + text.length() * 0.05])


# ------------------------------------------------------------------------------------------------------------- a stop
func _pull(u: RefCounted, dt: float) -> void:
	var st: Stops = police.stops
	var s: Stops.Stop = u.stop
	var b: Body = police.players.bodies.get(s.peer) if s != null else null
	var r: Cars.Row = police.cars.rows.get(s.car) if s != null else null
	if b == null or r == null or b.health <= 0.0:
		st.over(u)
		police._go(u, police.S.BEAT)
		return
	var h: Skipper = u.helm
	h.prey = r
	h.shove = false
	h.stay = false
	var v := r.vel.length()
	h.line = v < 1.6 or s.phase != Stops.Phase.FOLLOW
	var d: float = r.at.distance_to(u.row.at)
	var gone := b.mode != Body.Mode.RIDE or b.ride != r.id
	if not at_sea(r.at):                # tied up again, or home: that is somebody else's then
		st.over(u)
		police._go(u, police.S.BEAT)
		return
	if s.phase == Stops.Phase.FOLLOW:
		s.trail = PackedVector3Array()
		s.ask += dt                    # s since it began
		if d < HAILS or s.t > 0.0:
			s.t += dt
			hail(u, "stop")
		s.still = s.still + dt if v < 1.6 else 0.0
		if s.t > GIVE and v > 4.5 or gone and s.t > 1.0 or s.ask > 60.0 and v > 4.5 or d > RADAR + 40.0:
			st._ran(u, s, b, r)
		elif s.still > 0.8 and d < REACH and h.beside:
			st._to(s, Stops.Phase.ASK)
			u.row.windows = u.row.windows & ~Cars.BEACON | 64
			st._open(u, s, r)
		return
	s.t += dt
	if gone or v > 3.2 and d > 6.0 or d > 24.0:
		st._ran(u, s, b, r)
		return
	if s.phase == Stops.Phase.ASK:
		s.win.pass_time(dt)
		st._goes_on(u, s, u.crew[0], b, r)
	elif s.t > 4.5 and not s.looks:
		s.looks = true
		s.win.loaded = st._holds(r.id) or Life.hides(r)
		s.win.searched()
	if s.phase == Stops.Phase.SEARCH and s.looks and u.stop == s:
		st._goes_on(u, s, u.crew[0], b, r)


# --------------------------------------------------------------------------------------------- what goes over the side
## Somebody throws a case into the sea. Whoever of them sees it knows what that means, and wants it.
func _dumped(l: Loads.Load, r: Cars.Row, peer: int) -> void:
	if police == null or not at_sea(r.at):
		return
	var at: Vector3 = police.loads.place(l)
	var dark: bool = police.minds.weather != null and police.minds.weather.dark
	for u: RefCounted in police.units:
		if not u.force.afloat() or u.row == null or not u.row.npc or u.row.at.distance_to(at) > float(SPLASH[1 if dark else 0]):
			continue
		var skip: Array[RID] = []
		for o: Cars.Row in [u.row, r]:
			if o.car != null:
				skip.append(o.car.get_rid())
		if not police.combat._wall(u.row.at + Vector3.UP * 2.6, r.at + Vector3.UP * 1.2, skip).is_empty():
			continue
		(_boxes.get_or_add(u, []) as Array).append(l.id)
		var deed := ""
		if Loads.rows.has(l.goods):
			deed = String(Loads.rows[l.goods].deed)
		else:
			deed = String(Loads.Bags.worst(l.rec.stacks).get("deed", ""))
		if deed == "":                 # somebody's laundry
			continue
		hail(u, "dumped", 12.0)
		var c: Book.Case = police._witness(u.force, deed, Players.id_of(peer), police.players.bodies[peer], r.at, 0, 0.8)
		if u.case == null:
			if u.stop != null:
				police.stops.over(u)
			police._assign(u, c)


## A case in the water that they know of or come across: over there, and up with it. true: that is what they do now.
func _fishes(u: RefCounted, far: float = INF) -> bool:
	if police.loads == null or u.row.car == null:
		return false
	var list: Array = _boxes.get_or_add(u, [])
	if list.is_empty() and u.ask <= 0.0:                 # nobody needs to have seen who that was
		for l: Loads.Load in police.loads.all.values():
			if _adrift_box(l) and (police.loads.place(l) as Vector3).distance_to(u.row.at) < 55.0:
				list.append(l.id)
	var best: Loads.Load = null
	var least := far
	for id: int in list.duplicate():
		var l: Loads.Load = police.loads.all.get(id)
		if l == null or int(l.rec.car) != 0:
			list.erase(id)
			continue
		if not _adrift_box(l):         # under a wave for a moment
			continue
		var d: float = (police.loads.place(l) as Vector3).distance_to(u.row.at)
		if d < least:
			least = d
			best = l
	if best == null:
		_hook.erase(u)
		return false
	var n: Array = _hook.get_or_add(u, [0.0, 0.0])
	n[0] = float(n[0]) + 1.0 / Clock.TICK_HZ
	if float(n[0]) > 60.0:             # it got away under a pier, or somewhere like that
		list.erase(best.id)
		_hook.erase(u)
		return true
	var at: Vector3 = police.loads.place(best) * Vector3(1, 0, 1)
	if least > HOOK:
		_head(u, at, clampf(sqrt(maxf(least - 4.0, 0.0) * 1.6), 1.3, float(Models.row(u.row.model).boat.top)), 3.0)
		return true
	_still(u)
	n[1] = float(n[1]) + 1.0 / Clock.TICK_HZ
	if float(n[1]) >= HOOK_FOR:
		hail(u, "fished", 20.0)
		list.erase(best.id)
		_hook.erase(u)
		police.loads.destroy(best, "seized")
	return true


func _adrift_box(l: Loads.Load) -> bool:
	return int(l.rec.car) == 0 and not Loads.hidden(l) and not police.loads._hands.values().has(l.n) and police.loads.overboard.wet(l.n) and at_sea(police.loads.place(l))


# ----------------------------------------------------------------------------------------------------------- a chase
## Whoever of a case they have in sight or on the screen: [person, body], the closest.
func _nearest(u: RefCounted) -> Array:
	var best: Array = []
	var least := RADAR + 60.0
	for id: int in u.case.suspects:
		var b: Body = police._body(id)
		if b == null or b.health <= 0.0 or police._jail.has(id) or police.now() - float(police._saw.get(id, -99.0)) > 4.0:
			continue
		var d := b.at().distance_to(u.row.at)
		if d < least:
			least = d
			best = [id, b]
	return best


func _after(u: RefCounted, dt: float) -> void:
	var c: Book.Case = u.case
	var S: Dictionary = police.S
	if c == null:
		police._go(u, S.BEAT)
		return
	var h: Skipper = u.helm
	var top := float(Models.row(u.row.model).boat.top)
	var who := _nearest(u)
	if c.level < 3 and _fishes(u, 90.0 if not who.is_empty() else INF):      # evidence first: that is a head start for somebody
		return
	if c.here < 0.0 and u.row.at.distance_to(c.last) < 80.0:
		c.here = police.now()
	if who.is_empty():
		if u.state == S.CHASE:
			police._go(u, S.RESPOND)
		if u.ask <= 0.0 or h.there:    # where they were last, and round about there
			u.ask = 12.0
			var to := _close_to(c.last)
			if u.row.at.distance_to(to) < 40.0 or h.there:
				var r: float = u.force.book.by_level("search", c.level) * 0.7
				for n in 8:
					var a: float = police.dice.randf() * TAU
					var p: Vector3 = to + Vector3(cos(a), 0, sin(a)) * police.dice.randf_range(40.0, maxf(r, 60.0))
					if Skipper.wet(p.x, p.z):
						to = p
						break
			_head(u, to, top if u.row.at.distance_to(c.last) > 120.0 else 9.0)
		return
	var id: int = who[0]
	var b: Body = who[1]
	var d := b.at().distance_to(u.row.at)
	if sails(b, police.cars) and at_sea(b.at()):
		if u.state != S.CHASE:
			police._go(u, S.CHASE)
		var r: Cars.Row = police.cars.rows[b.ride]
		h.prey = r
		h.stay = false
		h.shove = c.level >= 3 and r.vel.length() > 4.0
		h.line = r.vel.length() < 2.0
		if d < HAILS:
			hail(u, "stop" if c.level < 3 else "gun", 11.0)
		if d < REACH and r.vel.length() < 2.2 and u.row.vel.distance_to(r.vel) < 2.4:
			hail(u, "cuff", 20.0)
			for o: int in c.suspects.keys():
				var x: Body = police._body(o)
				if x != null and x.mode == Body.Mode.RIDE and x.ride == r.id and (not x.arms.armed() or not x.aiming):
					_take(u, o, x, dt)
			return
	elif at_sea(b.at()):               # in the water
		if d > HANDS - 1.0:
			_head(u, b.at() * Vector3(1, 0, 1), clampf(sqrt(maxf(d - 5.0, 0.0) * 1.6), 1.4, top), 3.0)
		else:
			_still(u)
		if d < HAILS:
			hail(u, "swim", 14.0)
		if d < HANDS:
			_take(u, id, b, dt)
			return
	else:                              # ashore, or among the docks: they wait outside with the lights on
		var to := _close_to(b.at())
		if u.row.at.distance_to(to) > 25.0:
			_head(u, to, top)
		else:
			_still(u)
	_shoot(u, id, b, d, dt)


## The closest place to there a boat can go.
func _close_to(at: Vector3) -> Vector3:
	var p := Vector3(clampf(at.x, Skipper.WEST + 20.0, Skipper.EAST - 14.0), 0.0, at.z)
	for k in 12:
		if Skipper.wet(p.x, p.z):
			return p
		p.x -= 25.0
	return Vector3(clampf(at.x, -900.0, -420.0), 0.0, at.z)


## A hand on them. It takes as long as it does on land.
func _take(u: RefCounted, id: int, b: Body, dt: float) -> void:
	if int(police._held.get(id, -1)) == police._step and police._cuff.has(id):
		return
	police._held[id] = police._step
	police._cuff[id] = float(police._cuff.get(id, 0.0)) + dt
	if float(police._cuff[id]) >= float(u.force.row.cuff):
		police._arrest(id, b, u.force)


## From a boat, at a boat. The one who isn't steering does it.
func _shoot(u: RefCounted, id: int, b: Body, d: float, dt: float) -> void:
	var armed := b.arms.armed() and (b.aiming or b.arms.raised > 0.0)
	if d > SHOOTS or u.case.level < 3 and not armed or float(police._calm.get(id, 0.0)) > 0.8 or b.mode == Body.Mode.DOWN \
			or police.now() - float(police._saw.get(id, -99.0)) > 0.5 or u.row.car == null:
		_next.erase(u)
		return
	var row: Dictionary = u.force.row
	var dice: RandomNumberGenerator = police.dice
	if not _next.has(u):
		_next[u] = [1.6, 0]            # a moment to put it down
	var n: Array = _next[u]
	n[0] = float(n[0]) - dt
	if float(n[0]) > 0.0:
		return
	if int(n[1]) <= 0:
		n[1] = dice.randi_range(int(row.burst[0]), int(row.burst[1]))
	n[1] = int(n[1]) - 1
	n[0] = 0.24 if int(n[1]) > 0 else dice.randf_range(float(row.pause[0]), float(row.pause[1]))
	var xf: Transform3D = u.row.xf()
	var to := b.at() + Vector3.UP * (0.9 if b.mode != Body.Mode.SWIM else 0.1)
	var side := signf((to - xf.origin).dot(xf.basis.x))
	var from := xf.origin + xf.basis.x * side * 1.55 + Vector3.UP * 1.55 - xf.basis.z * 0.9      # past the side of the wheelhouse
	var gun := String(row.sidearm)
	var fly := from.distance_to(to) / float(Guns.row(gun).v0)
	var skill: float = lerpf(float(row.aim[0]), float(row.aim[1]), clampf(float(u.t) / 14.0, 0.0, 1.0)) + u.row.vel.distance_to(b.velocity) * 0.12
	police.combat.fire_from(u.crew[1].id, gun, from, (to + b.velocity * fly - from).normalized(), skill)


## Somebody ran into them. Once is an accident, if it was slow.
func _felt(r: Cars.Row, dv: float, _p: Vector3) -> void:
	if police == null or dv < 2.4 or not Models.boat(r.model):
		return
	var u: RefCounted = police._unit_of(r)
	if u == null or u.helm == null or u.helm.shove:
		return
	for peer: int in police.players.bodies:
		var b: Body = police.players.bodies[peer]
		if not sails(b, police.cars) or b.spot != 0 or b.at().distance_to(r.at) > 12.0:
			continue
		var o: Cars.Row = police.cars.rows[b.ride]
		if maxf(o.fastest, o.vel.length()) > 6.0 and u.case == null and police.now() > float(_bumped.get(peer, -1.0)):
			_bumped[peer] = police.now() + 30.0
			police._assign(u, police._witness(u.force, "hit_and_run", Players.id_of(peer), b, r.at, 0, 0.8))
			return
