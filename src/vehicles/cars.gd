extends Node
## Every car in the world. The host keeps the list; whoever drives one works out its physics and tells the host where it
## went, the host tells the others, and the host itself does the ones nobody drives. No drawing, no keys: the view gives
## `read_drive` and calls act().
##
##   row        what a car is anywhere on the map: a few numbers, always there on the host
##   row.car    the simulation (src/vehicles/car/car.gd), only close to a player. On a machine that doesn't do its
##              physics it is frozen and follows Game.cars, 100 ms in the past like people
##   riders     come from the bodies (src/actors/body.gd, Mode.RIDE): being in a seat is the body's state, not the car's
##
## Works the same with nobody playing on the host's own machine.

const Replay := preload("res://src/core/replay.gd")
const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Shapes := preload("res://src/vehicles/car/hull.gd")
const Car := preload("res://src/vehicles/car/car.gd")
const Electric := preload("res://src/vehicles/car/electric.gd")
const Bike := preload("res://src/vehicles/bike/bike.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Outfall := preload("res://src/world/outfall.gd")
const Berths := preload("res://src/vehicles/boat/berths.gd")
const Boats := preload("res://src/world/boats.gd")
const Decks := preload("res://src/vehicles/boat/decks.gd")
const Sea := preload("res://src/world/sea.gd")
const Models := preload("res://src/vehicles/models.gd")
const Handling := preload("res://src/vehicles/handling.gd")
const Ids := preload("res://src/core/ids.gd")
const Cells := preload("res://src/world/cells.gd")
const Cost := preload("res://src/core/cost.gd")
const Trailer := preload("res://src/vehicles/towing/trailer.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const Bumps := preload("res://src/vehicles/bumps.gd")
const Bodywork := preload("res://src/vehicles/bodywork.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Lock := preload("res://src/vehicles/security/lock.gd")
const NEAR := 130.0                # m from a player within which a car is simulated
const KEEP := 160.0
const WIDE := 620.0                # m within which one is drawn and moved at all: `about`
const REACH := 1.5                 # m to the spot beside a door
const Gear := preload("res://src/vehicles/security/gear.gd")
const Dossier := preload("res://src/police/dossier.gd")
const LOOK := 25                   # bytes of look()
const LATE := 0.4                 # s a driver's word is carried on for
const PARKED := 0.24               # share of the curbs that have a car; a map can say `parked`
const NPC := 255                   # in place of a player's number: someone else is at the wheel
const PACKET := 53                 # bytes of what a driver sends
const PRIED := 128                 # a bit of Row.windows: the driver's door is held open by someone outside
const BEACON := 96                 # two bits of Row.windows: 32 the siren, 64 the lights on the roof
const BOOT := 16                   # and another: the trunk stands open
const SHOVE := 85.0                # m/s within one step: no crash does that, only the physics getting lost
const FASTEST := 130.0             # m/s; a driver who claims more isn't believed
const BIKES := 0.3                 # and of a bike, for every one that has a car
const Hull := preload("res://src/vehicles/hull.gd")
const EJECT := 14.0                # m/s lost at once, head on, that no steering wheel holds anyone back from
const BELT := 31.0                 # and that no belt does
const CLICK := 4.0                 # s after sitting down until it is on. Leaning out with a gun takes it off
const CAREFUL := 86                # of a hundred of the city's drivers wear one
const OFF := 9.0                    # m/s more than the bike had that somebody who comes off it can have
const PATCHED := 0.02              # of what a boat holds, a second: how fast the harbor pumps out and tanks up one that lies at a dock
const OFTEN := 3                   # ticks between shares

enum F { LOW = 1, HIGH = 2, LEFT = 4, RIGHT = 8, BRAKE = 16, REVERSE = 32, HORN = 64, RUNNING = 128 }

signal appeared(row: Row)
signal vanished(row: Row)
signal hit(row: Row, dv: float, at: Vector3)               # a car ran into something; at: world
signal hurt(row: Row)                                      # host: something ran into a car that was on rails
signal tugged(row: Row)                                    # host: someone has the driver's door open and the driver by the collar
signal dragged(row: Row, by: int)                          # host: and out they come
signal came_off(row: Row, who: int, vel: Vector3, why: String)      # host: a person came off a bike; who: a player's number, 0: whoever the city had on it
signal ran_over(person: int, push: Vector3, by: int)       # host
signal parked(row: Row)                                    # host: a new one stands at a curb, somebody's
signal touched(row: Row, what: String, by: Body)           # host: tried, slim, stuck, open, smash, start, immobilizer

class Row:
	var id := 0
	var model := ""
	var color := 0
	var at := Vector3.ZERO         # world
	var q := Quaternion()
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var car: Car = null
	var kept: Dictionary = {}      # Car.state() from when it was last simulated
	var wild := 0                  # times in a row it was faster than any car is: see _tame()
	var riders: Dictionary = {}    # seat -> player
	var far := false               # host: its driver sits at another machine, which does the physics
	var shape: Dents = null        # its dents, or null: as new
	var look := PackedByteArray()  # the last one, ours or theirs
	var signals := 0               # F.LEFT, F.RIGHT or both
	var horn := false
	var windows := 0               # a bit per seat: down
	var pilot: Object = null       # host: not a player: something with drive(car, dt)
	var trip: RefCounted = null    # host: it is traffic and goes where this says (src/traffic/town.gd)
	var npc := false               # someone who isn't a player sits at the wheel
	var mate := false              # and someone who isn't a player beside them
	var keep := false              # somebody works with it: town.gd doesn't clear it away
	var honk := 0.0                # s they still lean on the horn
	var moved := 0.0               # s since `at` was true, for cars nothing works out every step
	var tilt := 0.0                # rad a bike on rails leans
	var bumped: Dictionary = {}    # person -> s until this car can hit them again
	var fresh := 0.0               # s since the driver's machine last said something
	var spoke := 0                 # tick
	var doubted := 0               # host: words in a row nobody believed
	var fastest := 0.0             # m/s, lately
	var loose := 0.0               # s it still has its weight here though it is someone else's: src/vehicles/bumps.gd
	var struck := 9.0              # s since it touched one of ours while it did
	var used := -1.0               # host: game time a player was last in it, -1: never
	var sec := 0                   # its lock and so on: src/vehicles/security/lock.gd
	var owner := -1                # host: whose, a slot in src/pop/folk.gd
	var whose := false             # host: from a curb, and nobody has said yet whose it is
	var theft: Dictionary = {}     # host: trackers, who reported it, whose it is now: src/vehicles/security/theft.gd
	var facts: Dictionary = {}     # what everybody may know of that: {app, jam (Clock.play_s), found: [[hide, pulls left], ...]}
	var life: Dictionary = {}      # tint, plate, dirt, what is in the glovebox: src/vehicles/life/life.gd. Guests: what can be seen of it
	var close := 0.0               # 0 shown a moment in the past .. 1 where it is now
	var tows := 0                  # the car or trailer behind it, on a ball or a strap: src/vehicles/towing/towing.gd
	var decked := 0                # and the one that stands on it
	var ramp := false              # its ramps are down: something is on its way up or off it
	var pulled: RefCounted = null  # Towing.Link: what it hangs on itself, or null
	var firm := 1.0                # how tightly it follows; 0 just after it was loose

	func xf() -> Transform3D:
		return Transform3D(Basis(q), at)

var world: Origin
var _level: Array[Row] = []        # put down flat, waiting for the ground under them
var players: Players
var rows: Dictionary = {}          # id -> Row
var boats: Dictionary = {}         # every boat there is, wherever: a few, for whoever would have to look for them among all the cars
var about: Dictionary = {}         # those of them that matter here and now: within WIDE of a player, or on their way
var read_drive := Callable()       # (Car) -> what the local driver does, see Handling.drive
var handling := Handling.new()
var near_: Array = []              # rows with a car
var refused := 0                   # host: packets nobody believed
var bumps := Bumps.new()
var bodywork := Bodywork.new()
var towing := Towing.new()
var decks := Decks.new()               # cars on boats
var flood: RefCounted = load("res://src/vehicles/flood.gd").new()      # in the water
var shares := 0                    # host: courses given out for cars driven elsewhere, for tests
var _all: Array = []                # rows still to be looked at in this round of _near()
var _step := 0
var weather: Node = null           # src/world/weather.gd, for the lights
var _lit := 0                      # the car whose lights came on by themselves
var _railed: Array[Row] = []        # those of `about` that go along rails
var _bag: Array = []               # what stands at curbs, by how often
var _mine := 0                     # the car we drive


func setup(p_world: Origin, p_players: Players) -> void:
	world = p_world
	players = p_players


func _ready() -> void:
	process_physics_priority = -8      # after the bodies, before the cars
	Models.prepare()
	Net.quick.on(&"drive", _driven, true)
	Net.calls.on(&"car_state", _state_came, true)
	Net.calls.on(&"car_back", _put_back)
	Net.calls.on(&"came_off", _claims_off, true)
	Net.calls.on(&"boat_hole", func(_from: int, id: int) -> void: holed(id))
	bumps.setup(self)
	bodywork.setup(self)
	towing.setup(self)
	decks.cars = self
	players.entered.connect(func(peer: int) -> void: (players.bodies[peer] as Body).rides = self)
	for b: Body in players.bodies.values():
		b.rides = self
	if Net.is_host():
		_open()
	else:
		Game.cars.appeared.connect(_came)
		Game.cars.vanished.connect(_went)
		for id: int in Game.cars.ids():
			_came(id)
	Clock.tick.connect(_share)


func _exit_tree() -> void:
	Hull.here = []
	Net.quick.off(&"drive")
	Net.calls.off(&"car_state")
	Net.calls.off(&"car_back")
	Net.calls.off(&"came_off")
	Net.calls.off(&"boat_hole")
	bumps.close()
	bodywork.close()
	if Net.is_host():
		for id: int in rows:
			_keep(rows[id])
			(rows[id] as Row).pilot = null
			Game.cars.drop(id)
	towing.close()


# ------------------------------------------------------------------------------------------------------------ the list
## What the save has, or a first set along the curbs.
func _open() -> void:
	var st := Game.state
	var have: Array = st.entities.of_kind(Ids.Kind.CAR)
	var tied: Dictionary = {}
	for id: int in have:
		var s: Dictionary = st.entities.section(id, &"car")
		if not Models.rows.has(String(s.get("model", ""))):
			continue
		var r := Row.new()
		r.id = id
		r.model = s.model
		r.color = int(s.color)
		r.at = Vector3(float(s.x), float(s.y), float(s.z))
		r.q = s.q
		r.kept = s.get("state", {})
		r.used = float(s.get("used", -1.0))
		r.sec = int(s.get("sec", 0)) & ~Lock.ALARM
		r.owner = int(s.get("owner", -1))
		r.whose = bool(s.get("whose", false))
		r.theft = s.get("theft", {})
		r.life = s.get("life", {})
		if r.theft.has("vin"):
			Dossier.other[id] = int(r.theft.vin)
		if not r.kept.is_empty():      # nobody is in it any more
			r.kept.running = false
			r.kept.rpm = 0.0
		if s.get("dents") is PackedByteArray and not (s.dents as PackedByteArray).is_empty():
			r.shape = Dents.new(r.model)
			if not r.shape.restore(s.dents):
				r.shape = null
		if s.get("tow") is Array and not (s.tow as Array).is_empty():
			tied[id] = s.tow
		_add(r)
	towing.open(tied)
	if have.is_empty() or bool(st.props.get("park", false)):
		st.props.erase("park")
		_park()
	if not bool(st.props.get("bikes", false)):
		st.props["bikes"] = true
		_park_bikes()
	if not bool(st.props.get("trailers", false)):
		st.props["trailers"] = true
		_park_trailers()
	if not bool(st.props.get("boats", false)):
		st.props["boats"] = true
		_moor_boats()
	if not bool(st.props.get("landings_" + Game.map, false)):
		st.props["landings_" + Game.map] = true
		_beach_boats()
	if not bool(st.props.get("slips", false)):
		st.props["slips"] = true
		_leave_slips()


func _park() -> void:
	var rng := Game.state.rng.stream("cars")
	var taken := rows.values()         # the ones that came along from a smaller town
	for p: Dictionary in players.spots.data.get("parking", []):
		if rng.randf() < float(p.get("often", players.spots.data.get("parked", PARKED))) and not taken.any(func(r: Row) -> bool: return Vector2(r.at.x - float(p.x), r.at.z - float(p.z)).length_squared() < 49.0):
			park_at(p, rng)


## Host: some car at that curb.
func park_at(p: Dictionary, rng: RandomNumberGenerator) -> void:
	if _bag.is_empty():
		for id: String in Models.ids():
			for n in int(Models.row(id).parked):
				_bag.append(id)
	var id: String = _bag[rng.randi() % _bag.size()]
	var side := 1.0 if absf(float(p.yaw)) < 1.0 else -1.0
	var x := float(p.x) + side * (1.0 - float(Models.row(id).shape.width) * 0.5 + rng.randf_range(-0.12, 0.05))
	var r := add(id, rng.randi() % 16, Vector3(x, float(p.y), float(p.z) + rng.randf_range(-0.4, 0.4)), float(p.yaw) + rng.randf_range(-0.02, 0.02))
	r.whose = true
	_keep(r)
	parked.emit(r)


## Between the cars, and up on the sidewalk what is pedaled. A world from before there were any gets them too.
func _park_bikes() -> void:
	var rng := Game.state.rng.stream("bikes")
	var bag: Array = []
	for id: String in Models.bikes():
		for n in int(Models.row(id).parked):
			bag.append(id)
	var share := float(players.spots.data.get("parked", PARKED)) * BIKES
	var taken := PackedVector2Array()
	for r: Row in rows.values():
		taken.append(Vector2(r.at.x, r.at.z))
	for p: Dictionary in players.spots.data.get("parking", []):
		if rng.randf() >= share:
			continue
		var id: String = bag[rng.randi() % bag.size()]
		var walk := Models.pedal(id)
		if walk and absf(sin(float(p.yaw))) > 0.5:       # the ferry's deck: there is no sidewalk beside those
			continue
		var here := Vector2(float(p.x), float(p.z))
		var full := false
		for t in taken:
			full = full or t.distance_squared_to(here) < 36.0
		if full and not walk:
			continue
		var side := 1.0 if absf(float(p.yaw)) < 1.0 else -1.0
		var at := Vector3(here.x + side * (1.75 if walk else 0.45), float(p.y) + (0.16 if walk else 0.0), here.y + rng.randf_range(-1.5, 1.5))
		var r := add(id, rng.randi() % 16, at, float(p.yaw) + rng.randf_range(-0.15, 0.15))
		r.whose = true
		_keep(r)
		parked.emit(r)


## Trailers somebody left at a curb, with what pulls them long gone. A world from before there were any gets them too.
func _park_trailers() -> void:
	var rng := Game.state.rng.stream("trailers")
	var spots: Array = players.spots.data.get("parking", []).duplicate()
	var taken := PackedVector2Array()
	for r: Row in rows.values():
		taken.append(Vector2(r.at.x, r.at.z))
	for id: String in Models.trailers():
		for n in mini(int(Models.row(id).trailer.stands), ceili(spots.size() / 60.0)):
			for k in 12:
				if spots.is_empty():
					return
				var p: Dictionary = spots.pop_at(rng.randi() % spots.size())
				var here := Vector2(float(p.x), float(p.z))
				var full := false
				for t in taken:
					full = full or t.distance_squared_to(here) < 64.0
				if full:
					continue
				taken.append(here)
				var side := 1.0 if absf(float(p.yaw)) < 1.0 else -1.0
				add(id, rng.randi() % 16, Vector3(here.x + side * (1.0 - float(Models.row(id).shape.width) * 0.5), float(p.y), here.y), float(p.yaw))
				break


## Boats at the floating docks. A world from before there were any gets them too.
func _moor_boats() -> void:
	var lie: Array = rows.values().filter(func(r: Row) -> bool: return Models.boat(r.model))      # never two in one berth
	var free := Berths.all(players.spots.data.get("docks", [])).filter(func(b: Dictionary) -> bool: return not lie.any(func(r: Row) -> bool: return Vector2(r.at.x - float(b.x), r.at.z - float(b.z)).length() < 7.0))
	var rng := Game.state.rng.stream("boats")
	var ids := Array(Models.boats())
	ids.sort_custom(func(a: String, b: String) -> bool: return Berths.big(a) and not Berths.big(b))      # what doesn't fit just anywhere goes first
	for id: String in ids:
		for n in int(Models.row(id).boat.stands) - lie.filter(func(r: Row) -> bool: return r.model == id).size():
			var fits := free.filter(func(b: Dictionary) -> bool: return Berths.fits(id, b))
			if not fits.is_empty():
				var b: Dictionary = fits[rng.randi() % fits.size()]
				free.erase(b)
				moor(id, b, rng)


## Host: what lies run up on a shore, by the name of the map: data/water/landings.json. A world from before there were any gets them too.
func _beach_boats() -> void:
	var rng := Game.state.rng.stream("boats")
	for p: Dictionary in Decks.landings(Game.map):
		var r := add(p.boat, rng.randi() % 16, Vector3(float(p.at[0]), Sea.level - float(Models.row(p.boat).shape.ride), float(p.at[1])), deg_to_rad(float(p.yaw)))
		r.sec = Lock.COLD | Lock.TRIED | rng.randi_range(0, 1)
		_keep(r)


## Beside every ramp two trailers for boats, a short one with a boat on it and a long one. Somebody's afternoon.
func _leave_slips() -> void:
	var rng := Game.state.rng.stream("boats")
	for p: Dictionary in players.spots.data.get("ramps", []).filter(func(r: Dictionary) -> bool: return float(r.x) < 0.0):
		var y := float(p.high)
		var a := add("slipway", rng.randi() % 16, Vector3(-223.8, y, float(p.z) + 12.0), 0.0)
		add("longslip", rng.randi() % 16, Vector3(-228.6, y, float(p.z) + 14.5), 0.0)
		var b := add("mudhen", rng.randi() % 16, a.at, 0.0)
		b.sec = Lock.COLD | Lock.TRIED
		var l := Towing.Link.new()
		l.what = b.id
		towing.seat_on(l, a, b)
		towing.link(l)


## Host: a boat in that berth. A motor wants a key, or wires; oars are oars.
func moor(id: String, berth: Dictionary, rng: RandomNumberGenerator) -> Row:
	var lies := Berths.lay(berth, Models.row(id).shape)
	var r := add(id, rng.randi() % 16, (lies[0] as Vector3) + Vector3.UP * (Sea.level - float(Models.row(id).shape.ride)), lies[1])
	if not Models.pedal(id):
		r.sec = Lock.COLD | Lock.TRIED | rng.randi_range(0, 1)
	_keep(r)
	return r


## Host: a new car standing on the road at `at`.
func add(model: String, color: int, at: Vector3, yaw: float) -> Row:
	var r := Row.new()
	r.id = Game.state.ids.mint(Ids.Kind.CAR)
	r.model = model
	r.color = color % (Models.row(model).colors as Array).size()
	r.at = at + Vector3.UP * float(Models.row(model).shape.ride)
	r.q = Quaternion(Vector3.UP, yaw) * (Quaternion(Vector3.FORWARD, Bike.STAND) if Models.bike(model) else Quaternion.IDENTITY)
	Game.state.entities.add(r.id, Cells.at(at.x, at.z))
	_add(r)
	_keep(r)
	return r


## Host: a car that is only passing through. Not in the save.
func take_in(r: Row) -> void:
	r.look = trip_look(r, 0.0, 0.0, false)
	rows[r.id] = r
	about[r.id] = r
	_floats(r)
	Game.cars.set_motion(r.id, r.at.x, r.at.y, r.at.z, r.vel, r.look, 5.0)


## Host: the same for what nobody drives, on or behind one of those: src/traffic/hauls.gd.
func bring(r: Row) -> void:
	_add(r)


## Host: a player drives it now, so what was only passing through goes into the save, with all it pulls and carries.
func adopt(r: Row) -> void:
	for n in Towing.MOST * 2:
		if r == null or Game.state == null or r.trip != null:
			return
		if not Game.state.entities.has(r.id):
			Game.state.entities.add(r.id, Cells.at(r.at.x, r.at.z))
			_keep(r)
		if r.decked != 0 and rows.has(r.decked):
			adopt(rows[r.decked])
		r = rows.get(r.tows)


func _floats(r: Row) -> void:
	if Models.boat(r.model):
		boats[r.id] = r


func _add(r: Row) -> void:
	rows[r.id] = r
	about[r.id] = r
	_floats(r)
	r.look = look(r)
	if Net.is_host():
		Game.cars.set_motion(r.id, r.at.x, r.at.y, r.at.z, Vector3.ZERO, r.look, 6.0)


## Host: a driver of the city's who won't stay in there: out they get.
func bail(r: Row) -> void:
	if not r.npc:
		return
	if r.trip != null:
		tugged.emit(r)
	r.npc = false
	r.mate = false
	r.pilot = null
	if r.car is Bike:
		(r.car as Bike).downed = true
		(r.car as Bike).driven = false
	dragged.emit(r, 0)


## Host: burnt out. It stays a wreck.
func burn(r: Row) -> void:
	if r.trip != null:
		tugged.emit(r)
	r.color = Models.BURNT
	r.theft["burnt"] = true
	r.sec = r.sec & ~(Lock.LOCKED | Lock.ALARM | Lock.VISOR | Lock.HOT) | Lock.COLD
	r.windows = 0
	if r.car != null:
		r.car.damage_engine()
	r.look = look(r)
	_keep(r)


## Host: gone for good.
func remove(id: int) -> void:
	var r: Row = rows.get(id)
	if r == null:
		return
	_drop_car(r)
	r.pilot = null                 # it knows its car too: neither would ever be let go
	r.trip = null
	rows.erase(id)
	about.erase(id)
	boats.erase(id)
	bodywork.forget(id)
	Game.cars.drop(id)
	Game.state.entities.remove(id)


## Into the save's hands.
func _keep(r: Row) -> void:
	if r.trip != null:
		return
	if r.car != null and not r.far:
		r.kept = r.car.state()
	if Game.state == null or not Game.state.entities.has(r.id):
		return
	var s := Game.state.entities.section(r.id, &"car")
	s.merge({"model": r.model, "color": r.color, "x": r.at.x, "y": r.at.y, "z": r.at.z, "q": r.q, "used": r.used, "sec": r.sec, "owner": r.owner, "whose": r.whose, "theft": r.theft, "life": r.life, "state": r.kept, "tow": towing.save_of(r.id), "dents": r.shape.bytes() if r.shape != null else PackedByteArray()}, true)
	Game.state.entities.move(r.id, Cells.at(r.at.x, r.at.z))


# ----------------------------------------------------------------------------------------------------- what others see
## [model, color, turn x3, spin x3, steer, rpm, gear, lever, pedals, flags, windows, riders x4, blows]
static func look(r: Row) -> PackedByteArray:
	var x := PackedByteArray()
	x.resize(LOOK)
	x[0] = Models.number(r.model)
	x[1] = r.color
	_set_turn(x, r.q)
	for i in 3:
		x.encode_s8(8 + i, clampi(roundi(r.spin[i] * 20.0), -127, 127))
	var c := r.car
	if c != null:
		x.encode_s8(11, roundi(clampf(c.steer_input, -1.0, 1.0) * 100.0))
		x[12] = clampi(roundi(c.rpm() / 40.0), 0, 255)
		x.encode_s8(13, c.gear_now())
		x[14] = c.selector
		x[15] = roundi(clampf(c.throttle_input, 0.0, 1.0) * 15.0) | roundi(clampf(c.brake_input, 0.0, 1.0) * 15.0) << 4
		x[16] = c.light_mode | r.signals | (F.BRAKE if c.brake_input > 0.03 and c.driven else 0) | (F.REVERSE if c.gear_now() < 0 and c.driven else 0) | (F.HORN if r.horn or r.honk > 0.0 else 0) | (F.RUNNING if c.drivetrain.running else 0)
	x[17] = r.windows
	for s: int in r.riders:
		if s < 4:
			x[18 + s] = int(r.riders[s])
	if r.npc and x[18] == 0:
		x[18] = NPC
	if r.mate and x[19] == 0:
		x[19] = NPC
	x[22] = r.shape.number if r.shape != null else 0
	if c is Boat:                      # it never has dents: how much water is in it
		x[22] = roundi((c as Boat).fill * 255.0)
	x.encode_u16(23, r.sec)
	return x


## The same for a car on rails: what its engine and lights would do. a: m/s2, bend: 1/m.
static func trip_look(r: Row, a: float, bend: float, night: bool) -> PackedByteArray:
	var x := PackedByteArray()
	x.resize(LOOK)
	x[0] = Models.number(r.model)
	x[1] = r.color
	_set_turn(x, r.q)
	for i in 3:
		x.encode_s8(8 + i, clampi(roundi(r.spin[i] * 20.0), -127, 127))
	var v := r.vel.length()
	x.encode_s8(11, clampi(roundi(-atan(bend * 2.6) / 0.6 * 100.0), -100, 100))
	if Models.bike(r.model):
		x.encode_s8(11, 0)
	var gear := clampi(1 + int(v / 6.5), 1, 5)
	x[12] = roundi((850.0 + maxf(v - (gear - 1) * 4.6, 0.0) * 210.0 + (300.0 if a > 0.5 else 0.0)) / 40.0)
	x.encode_s8(13, gear)
	x[14] = Car.Sel.DRIVE
	x[15] = (6 if a > 0.3 else (2 if v > 1.0 else 0)) | (8 << 4 if a < -0.6 else 0)
	x[16] = (1 if night else 0) | r.signals | (F.BRAKE if a < -0.6 or v < 0.1 else 0) | (F.HORN if r.honk > 0.0 else 0) | F.RUNNING
	x[17] = r.windows
	x[18] = NPC
	x[19] = NPC if r.mate else 0
	for s: int in r.riders:            # along for the ride: src/traffic/fares.gd
		if s > 0 and s < 4:
			x[18 + s] = int(r.riders[s])
	x[22] = r.shape.number if r.shape != null else 0
	return x


func _read(r: Row, x: PackedByteArray) -> void:
	r.look = x
	r.model = Models.id_of(x[0])
	r.color = x[1]
	r.q = _turned(x)
	r.spin = Vector3(x.decode_s8(8), x.decode_s8(9), x.decode_s8(10)) / 20.0
	r.windows = x[17]
	r.sec = x.decode_u16(23)


static func _set_turn(x: PackedByteArray, to: Quaternion) -> void:
	var q := to if to.w >= 0.0 else -to
	for i in 3:
		x.encode_s16(2 + i * 2, roundi(clampf([q.x, q.y, q.z][i], -1.0, 1.0) * 32767.0))


static func _turned(x: PackedByteArray) -> Quaternion:
	var v := Vector3(x.decode_s16(2), x.decode_s16(4), x.decode_s16(6)) / 32767.0
	return Quaternion(v.x, v.y, v.z, sqrt(maxf(1.0 - v.length_squared(), 0.0))).normalized()


func _came(id: int) -> void:
	var x := Game.cars.extra(id)
	if rows.has(id) or x.size() != LOOK:
		return
	var r := Row.new()
	r.id = id
	_read(r, x)
	var p := Game.cars.position(id, Clock.tick_count)
	r.at = Vector3(p[0], p[1], p[2])
	_riders_of(r)
	rows[id] = r
	about[id] = r
	_floats(r)


func _went(id: int) -> void:
	if rows.has(id):
		_drop_car(rows[id])
		rows.erase(id)
		about.erase(id)
		boats.erase(id)
		bodywork.forget(id)


func _riders_of(r: Row) -> void:
	r.riders.clear()
	r.npc = r.look[18] == NPC
	r.mate = r.look[19] == NPC
	for s in 4:
		if r.look[18 + s] != 0 and r.look[18 + s] != NPC:
			r.riders[s] = r.look[18 + s]


# ----------------------------------------------------------------------------------------------------------- every step
func _physics_process(dt: float) -> void:
	var t0 := Cost.begin()
	_step += 1
	if Net.is_host():
		_seats()
	var me := players.mine()
	var drives := me.ride if me != null and me.mode == Body.Mode.RIDE and me.spot == 0 and me.way_t >= 1.0 and not me.way_high and rows.has(me.ride) else 0
	if drives != _mine:
		_change(drives)
	_near(dt)
	Hull.here = near_
	bumps.step(dt)
	bodywork.step(dt)
	for r: Row in near_:
		if Towing.rides(r):
			continue                   # it goes where the truck goes
		_run(r, dt)
		if (r.id + _step) % 12 == 0 and r.car != null and not r.car.freeze:
			r.car.draft = _wake(r)
		r.fastest = maxf(r.vel.length(), r.fastest - dt * 12.0)
		if r.car is Boat:
			_wet(r)
		elif r.at.y < 7.0:
			flood.call(&"step", r, world.offset_x, world.offset_z, dt, players.bodies)
	decks.step(dt)
	towing.step(dt)
	if _mine != 0:
		_drive(dt)
	if Net.is_host():
		_people(dt)
	Cost.end(&"cars", t0)


## Host: who sits where, from the bodies.
func _seats() -> void:
	for r: Row in near_:
		r.riders.clear()
	var pulled: Dictionary = {}
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		if b.mode != Body.Mode.RIDE or not rows.has(b.ride):
			continue
		var r: Row = rows[b.ride]
		if b.way_t < 0.0:
			pulled[r.id] = true
			if r.windows & PRIED == 0:
				r.windows |= PRIED
				tugged.emit(r)
			continue
		if r.npc and not fare(r, b.spot):      # out with them
			r.npc = false
			r.mate = false
			r.pilot = null
			dragged.emit(r, peer)
		r.riders[b.spot] = peer
	for r: Row in near_:
		if r.windows & PRIED and not pulled.has(r.id):
			r.windows &= ~PRIED
	for r: Row in near_:
		if r.far and towing.driver(r) in [0, Net.my_peer()]:
			r.far = false              # they got out: ours again, from where they left it
			if r.id != _mine:
				r.car.driven = false


## We take the wheel of one car, or let go of it.
func _change(id: int) -> void:
	if _mine != 0 and rows.has(_mine):
		var r: Row = rows[_mine]
		r.horn = false
		if r.car != null:
			r.car.park()
			if not Net.is_host():
				Net.calls.send(&"car_state", [r.id, r.car.state()])
	_mine = id
	if id == 0:
		return
	var r: Row = rows[id]
	handling = Handling.new()
	if r.car == null:
		_make(r)
	r.car.driven = true
	r.car.wake()
	settings()
	r.car.drivetrain.crank()


## How the car we drive behaves, from the player's settings.
func settings() -> void:
	var r := mine()
	if r != null and r.car != null:
		var sim := String(Settings.value("driving/handling")) == "sim"
		towing.help_back = bool(Settings.value("driving/trailer"))
		Handling.apply(r.car, "sim" if sim else "arcade", bool(Settings.value("driving/auto_clutch")), bool(Models.row(r.model).abs))


## The car we drive, or null.
func mine() -> Row:
	return rows.get(_mine)


## The car somebody is in, or null.
func of(peer: int) -> Row:
	if peer == Net.my_peer():
		var me := players.mine()
		return rows.get(me.ride) if me != null and me.mode == Body.Mode.RIDE else null
	for r: Row in near_:
		if r.riders.values().has(peer):
			return r
	return null


## Cars come to life close to a player, one a step and the closest first, and go back to being a few numbers.
func _near(dt: float) -> void:
	var eyes := PackedVector3Array()
	for b: Body in players.bodies.values():
		eyes.append(b.at())
	var wanted := false
	var host := Net.is_host()
	for n in ceili(rows.size() / 20.0):
		if _all.is_empty():
			_all = rows.values()
		var r: Row = _all.pop_back()
		if not rows.has(r.id):
			continue
		var d := _off(r, eyes)
		if d < WIDE:
			about[r.id] = r
		elif d > WIDE + 40.0 and r.car == null and r.trip == null and r.pilot == null and host:
			about.erase(r.id)          # parked somewhere else in town
		if r.car == null and (d < NEAR or r.pilot != null):
			wanted = true
		elif r.car != null and d > KEEP and r.pilot == null and r.id != _mine:
			_drop_car(r)
		elif r.car != null and host:
			_keep(r)
	if wanted:
		_make_closest(eyes)
	if not _level.is_empty():
		var r: Row = _level.pop_front()
		if r.car != null and not _lie(r):
			_level.append(r)
	for r: Row in near_:
		r.fresh += dt
	_drift(dt)


func _make_closest(eyes: PackedVector3Array) -> void:
	var best: Row = null
	var least := INF
	for r: Row in about.values():
		if r.car != null:
			continue
		var d := 0.0 if r.pilot != null else _off(r, eyes)
		if d < least:
			least = d
			best = r
	_make(best)


func _off(r: Row, eyes: PackedVector3Array) -> float:
	var d := INF
	for e in eyes:
		d = minf(d, Vector2(e.x - r.at.x, e.z - r.at.z).length())
	return d


## Cars too far off to be more than a few numbers still go on. On the host src/traffic/town.gd sees to it.
func _drift(dt: float) -> void:
	if Net.is_host():
		if _step % 6 == 0:             # there are a thousand more that are parked
			_railed.clear()
			for r: Row in about.values():
				if r.trip != null:
					_railed.append(r)
		for r in _railed:
			if r.trip != null:
				r.moved += dt
		return
	var n := 0
	var tick := players.view_tick()
	for r: Row in about.values():
		if r.trip != null:
			r.moved += dt
		elif r.car == null:
			n += 1
			r.moved += dt
			if (n + _step) % 4 != 0 or not Game.cars.has(r.id):
				continue
			var x := Game.cars.extra(r.id)
			if x.size() == LOOK and x != r.look:
				_read(r, x)
				_riders_of(r)
			var p := Game.cars.position(r.id, tick)
			r.at = Vector3(p[0], p[1], p[2])
			r.vel = Game.cars.velocity(r.id)
			r.moved = 0.0


## Host: whoever was put down flat stands as the ground does, before anyone sees a wheel in it and another in the air.
## One that has ever driven or settled is never this level. False: ask again later.
func _lie(r: Row) -> bool:
	if not Net.is_host() or r.npc or r.pilot != null or r.trip != null or Models.bare(r.model) or absf(r.q.x) + absf(r.q.z) > 1e-6:
		return true
	var s: Dictionary = Models.row(r.model).shape
	var b := Basis(r.q)
	var at := world.from_world(r.at.x, r.at.y, r.at.z)
	var low := at.y - float(s.ride)
	var space := world.get_world_3d().direct_space_state
	var g := PackedVector3Array()
	for k: Vector3 in [Vector3(0, 0, -1.3), Vector3(0, 0, 1.3), Vector3(-0.3, 0, 0), Vector3(0.3, 0, 0)]:
		var p := at + b * Vector3(k.x * float(s.width), 0, k.z)
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, low + 0.9, p.z), Vector3(p.x, low - 0.9, p.z), 1))
		if h.is_empty():
			return false               # the street isn't there yet
		if not h.collider is StaticBody3D:
			return true
		g.append(h.position)
	var up := (g[1] - g[0]).cross(g[3] - g[2]).normalized()
	if up.y < 0.95 or up.y > 0.999999 and absf((g[0].y + g[1].y) * 0.5 - low) < 0.01:
		return true
	r.q = (Quaternion(Vector3.UP, up) * r.q).normalized()
	at.y = (g[0].y + g[1].y) * 0.5
	at += up * float(s.ride)
	r.at.y = at.y                      # the floating origin does not move up and down
	if r.car != null:
		r.car.put(Transform3D(Basis(r.q), at))
		r.car.asleep = true
	_keep(r)
	return true


func _make(r: Row) -> void:
	if not _lie(r):
		_level.append(r)
	var c: Car
	if Models.bike(r.model):
		var b := Bike.new()
		b.setup_row(Models.row(r.model), Ids.number_of(r.id))
		b.threw.connect(func(why: String, vel: Vector3) -> void: _threw(r, why, vel))
		c = b
	elif Models.boat(r.model):
		var b := Boat.new()
		b.setup_row(Models.row(r.model), Ids.number_of(r.id))
		b.threw.connect(func(why: String, vel: Vector3) -> void: _threw(r, why, vel))
		b.offset = Vector3(world.offset_x, 0.0, world.offset_z)
		c = b
	elif Models.trailer(r.model):
		var t := Trailer.new()
		t.setup_row(Models.row(r.model), Ids.number_of(r.id))
		c = t
	elif Models.row(r.model).has("electric"):
		var e := Electric.new()
		e.setup_row(Models.row(r.model), Models.spec(r.model), Ids.number_of(r.id))
		c = e
	else:
		c = Car.new()
		c.setup(Models.spec(r.model), Ids.number_of(r.id))
	if not Models.bare(r.model):
		c.fit_box(r.model)
	c.name = "Car%d" % Ids.number_of(r.id)
	c.manual_mode = bool(Models.row(r.model).get("manual_mode", false))
	c.set_meta(&"material", "sheet_metal")
	c.set_meta(&"car", r.id)
	Handling.plain(c, bool(Models.row(r.model).abs))
	c.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	c.freeze = true
	world.add_child(c)
	c.set_physics_process(false)
	c.put(Transform3D(Basis(r.q), world.from_world(r.at.x, r.at.y, r.at.z)))
	if not r.kept.is_empty():
		c.restore(r.kept)
	elif not r.npc:
		c.engine_off()                 # parked; one that idles never goes to sleep
		c.park()
	c.asleep = true
	c.impact.connect(func(dv: float, l: Vector3) -> void:
		hit.emit(r, dv, r.at + Basis(r.q) * (l.normalized() * -1.5))
		bodywork.felt(r, l))
	r.car = c
	bodywork.fit(r)
	near_.append(r)
	appeared.emit(r)


func _drop_car(r: Row) -> void:
	if r.car == null:
		return
	_keep(r)
	vanished.emit(r)
	near_.erase(r)
	r.car.queue_free()
	r.car = null


## The numbers of a car came apart (nobody knows yet how; seen twice in hours of racing). Everything that looks at it would catch
## that, people and other machines too: it gets a new body where it last was, as whole as when it was last written down.
func _apart(r: Row, c: Car) -> void:
	if r.car != c or not rows.has(r.id):
		return
	push_warning("%s came apart at %s, %.0f m/s" % [r.model, r.at, r.vel.length()])
	vanished.emit(r)
	near_.erase(r)
	c.queue_free()
	r.car = null
	r.vel = Vector3.ZERO
	r.spin = Vector3.ZERO              # and _near() makes it a new one, once whoever draws it has let go of this


## Two shapes deep in each other can push a car to thousands of m/s within one step, and the step after that its numbers are gone.
## It is put back to where it was a moment ago, still moving as it did, so that nobody sees a thing. Again and again: a new body.
func _tame(r: Row, c: Car) -> void:
	r.wild += 1
	if r.wild > 4:
		r.wild = 0
		_apart.call_deferred(r, c)
		return
	var at := world.from_world(r.at.x, r.at.y, r.at.z)
	c.carry_on(Transform3D(Basis(r.q), at + Vector3.UP * 0.05 * r.wild), r.vel, r.spin.limit_length(4.0))


## Is its physics ours to do?
func ours(r: Row) -> bool:
	if r == null:                      # driven or towed off since
		return false
	if Towing.sails(r):
		return false
	if r.pulled != null and r.id != _mine:
		if r.pulled.kind == Towing.DECK or r.pulled.kind == Towing.RAIL:
			return false
		var h: Row = towing.head(r)    # whoever drives the one in front has all of it
		if h != r:
			return h.id == _mine or Net.is_host() and not r.far and r.trip == null and h.trip == null
	return r.id == _mine or (Net.is_host() and not r.far and r.trip == null)


func _run(r: Row, dt: float) -> void:
	var c := r.car
	r.honk -= dt
	if c is Bike:
		(c as Bike).people = maxi(r.riders.size(), int(r.npc)) + int(r.mate)
	if c is Boat:
		var b := c as Boat
		b.riders = r.riders.keys()
		b.offset = Vector3(world.offset_x, 0.0, world.offset_z)
		if _lies(r, b, dt):
			return
	if ours(r):
		if r.pilot != null and c.asleep:
			c.wake()
		if c.asleep and c.sleeping and not c.freeze:
			return
		if not (c.position.is_finite() and c.linear_velocity.is_finite() and c.angular_velocity.is_finite() and c.quaternion.is_finite()):
			_apart.call_deferred(r, c)
			return
		if not c.asleep and (c.linear_velocity.length_squared() > FASTEST * FASTEST * 2.0 or c.linear_velocity.distance_squared_to(r.vel) > SHOVE * SHOVE):
			_tame(r, c)
			return
		r.wild = 0
		var p := world.to_world(c.position)
		if not _ground(p[0], p[2], c.asleep):
			if not c.freeze:
				c.freeze = true
				c.set_physics_process(false)
			return
		if c.freeze:
			if c.asleep and not c.driven and r.pilot == null and r.vel == Vector3.ZERO:
				c.freeze = false
				c.sleeping = true
				c.set_physics_process(true)
				return
			_let_loose(r)
		if r.pilot != null:
			r.pilot.call(&"drive", c, dt)
		r.at = Vector3(p[0], p[1], p[2])
		r.q = c.quaternion
		r.vel = c.linear_velocity if not c.asleep else Vector3.ZERO
		r.spin = c.angular_velocity if not c.asleep else Vector3.ZERO
		return
	if r.loose <= 0.0 and not c.freeze:
		c.freeze = true
		c.set_physics_process(false)
		c.driven = false
		r.firm = 0.0
	_follow(r, c, dt)


## A boat with nobody at the helm is tied up as soon as it has run out, or drops its anchor. After that it goes up and down
## with the sea, which looks the same on every machine without a word about it. False: it is under way.
func _lies(r: Row, b: Boat, dt: float) -> bool:
	var own := ours(r)
	if r.riders.has(0) or r.npc or r.pilot != null or r.pulled != null:
		b.tied = false
		b.adrift = 0.0
		return false
	if not own and not Net.is_host() and Game.cars.has(r.id):
		var x := Game.cars.extra(r.id)
		if x.size() == LOOK and x != r.look:
			_read(r, x)
			_riders_of(r)
			if r.riders.has(0):
				return false
		var p := Game.cars.position(r.id, players.view_tick())
		r.at = Vector3(p[0], r.at.y, p[2])
		r.vel = Game.cars.velocity(r.id)
		b.fill = r.look[22] / 255.0
	if not b.tied:
		b.adrift += dt
		if Vector2(r.vel.x, r.vel.z).length() > Boat.RESTS and b.adrift < Boat.ANCHOR and (own or r.vel != Vector3.ZERO):
			return false
		b.quaternion = r.q if not own else b.quaternion
		b.tie()
	if not b.freeze:
		b.freeze = true
		b.set_physics_process(false)
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
	if Net.is_host():
		b.fill = b.soaked(b.fill, dt, false)
		if (r.id + _step) % 30 == 0 and Berths.beside(players.spots.data.get("docks", []), r.at) and b.fill < 0.95:
			b.holes = 0                # whoever keeps the harbor sees to it
			b.fill = maxf(b.fill - PATCHED * dt * 30.0, 0.0)
			b.refuel(b.fuel_tank * PATCHED * 0.2 * dt * 30.0)
	b._weigh()
	var t := b.lie(r.at, dt)
	r.at = t.origin
	r.q = t.basis.get_rotation_quaternion()
	r.vel = Vector3.ZERO
	r.spin = Vector3.ZERO
	b.transform = Transform3D(t.basis, world.from_world(t.origin.x, t.origin.y, t.origin.z))
	return true


## Whoever sits in a boat that went down is under water with it.
func _wet(r: Row) -> void:
	if r.riders.is_empty():
		return
	var top := Sea.height(r.at.x, r.at.z)
	for seat: int in r.riders:
		var b: Body = players.bodies.get(int(r.riders[seat]))
		if b != null:
			b.drowned = top > (r.xf() * ((Models.seats(r.model)[seat] as Dictionary).at as Vector3)).y + 0.95


## Host: a bullet went through a boat's hull at `p`, its own space.
func hole(r: Row, p: Vector3) -> void:
	var b := r.car as Boat
	if b == null or p.y > 0.22:        # over the water it is only a hole
		return
	holed(r.id)
	if r.far:
		Net.calls.send(&"boat_hole", r.id, towing.driver(r))


func holed(id: int) -> void:
	var r: Row = rows.get(id)
	if r != null and r.car is Boat:
		(r.car as Boat).holes = mini((r.car as Boat).holes + 1, 9)


## How much of the air the car ahead takes for this one.
func _wake(r: Row) -> float:
	var v := r.vel.length()
	if v < 12.0:
		return 0.0
	var ahead := r.vel / v
	var right := ahead.cross(Vector3.UP)
	var most := 0.0
	var nose := -float(Models.row(r.model).shape.nose)
	for o: Row in near_:
		var to := o.at - r.at
		var along := to.dot(ahead)
		if o == r or along <= 0.0 or along > 50.0 or absf(to.y) > 3.0:
			continue
		var s: Dictionary = Models.row(o.model).shape
		most = maxf(most, Car.wake_of(maxf(along - nose - float(s.back), 0.5), to.dot(right), float(s.width), o.vel.dot(ahead) / v))
	return most


## From following to being simulated here, with the speed it had.
func _let_loose(r: Row) -> void:
	var c := r.car
	Shapes.guard(c, ours(r))
	c.freeze = false
	c.set_physics_process(true)
	c.wake()
	c.linear_velocity = r.vel
	c.angular_velocity = r.spin
	c._prev_velocity = r.vel
	c.speed = -r.vel.dot(c.basis.z)
	c.forget_wheel_momentum()
	for w in c.wheels:
		w.omega = c.speed / maxf(w.radius, 0.1)


## Someone else's: where the host says it was a moment ago, turning on.
func _follow(r: Row, c: Car, dt: float) -> void:
	if r.trip != null:
		var on := r.at + r.vel * r.moved
		_steer_to(r, c, world.from_world(on.x, on.y, on.z), r.q, r.vel, dt)
		return
	if not Game.cars.has(r.id):
		return
	var now_ := Clock.tick_count + Clock.alpha() if Net.is_host() else Net.clock.host_tick()
	var tick := lerpf(players.view_tick(), now_, r.close)
	var p := Game.cars.position(r.id, tick)
	if not Net.is_host():
		var x := Game.cars.extra(r.id)
		if x.size() == LOOK and x != r.look:
			_read(r, x)
			_riders_of(r)
			r.fresh = 0.0
	var vel := Game.cars.velocity(r.id)
	if not Net.is_host():              # the host already has their latest word
		r.vel = vel
		r.at = Vector3(p[0], p[1], p[2])
	var late := clampf(r.fresh - Players.BEHIND * (1.0 - r.close), 0.0, 0.25)
	if r.close > 0.0 and not Net.is_host():
		late = clampf((tick - Game.cars.since(r.id)) * Clock.DT, 0.0, 0.3)
	var q := r.q if Net.is_host() else _turned(r.look)
	if r.spin.length() > 0.02:
		q = (Quaternion(r.spin.normalized(), r.spin.length() * late) * q).normalized()
	_steer_to(r, c, world.from_world(p[0], p[1], p[2]), q, vel, dt)


## to, q: where it should be now, local.
func _steer_to(r: Row, c: Car, to: Vector3, q: Quaternion, vel: Vector3, dt: float) -> void:
	var x := r.look
	c.steer_input = x.decode_s8(11) / 100.0
	c.throttle_input = (x[15] & 15) / 15.0
	c.brake_input = (x[15] >> 4) / 15.0
	c.light_mode = x[16] & 3
	if r.loose > 0.0:
		if c.freeze:
			c.driven = r.riders.has(0) or r.npc
			c.auto_clutch = true
			_wheels_of(c, x)
			_let_loose(r)
		bumps.lead(r, to, q, vel, dt)
		if not Net.is_host():
			var u := world.to_world(c.position)
			r.at = Vector3(u[0], u[1], u[2])
			r.q = c.quaternion
			r.vel = c.linear_velocity
		return
	r.firm = minf(r.firm + dt * 1.5, 1.0)
	var k := 1.0 - exp(-lerpf(4.0, 20.0, r.firm) * dt)
	c.position += vel * dt             # or it would trail by a twentieth of a second
	c.position = to if c.position.distance_to(to) > 4.0 else c.position.lerp(to, k)
	c.quaternion = c.quaternion.slerp(q, k)
	c.speed = -vel.dot(c.basis.z)
	_wheels_of(c, x)
	if c is Boat:
		(c as Boat).fill = x[22] / 255.0
	c.follow(dt)


static func _wheels_of(c: Car, x: PackedByteArray) -> void:
	c.drivetrain.running = x[16] & F.RUNNING != 0
	c.drivetrain.omega_e = x[12] * 40.0 * TAU / 60.0
	c.drivetrain.gear = x.decode_s8(13)
	c.selector = x[14] as Car.Sel


## Is there a road under it? One that moves makes sure of it, wherever the players are looking.
func _ground(x: float, z: float, still: bool) -> bool:
	if players.solids == null:
		return true
	return players.solids.want(x, z) if Net.is_host() and not still else players.solids.ready_at(x, z)


func _drive(dt: float) -> void:
	var r := mine()
	if r == null or r.car == null:
		_lit = 0
		return
	_lights(r)
	var raw: Dictionary = read_drive.call(r.car) if read_drive.is_valid() else {"steer": 0.0, "throttle": 0.0, "brake": 0.0, "handbrake": 0.0, "clutch": 0.0, "keys": false}
	if Replay.now != null:
		raw = Replay.now.drive(raw)
	handling.drive(dt, r.car, raw)
	if not Net.is_host() and Game.cars.has(r.id):      # the host says what became of the lock
		var x := Game.cars.extra(r.id)
		if x.size() == LOOK:
			r.sec = x.decode_u16(23)
	r.car.cold = r.sec & Lock.COLD != 0
	r.car.clamped = r.sec & Lock.CLAMP != 0
	if r.car.cold and r.car.drivetrain.running:
		r.car.engine_off()
	r.horn = bool(raw.get("horn", false))
	r.look = look(r)
	if not Net.is_host() and _step % 2 == 0:
		Net.quick.send(&"drive", pack(r))
		for b: Row in towing.train(r):
			if b.car != null and not b.car.freeze:
				b.look = look(b)
				Net.quick.send(&"drive", pack(b))


## Lights come on by themselves in the dark, once per ride: whoever switches them off again to hide keeps them off.
func _lights(r: Row) -> void:
	if _lit == r.id or not r.car.drivetrain.running or Models.pedal(r.model) or weather == null or not bool(weather.gloomy):
		return
	_lit = r.id
	r.car.light_mode = maxi(r.car.light_mode, 1)


## A press at the wheel: gear_up, gear_down, lights, left, right, hazards, engine, window.
func act(what: String) -> void:
	var r := mine()
	if r == null or r.car == null:
		return
	var c := r.car
	if Replay.now != null:
		Replay.now.act(what)
	match what:
		"gear_up": c.shift_up()
		"gear_down": c.shift_down()
		"lights": c.light_mode = (c.light_mode + 1) % 3
		"left": r.signals = F.LEFT if r.signals != F.LEFT else 0
		"right": r.signals = F.RIGHT if r.signals != F.RIGHT else 0
		"hazards": r.signals = F.LEFT | F.RIGHT if r.signals != F.LEFT | F.RIGHT else 0
		"siren":                       # lights, lights and siren, neither
			if Models.row(r.model).shape.get("police", false):
				r.windows = r.windows & ~BEACON | int({0: 64, 64: 96}.get(r.windows & BEACON, 0))
		"window": r.windows ^= 1
		"unhitch": towing.from_seat(r)
		"engine":
			if c.drivetrain.running:
				c.engine_off()
			elif not c.cold:
				c.drivetrain.crank()


# --------------------------------------------------------------------------------------------------------- the network
func pack(r: Row) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(PACKET - LOOK)
	b.encode_s64(0, r.id)
	for i in 3:
		b.encode_float(8 + i * 4, r.at[i])
		b.encode_half(20 + i * 2, r.vel[i])
	b.encode_u16(26, int(Net.clock.host_tick() * 64.0) & 0xffff)      # when this was true
	b.append_array(r.look)
	return b


## Host: a driver says where their car is. Believed if they are in it and it could have got there.
func _driven(from: int, b: PackedByteArray) -> void:
	if b.size() != PACKET or not Net.is_host():
		return
	var r: Row = rows.get(b.decode_s64(0))
	if r == null or towing.driver(r) != from or r.pulled != null and (r.pulled.kind == Towing.DECK or Towing.sails(r)):
		return
	var at := Vector3(b.decode_float(8), b.decode_float(12), b.decode_float(16))
	var vel := Vector3(b.decode_half(20), b.decode_half(22), b.decode_half(24))
	if not at.is_finite() or not vel.is_finite() or vel.length() > FASTEST:
		return
	if at.distance_to(r.at) > 6.0 + FASTEST * minf(r.fresh + 0.05, 2.0):
		refused += 1
		r.doubted += 1
		if r.doubted % 15 == 10:       # they mean it: tell them where it really is
			put(r, r.at, r.q)
		return
	r.doubted = 0
	# It was there a moment ago: where that takes it by now. Without this every late packet is a jolt.
	var late := ((int((Clock.tick_count + Clock.alpha()) * 64.0) - b.decode_u16(26)) & 0xffff) / 64.0 * Clock.DT
	late = late if late < LATE else 0.0
	at += vel * late
	var x := b.slice(PACKET - LOOK)
	# What a car is and who sits in it isn't the driver's to say.
	x[0] = Models.number(r.model)
	x[1] = r.color
	x.encode_u16(23, r.sec)
	r.far = true
	r.fresh = 0.0
	r.at = at
	r.vel = vel
	r.spin = Vector3(x.decode_s8(8), x.decode_s8(9), x.decode_s8(10)) / 20.0
	r.q = _turned(x)
	if r.spin.length() > 0.02:
		r.q = (Quaternion(r.spin.normalized(), r.spin.length() * late) * r.q).normalized()
		_set_turn(x, r.q)
	r.windows = x[17] & ~(PRIED | BOOT if Models.row(r.model).shape.get("police", false) else PRIED | BOOT | BEACON) | r.windows & BOOT
	r.look = x
	r.signals = x[16] & (F.LEFT | F.RIGHT)


## Host, 10 times a second: every car that isn't where its last course says.
func _share(_dt: float) -> void:
	if not Net.is_host() or Clock.tick_count % OFTEN != 0:
		return
	for r: Row in near_:
		if r.trip != null or not Game.cars.has(r.id):
			continue
		if Towing.rides(r) and Clock.tick_count % (OFTEN * 10) != 0:
			continue                   # who sees it up close knows what it stands on or hangs on
		var x := look(r) if not r.far else r.look.duplicate()
		for s in 4:
			x[18 + s] = int(r.riders.get(s, NPC if r.npc and s == 0 or r.mate and s == 1 else 0))
		if not r.car is Boat:
			x[22] = r.shape.number if r.shape != null else 0
		x.encode_u16(23, r.sec)
		r.look = x
		var at := r.at + r.vel * minf(r.fresh, LATE) if r.far else r.at
		if r.car is Boat and (r.car as Boat).tied:      # how the sea lifts it everybody knows
			at.y = 0.0
			_set_turn(x, Quaternion(Vector3.UP, (r.car as Boat).yaw))
		var on := Game.cars.position(r.id, Clock.tick_count)
		var was := Game.cars.extra(r.id)
		var ago := Clock.tick_count - Game.cars.since(r.id)
		var vel := r.vel if not Towing.sails(r) else Boats.of(-r.pulled.by).vel_at(at)
		var on_course := Vector3(on[0], on[1], on[2]).distance_to(at) < 0.05 and Game.cars.velocity(r.id).distance_to(vel) < (0.6 if r.vel.length() > 3.0 else 0.25)
		# Needles and wheels alone can wait a little; so can lights and levers when it isn't exactly a blink.
		if on_course and (_same_look(x, was) or (r.vel.length() > 3.0 and ago < 8 and x[16] == was[16] and _turns_as_said(x, was, ago * Clock.DT))):
			continue
		if r.far:
			shares += 1
		Game.cars.set_motion(r.id, at.x, at.y, at.z, vel if vel.length() > 0.05 else Vector3.ZERO, x, 14.0 if vel.length() > 1.0 else 6.0)


## Does it point where the last turn and spin that were told would have it by now? Within a degree.
static func _turns_as_said(x: PackedByteArray, was: PackedByteArray, dt: float, most: float = 0.0175) -> bool:
	var spin := Vector3(was.decode_s8(8), was.decode_s8(9), was.decode_s8(10)) / 20.0
	var q := _turned(was)
	if spin.length() > 0.02:
		q = Quaternion(spin.normalized(), spin.length() * minf(dt, 0.25)) * q
	return q.angle_to(_turned(x)) < most


## Close enough that nobody would see it: needles tremble all the time.
static func _same_look(a: PackedByteArray, b: PackedByteArray) -> bool:
	if a.size() != b.size():
		return false
	for i in LOOK:
		var d := absi(a[i] - b[i]) if i < 2 or i > 7 else 0
		if d > (2 if i in [8, 9, 10] else (4 if i in [11, 12] else 0)) and d < 252:
			return false
	for i in 3:
		if absi(a.decode_s16(2 + i * 2) - b.decode_s16(2 + i * 2)) > 60:
			return false
	return true


## A driver got out at another machine and says what is left in the tank and what broke.
func _state_came(from: int, d: Array) -> void:
	if d.size() != 2 or not d[1] is Dictionary or not rows.has(d[0]):
		return
	var r: Row = rows[d[0]]
	if Net.is_host() and int(r.look[18]) != from and int(r.riders.get(0, 0)) != from:
		return
	var s: Dictionary = d[1]
	if not s.has_all(["fluids", "damage", "fuel", "gear", "sel", "running", "rpm", "lights", "wheels"]):
		return
	r.kept = s
	if r.car != null:
		r.car.restore(s)


## Host: a car goes somewhere else, whoever drives it.
func put(r: Row, at: Vector3, q: Quaternion) -> void:
	r.at = at
	r.q = q
	r.vel = Vector3.ZERO
	r.fresh = 0.0                      # what they still say from the old place isn't believed
	if r.far:
		Net.calls.send(&"car_back", [r.id, at, q], towing.driver(r))
	elif r.car != null:
		r.car.put(Transform3D(Basis(q), world.from_world(at.x, at.y, at.z)))


## The host says our car is somewhere else.
func _put_back(_from: int, d: Array) -> void:
	var r: Row = rows.get(d[0])
	if r == null or not ours(r) or r.car == null:
		return
	var at: Vector3 = d[1]
	r.car.put(Transform3D(Basis(d[2] as Quaternion), world.from_world(at.x, at.y, at.z)))


# ------------------------------------------------------------------------------------------- bodies and cars: see Body
## The seat whose door is within reach: {id, seat, door, at: beside it, handle} or {}. Not while it rolls.
func door_near(at: Vector3, _facing: Vector3 = Vector3.ZERO) -> Dictionary:
	var best := {}
	var least := REACH
	for r: Row in near_:
		if Models.trailer(r.model) or r.pulled != null and r.pulled.kind == Towing.DECK and not decks.lets(r):
			continue
		if r.at.distance_squared_to(at) > 30.0 or r.vel.length() > 3.0 or Basis(r.q).y.y < 0.5 and not Models.bike(r.model):
			continue
		var list := Models.seats(r.model)
		var lies := Models.bike(r.model) and Basis(r.q).y.y < 0.6
		var frame := r.xf() if not Models.bike(r.model) else flat(r)
		var boat := Models.boat(r.model)
		var behind := 1.1 if vacant(r.id, 0) else 0.3      # the back seats only when that's clearly what is meant
		for i in list.size():
			var taken := i == 0 and r.npc and r.vel.length() < 2.5 and r.windows & PRIED == 0
			if not vacant(r.id, i) and not taken:
				continue
			var out := frame * (list[i].out as Vector3)
			var d := Vector2(out.x - at.x, out.z - at.z).length() + (0.0 if i < 2 else behind)
			if boat:                       # over either side, and to the helm before anything else
				var over := frame * ((list[i].out as Vector3) * Vector3(-1, 1, 1))
				d = minf(d, Vector2(over.x - at.x, over.z - at.z).length() + (0.0 if i < 2 else behind)) + (0.9 if i > 0 and behind > 1.0 else 0.0)
				out = over if other_side(r, i) else out
				if Decks.has(r.model):     # one gets in where one stands on it, or over the side beside the helm
					d = minf(Vector2(out.x - at.x, out.z - at.z).length(), Decks.off(r, at)) + (0.0 if i == 0 or behind < 1.0 else 0.9)
			if d < least and absf(out.y - at.y) < (1.4 if not boat else (2.9 if not Decks.has(r.model) else 3.5)):      # out of the water too, up a higher side
				least = d
				best = {"id": r.id, "seat": i, "taken": taken, "sec": r.sec if r.riders.is_empty() and not taken and not fare(r, i) else 0, "door": int(list[i].door), "at": out, "handle": _handle(r, i)}
				if fare(r, i):
					best["fare"] = Models.fare(r.model)
				if Models.bike(r.model):
					best["bike"] = "PICK IT UP" if lies else "RIDE"
				elif boat:
					best["bike"] = "ROW" if Models.pedal(r.model) else "TAKE THE HELM"
					best["boat"] = true
	return best


## What a body at the door or at the wheel needs to know of its lock (src/actors/body.gd), {} = it can't go on with it.
func lock(id: int, b: Body) -> Dictionary:
	var r: Row = rows.get(id)
	if r == null or r.vel.length() > 3.0 and b.mode != Body.Mode.RIDE:
		return {}
	var own := b.keys.has(id)
	var tool := Lock.clones(r.sec, b.gear) if not own else {}
	var jam := maxf(float(r.facts.get("jam", 0.0)) - Clock.play_s, 0.0)
	if b.mode == Body.Mode.BREAK and b.task == Body.Task.PULL:
		var bug := _bug(r, b.spot)
		return {} if bug.is_empty() or not r.riders.is_empty() else {"sec": r.sec, "at": r.at, "handle": bug.at, "pull": float(bug.s) / Gear.QUARTERS}
	return {"beeps": Gear.beeps(id, tool) if not tool.is_empty() else PackedFloat32Array(), "half": Gear.half(tool, Lock.start(id, r.sec, own, b.knack, b.gear)) if not tool.is_empty() else 0.0, "jam": jam, "app": bool(r.facts.get("app", false)) and r.vel.length() < 0.5,
		"sec": r.sec if r.riders.is_empty() or b.mode == Body.Mode.RIDE else 0, "own": own, "slim": Lock.slim(id, r.sec, b.knack), "click": Lock.click(id), "start": Lock.start(id, r.sec, own, b.knack, b.gear), "at": r.at, "handle": _handle(r, b.spot)}


## The found tracker with that number: {at: world, s, name, left}, {} = not any more.
func _bug(r: Row, k: int) -> Dictionary:
	var found: Array = r.facts.get("found", [])
	if k < 0 or k >= found.size():
		return {}
	var hide := String(found[k][0])
	return {"at": r.xf() * Gear.spot(hide, Models.row(r.model).shape), "s": Gear.pull(hide), "name": String(Gear.bugs().hides[hide].name), "left": int(found[k][1])}


## A tracker somebody found, within reach: {id, seat: its number, at, s, name, left}.
func bug_near(at: Vector3) -> Dictionary:
	for r: Row in near_:
		if r.facts.is_empty() or r.at.distance_squared_to(at) > 36.0 or r.vel.length() > 0.5 or not r.riders.is_empty():
			continue
		for k in (r.facts.get("found", []) as Array).size():
			var bug := _bug(r, k)
			if Vector2((bug.at as Vector3).x - at.x, (bug.at as Vector3).z - at.z).length() < 1.25:
				bug.merge({"id": r.id, "seat": k})
				return bug
	return {}


## A bike where it stands, held upright.
static func flat(r: Row) -> Transform3D:
	return upright(r.xf(), r.model)


static func upright(xf: Transform3D, model: String) -> Transform3D:
	var ahead := xf.basis.z * Vector3(-1, 0, -1)
	var at := xf.origin
	if xf.basis.y.y < 0.6:             # lying down its middle is lower
		at.y += float(Models.row(model).shape.ride) - 0.25
	return Transform3D(Basis.looking_at(ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD), at)


func _handle(r: Row, seat: int) -> Vector3:
	if Models.bike(r.model):
		var b: Array = Models.row(r.model).shape.bars
		return r.xf() * Vector3(0, float(b[1]) - float(Models.row(r.model).shape.ride) - 0.1, float(b[0]) + 0.1)
	var s: Dictionary = Models.seats(r.model)[clampi(seat, 0, Models.seats(r.model).size() - 1)]
	var shape: Dictionary = Models.row(r.model).shape
	return r.xf() * Vector3(float(s.side) * float(shape.width) * 0.5, float(shape.belt) - float(shape.ride) - 0.12, (s.out as Vector3).z + 0.2)


## Host: a body did something to it. Clears and sets what that does to the lock; the rest listens to `touched`.
func touch(id: int, what: String, b: Body, seat: int = 0) -> void:
	var r: Row = rows.get(id)
	if r == null or not Net.is_host():
		return
	match what:
		"tried": r.sec |= Lock.TRIED
		"open":
			r.sec = r.sec & ~Lock.LOCKED | Lock.TRIED
			if b.keys.has(id) and r.theft.has("mine"):       # our own: the key is in our pocket already
				r.sec &= Lock.TIER | Lock.CAM
		"stuck": r.sec |= Lock.STUCK
		"smash":
			r.sec = r.sec & ~Lock.LOCKED | Lock.TRIED
			_break(r, int(Models.seats(r.model)[seat].door))
		"start":
			if r.sec & Lock.COLD == 0:
				if bool(r.facts.get("app", false)) and b.gear & Gear.PHONE:
					touched.emit(r, "app", b)
				return
			if float(r.facts.get("jam", 0.0)) > Clock.play_s and not b.keys.has(id) and not Lock.wires(r.sec):
				return
			if b.keys.has(id):
				r.sec &= Lock.TIER | Lock.CAM
			elif not Lock.clones(r.sec, b.gear).is_empty():
				r.sec &= Lock.TIER | Lock.CAM
				what = "cloned"
			elif r.sec & Lock.HOT:
				r.sec &= ~(Lock.COLD | Lock.KILL)
			elif r.sec & Lock.VISOR:
				r.sec &= ~(Lock.COLD | Lock.VISOR | Lock.BAR | Lock.KILL)
			elif Lock.wires(r.sec):
				r.sec = r.sec & ~(Lock.COLD | Lock.BAR) | (Lock.HOT if r.sec & Lock.TIER != Lock.CABLE else 0)
			else:
				r.sec |= Lock.SEEN
				what = "immobilizer"
	touched.emit(r, what, b)


## Host: the window of that door.
func _break(r: Row, door: int) -> void:
	if bodywork.shape(r).pane(2 + door) == Dents.Pane.GONE:
		return
	var s: Dictionary = Models.row(r.model).shape
	var d: Dictionary = Models.doors(r.model)[door]
	var at := Vector3(float(d.side) * float(s.width) * 0.48, (float(s.belt) + float(s.height)) * 0.5 - float(s.ride) - 0.05, (float(d.z0) + float(d.z1)) * 0.5)
	bodywork.deal(r, Dents.shot(r.model, at, Vector3(-float(d.side), 0, 0), 2 + door))


## Somebody drives it for a living, and this is a seat for those who pay.
static func fare(r: Row, seat: int) -> bool:
	return seat > 0 and r.npc and Models.fare(r.model) != ""


## A place on a bus, or in the back of a cab. Next to its driver only once the back is full.
func _free_fare(r: Row, seat: int) -> bool:
	return fare(r, seat) and r.vel.length() < 0.6 and int(r.riders.get(seat, 0)) == 0 and seat < Models.seats(r.model).size() and Basis(r.q).y.y > 0.5 \
		and not (seat == 1 and Models.fare(r.model) == "cab" and not (r.riders.has(2) and r.riders.has(3)))


func vacant(id: int, seat: int) -> bool:
	var r: Row = rows.get(id)
	if r != null and fare(r, seat):
		return _free_fare(r, seat)
	return r != null and not Models.trailer(r.model) and (r.pulled == null or r.pulled.kind != Towing.DECK or decks.lets(r)) and seat < Models.seats(r.model).size() and int(r.riders.get(seat, 0)) == 0 and not r.npc and (seat != 0 or r.pilot == null) and not (seat == 1 and r.mate)


## Someone on their way in or out: w 0 beside the door .. 1 seated. World.
func place(id: int, seat: int, w: float) -> Dictionary:
	var r: Row = rows.get(id)
	if r == null:
		return {}
	var p := seated(r.model, seat, w, other_side(r, seat))
	if Models.bike(r.model):
		var on := astride(r.xf(), r.model, seat, w)
		return {"at": on.at, "yaw": on.yaw, "vel": r.vel, "quick": 1.0}
	return {"at": r.xf() * (p.at as Vector3), "yaw": Basis(r.q).get_euler().y + float(p.yaw), "vel": r.vel, "fare": fare(r, seat),
		"quick": 1.45 if r.shape != null and r.shape.part(int(p.door)) == Dents.Hang.OFF else 1.0}      # no door to open


## Nothing to shoot through: whoever sits on it.
func open_air(id: int) -> bool:
	return rows.has(id) and Models.open((rows[id] as Row).model)


## The same on a bike that stands, leans or lies at xf: up with it first, then a leg over. k: how far they are, as w.
static func astride(xf: Transform3D, model: String, seat: int, w: float) -> Dictionary:
	var stands := upright(xf, model)
	var k := w * smoothstep(0.75, 0.97, xf.basis.y.y) if w < 0.98 or xf.basis.y.y < 0.35 else w
	var p := seated(model, seat, k)
	return {"at": (stands * (p.at as Vector3)).lerp(xf * (p.at as Vector3), smoothstep(0.5, 1.0, k)), "yaw": stands.basis.get_euler().y + float(p.yaw), "k": k}


## A boat is boarded from its dock, whichever side of it that is. Every machine finds the same: it goes by where it lies.
func other_side(r: Row, seat: int) -> bool:
	if not Models.boat(r.model) or r.vel.length() > 1.5 or Decks.has(r.model):
		return false
	var docks: Array = players.spots.data.get("docks", []) + Outfall.docks(players.spots.data.get("sewers", []))
	var out: Vector3 = (Models.seats(r.model)[seat] as Dictionary).out
	return not Berths.beside(docks, r.xf() * out, 0.5) and Berths.beside(docks, r.xf() * (out * Vector3(-1, 1, 1)), 0.5)


## The same in the car's own space.
static func seated(model: String, seat: int, w: float, flip: bool = false) -> Dictionary:
	var list := Models.seats(model)
	var s: Dictionary = list[clampi(seat, 0, list.size() - 1)]
	if s.has("walk"):
		var k := clampf(w * 4.0, 0.0, 3.999)
		var on: PackedVector3Array = s.walk
		return {"at": on[int(k)].lerp(on[int(k) + 1], fposmod(k, 1.0)), "yaw": lerpf(PI * 0.5, PI, clampf(k, 0.0, 1.0)) if k < 1.0 else PI * (1.0 - smoothstep(3.0, 3.9, k)), "door": s.door}
	if flip:
		s = {"at": s.at, "out": (s.out as Vector3) * Vector3(-1, 1, 1), "side": -int(s.side), "door": s.door}
	return {"at": (s.out as Vector3).lerp(s.at, smoothstep(0.3, 0.95, w)), "yaw": float(s.side) * PI * 0.5 * (1.0 - smoothstep(0.2, 0.75, w)), "door": s.door}


## The nearest side with room to stand: {seat, at} or {}. room: (world) -> bool.
func way_out(id: int, seat: int, room: Callable) -> Dictionary:
	var r: Row = rows.get(id)
	if r == null:
		return {}
	var list := Models.seats(r.model)
	var other := seat + 1 if seat % 2 == 0 else seat - 1
	if Models.boat(r.model):
		return _overboard(r, list, seat, room)
	for i: int in ([seat, other] if not fare(r, seat) or int(list[seat].side) > 0 else [other, seat]):      # out of a cab on the curb's side
		if i < 0 or i >= list.size():
			continue
		var p := (r.xf() if not Models.bike(r.model) else flat(r)) * (list[i].out as Vector3) + Vector3.UP * 0.12
		if bool(room.call(p)) and (i == seat or vacant(id, i)):
			return {"seat": i, "at": p}
	return decks.squeeze(r, seat, room)


## Out of a boat: onto the dock if it lies at one, else into the water.
func _overboard(r: Row, list: Array, seat: int, room: Callable) -> Dictionary:
	var best := {}
	var out: Vector3 = list[seat].out
	if Decks.has(r.model):
		for k: float in [1.0, -1.0]:
			var p := r.xf() * (out * Vector3(k, 1, 1)) + Vector3.UP * 0.1
			if bool(room.call(p)):
				return {"seat": seat, "at": p}
	for k: float in ([1.0, -1.0] if not other_side(r, seat) else [-1.0, 1.0]):
		var p := r.xf() * (out * Vector3(k, 1, 1))
		var on := world.from_world(p.x, p.y, p.z)
		var under := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(on + Vector3.UP * 0.9, on + Vector3.DOWN * 0.9, 1))
		if not under.is_empty():
			p.y = (under.position as Vector3).y + 0.05
		if bool(room.call(p + Vector3.UP * 0.1)) and (best.is_empty() or not under.is_empty() and not bool(best.dry)):
			best = {"seat": seat, "at": p + Vector3.UP * 0.1, "dry": not under.is_empty()}
	return best


# ------------------------------------------------------------------------------------------------------------ off a bike
## Whoever works out a bike's physics saw its rider come off.
func _threw(r: Row, why: String, vel: Vector3) -> void:
	if not Net.is_host():
		Net.calls.send(&"came_off", [r.id, why, vel])
		return
	_off_with(r, why, vel)


## A car whose physics are ours came to a stop much too fast. l: m/s, its own space. Whoever isn't held by anything goes on
## through the windshield.
func crashed(r: Row, l: Vector3) -> void:
	var dv := l.length()
	if dv < EJECT or l.z < dv * 0.75 or r.pilot != null or r.riders.is_empty() and not r.npc:
		return
	var before := r.vel - Basis(r.q) * l
	_threw(r, "glass" if dv >= BELT else "loose", before * 0.6 + Vector3.UP * 2.2)


## Host: is there a belt on whoever sits there? Of the city's own drivers every screen knows.
func belted(r: Row, seat: int) -> bool:
	if Models.open(r.model):
		return false
	var b: Body = players.bodies.get(int(r.riders.get(seat, 0)))
	return b.sat >= CLICK if b != null else careful(r.id, seat)


static func careful(id: int, seat: int) -> bool:
	return posmod(hash([id, seat]), 100) < CAREFUL


func _claims_off(from: int, d: Array) -> void:
	if not Net.is_host() or d.size() != 3 or not d[0] is int or not d[1] is String or not d[2] is Vector3:
		return
	var r: Row = rows.get(d[0])
	var vel: Vector3 = d[2]
	if r == null or int(r.riders.get(0, 0)) != from or not Models.open(r.model) and not String(d[1]) in ["glass", "loose"] or not vel.is_finite() or vel.length() > r.fastest + OFF:
		refused += 1
		return
	if r.car is Bike:
		(r.car as Bike).downed = true
	_off_with(r, String(d[1]), vel)


## Host: everyone who was on it. why "loose": through the glass, but only those without a belt.
func _off_with(r: Row, why: String, vel: Vector3) -> void:
	var held := why == "loose"
	if held:
		why = "glass"
	for seat: int in r.riders.keys():
		if held and belted(r, seat):
			continue
		came_off.emit(r, int(r.riders[seat]), vel, why)
	if r.npc and not (held and belted(r, 0)):
		var was := r.vel
		r.vel = vel
		bail(r)
		r.vel = was if why == "glass" else vel
		came_off.emit(r, 0, vel, why)


## Host: something ran into it, and it was no more than numbers till now.
func knock_over(r: Row) -> void:
	if r.car != null:
		r.car.driven = false
	_off_with(r, "hit", r.vel * 0.8 + Vector3.UP * 1.6)


# ------------------------------------------------------------------------------------------------------- people in the way
## Host: whoever a moving car reaches goes flying. Bodies and cars don't push each other: a person weighs next to nothing.
func _people(dt: float) -> void:
	var people := players.everyone()
	for r: Row in near_:
		for n: int in r.bumped.keys():
			r.bumped[n] = float(r.bumped[n]) - dt
			if float(r.bumped[n]) <= 0.0:
				r.bumped.erase(n)
		var v := r.vel.length()
		if v < 1.6 or r.car is Bike and (r.car as Bike).downed and v < 4.0 or r.car is Boat and (r.car as Boat).planing < 0.1:
			continue
		var s: Dictionary = Models.row(r.model).shape
		var heavy := 1.0 if not r.car is Bike else clampf(r.car.mass / 420.0, 0.3, 0.8)
		var back := r.xf().affine_inverse()
		for who: int in people:
			var b: Body = people[who]
			if b.mode == Body.Mode.RIDE or b.mode == Body.Mode.DOWN or r.bumped.has(who):
				continue
			var at := b.at()
			if at.distance_squared_to(r.at) > 36.0:
				continue
			if r.car is Boat and Decks.has(r.model) and Decks.holds(r, at):
				continue
			var p := back * at
			var ahead := Basis(r.q).transposed() * r.vel * 0.05
			if absf(p.x) > float(s.width) * 0.5 + 0.3 or p.z < float(s.nose) - 0.35 + minf(ahead.z, 0.0) or p.z > float(s.back) + 0.35 + maxf(ahead.z, 0.0) or p.y > float(s.height) - float(s.ride) or p.y < -2.0:
				continue
			# Only what comes toward them: standing next to a car that leaves is safe.
			var out := (at - r.at) * Vector3(1, 0, 1)
			if r.vel.dot(out) <= 0.0:
				continue
			r.bumped[who] = 1.0
			ran_over.emit(who, r.vel * heavy, Players.id_of(int(r.riders[0])) if r.riders.has(0) else 0)
