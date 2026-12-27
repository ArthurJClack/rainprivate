extends Node3D
## Draws everyone: our own body from the local simulation, the others 100 ms in the past from what the host shares.
## Child of the floating origin.

const Masks := preload("res://src/clothing/masks.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Origin := preload("res://src/world/origin.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Boats := preload("res://src/world/boats.gd")
const WEARS := ["city", "state", "county"]      # by the color of a patrol car, data/police/agencies.json
const Person := preload("res://src/view/person.gd")
const Smith := preload("res://src/combat/smith.gd")
const Dogs := preload("res://src/view/dogs.gd")
const Crowd := preload("res://src/view/crowd.gd")
const Fleet := preload("res://src/view/fleet.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Ragdoll := preload("res://src/view/ragdoll.gd")
const Hull := preload("res://src/vehicles/hull.gd")
const Strays := preload("res://src/pop/strays.gd")
const Cast := preload("res://src/story/cast.gd")
const Officer := preload("res://src/police/officer.gd")
const Ids := preload("res://src/core/ids.gd")
const Cost := preload("res://src/core/cost.gd")
static var CLEAN := PackedFloat32Array([0, 0, 0, 0, 0])
const AHEAD := 0.25                # s a course is followed without news

var masks: Masks = null
var clothes: Clothes = null         # who changes when
var glass: Texture2D = null         # what is on our own phone
var trying := PackedByteArray()    # what our own player holds up in front of a mirror (src/ui/wardrobe.gd)
var mates: Dictionary = {}         # car -> who sits beside whoever drives it: src/story/intro.gd
var marks: Dictionary = {}         # person id -> a limp, a cast: src/pop/lifecycle.gd
var world: Origin
var hides := Callable()            # (at in the world) -> nobody could see them there: src/view/interior_view.gd
var _hidden: Dictionary = {}       # id -> what it said last
var players: Players
var fleet: Fleet = null            # the cars, for whoever sits in one
var first := {}                    # what else our own body has to know in first person: {first, eye, scoped}
var crowd := Crowd.new()
var dogs := Dogs.new()
var rods: Dictionary = {}          # peer -> their line, for those who fish: src/view/fishing_view.gd
var shown: Dictionary:              # person id -> Person, those near enough to be one
	get: return crowd.near
var _at: Dictionary = {}           # person id -> [where, yaw, the boat that is on or null], smoothed
var _drove: Dictionary = {}        # car id -> ms its driver was last at the wheel


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(by: Vector3) -> void:
		position = Vector3.ZERO        # everyone in here is placed from world coordinates every frame
		for id: int in _at:
			if _at[id][2] == null:
				_at[id][0] += by
		dogs.shift(by)
		crowd.shift(by))
	if clothes != null:
		clothes.changed.connect(crowd.redress)
	if masks != null:
		masks.changed.connect(crowd.redress)
	add_child(crowd)
	add_child(dogs)
	crowd.made.connect(_name)
	crowd.umbrella = umbrella


func own() -> Person:
	return shown.get(Players.id_of(Net.my_peer()))


## After the camera's yaw is known, before it is placed.
func update(delta: float) -> void:
	var t0 := Cost.begin()
	var me := players.mine()
	var my_id := Players.id_of(Net.my_peer())
	crowd.begin(delta, get_viewport().get_camera_3d())
	_cars_about(get_viewport().get_camera_3d())
	_in_tow()
	dogs.begin()
	if me != null:
		var look := look_of(me, me.get_global_transform_interpolated().origin + players.slip)
		look.merge(first)
		if fleet != null and me.mode == Body.Mode.RIDE:
			fleet.sit(look, me.ride, me.spot, me.way_t)
		dogs.note(my_id, look.at, me.velocity.length() if me.mode != Body.Mode.RIDE else 0.0, look.raised)
		if dogs.pets(my_id):
			_pets(look)
		_fishes(look, Net.my_peer())
		crowd.show_one(my_id, look, _outfit, true)
		if glass != null and own() != null and own().glass == null:
			own().glass = glass
	var tick := players.view_tick()
	for id: int in Game.people.ids():
		if id != my_id:
			var pace := crowd.pace(id)
			if pace > 0:
				_other(id, tick, delta * pace)
	dogs.finish(delta, func(id: int) -> bool: return shown.has(id))
	if fleet != null:
		_drivers()
	for id: int in shown:
		var s: PackedFloat32Array = Clothes.soiled.get(id, CLEAN)
		(shown[id] as Person).soil(s[0], s[1], s[2], s[3], s[4])
	for id: int in crowd.finish():
		_at.erase(id)
		_hidden.erase(id)
	Cost.end(&"people", t0)


## Whoever is dragged hangs in the hands of whoever does it.
func _in_tow() -> void:
	for p: Person in shown.values():
		p.held = Vector3.INF
	for p: Person in shown.values():
		if not p.hauls:
			continue
		var who: Person = null
		var least := 1.2
		var there := p.transform * Vector3(0.0, 0.0, -1.12)      # an arm's length ahead: src/actors/haul.gd
		for o: Person in shown.values():
			if o.doll != null and o.position.distance_to(there) < least:
				least = o.position.distance_to(there)
				who = o
		if who != null:
			who.held = p.global_transform * Vector3(0.0, 0.46, -0.62)


## What those who fall may land on, as it is drawn this frame.
func _cars_about(cam: Camera3D) -> void:
	Ragdoll.hulls = []
	if fleet == null or cam == null or not shown.values().any(func(p: Person) -> bool: return p.doll != null):
		return
	for r: Cars.Row in fleet.cars.near_:
		if Cars.Models.open(r.model) or r.at.distance_squared_to(cam.position + Vector3(world.offset_x, 0, world.offset_z)) > 3600.0:
			continue
		var xf := fleet.drawn(r.id)
		if xf.basis.y.y > 0.5:
			Ragdoll.hulls.append([xf, xf.affine_inverse(), Cars.Models.row(r.model).shape, r.vel])


## Whoever sits at the wheel of the traffic, in the cars that are close enough to look into.
func _drivers() -> void:
	for id: int in fleet.near:
		var r: Cars.Row = fleet.cars.rows.get(id)
		if r == null:
			continue
		if r.npc:
			_drove[id] = Time.get_ticks_msec()
		elif r.mate:
			pass                           # one of us drives, someone else sits beside
		elif Time.get_ticks_msec() - int(_drove.get(id, -1000)) > 400 or _at.has(Strays.id_of(id)):
			_drove.erase(id)               # out of the seat, and there on the street
			continue
		var look := {"at": Vector3.ZERO, "yaw": 0.0, "look_yaw": 0.0, "pitch": 0.0, "vel": Vector3.ZERO, "mode": Body.Mode.RIDE, "stance": 0, "aiming": false,
			"high": false, "stun": false, "gesture": 0, "way": 1.0, "under": false, "gun": "", "raised": false, "loading": false, "carry": false, "lean": false}
		var ours := bool(Cars.Models.row(r.model).shape.get("police", false))
		for seat in range(int(not r.npc and r.mate), 1 + int(r.mate)):
			var one := look if seat == 0 else look.duplicate()
			fleet.sit(one, id, seat, 1.0)
			one.look_yaw = one.yaw
			if seat == 1 and not ours:
				crowd.show_one(int(mates.get(id, id | 1 << 40)), one, _outfit if mates.has(id) else _someone)      # somebody else than who drives
			else:
				crowd.show_one(id if not ours else Officer.id_of(id, seat), one, _someone if not ours else _outfit)


## Whoever belongs to a car of the traffic. On two wheels with something on the head.
func _someone(id: int) -> Dictionary:
	var n := Ids.number_of(id) * 7 + 11
	var r: Cars.Row = fleet.cars.rows.get(id)
	if r != null and String(Cars.Models.row(r.model).get("works", "")) == "medic":
		var white := Outfit.dressed(n, "dock").duplicate()
		Outfit.take_off(white, Outfit.HEAD)
		Outfit.put(white, "windbreaker", "white")
		Outfit.put(white, "work_pants", "navy")
		return Outfit.look(n, white)
	if r != null and String(Cars.Models.row(r.model).get("works", "")) == "guard":
		return Outfit.look(n, Outfit.dressed(n, "guard"))
	if r != null and String(Cars.Models.row(r.model).get("works", "")) == "fire":
		var coat := Outfit.dressed(n, "dock").duplicate()
		Outfit.put(coat, "hi_vis_coat", "hi-vis yellow")
		Outfit.put(coat, "rain_pants")
		Outfit.put(coat, "hard_hat", "yellow")
		return Outfit.look(n, coat)
	if r != null and Cars.Models.row(r.model).has("works") and Cars.Models.fare(r.model) == "":
		var vest := Outfit.dressed(n, "dock").duplicate()
		Outfit.put(vest, "hi_vis")
		return Outfit.look(n, vest)
	if r == null or not Cars.Models.bike(r.model):
		return Person.outfit(n)
	var wear := Outfit.dressed(n).duplicate()
	Outfit.take_off(wear, Outfit.HEAD)
	Outfit.take_off(wear, Outfit.FACE)
	var kind := String(Cars.Models.row(r.model).kind)
	var what := "bike_helmet" if Cars.Models.pedal(r.model) else ("open_face" if kind in ["scooter", "moped", "cruiser", "cafe racer"] and n % 3 != 0 else ("full_face" if n % 2 == 0 else "full_face_clear"))
	if what != "open_face" and what != "bike_helmet":
		Outfit.take_off(wear, Outfit.EYES)
	var colors: Array = Outfit.pieces[what].colors
	Outfit.put(wear, what, colors[(n / 7) % colors.size()])
	return Masks.dress(0, Outfit.look(n, wear), wear)


## Everyone there is, near or far.
func count() -> int:
	return crowd.everyone.size()


func _outfit(id: int) -> Dictionary:
	if Strays.is_one(id):
		return _someone(Strays.car_of(id))
	if Officer.is_one(id):
		var r: Cars.Row = fleet.cars.rows.get(Officer.car_of(id)) if fleet != null else null
		return Person.Outfit.uniform(Ids.number_of(id) - Officer.FIRST, "city" if r == null else ("coastal" if Cars.Models.boat(r.model) else WEARS[clampi(r.color, 0, 2)]))
	if Cast.is_one(id) and bool(Person.Outfit._cast()[Cast.role_of(id)].get("uniform", false)):
		return Person.Outfit.uniform(Person.Outfit.number_of(id))
	if not trying.is_empty() and id == Players.id_of(Net.my_peer()):
		return Masks.dress(id, Outfit.look(Outfit.number_of(id), trying), trying)
	return Masks.dress(id, Clothes.look(id))


## Our own, in something else for a moment. Empty: in what they wear.
func try_on(wear: PackedByteArray) -> void:
	if wear != trying:
		trying = wear
		crowd.redress(Players.id_of(Net.my_peer()))


static func look_of(b: Body, at: Vector3) -> Dictionary:
	return {"at": at, "yaw": b.yaw, "look_yaw": b.look_yaw, "pitch": b.look_pitch, "vel": b.velocity, "mode": b.mode, "stance": b.stance, "aiming": b.aiming,
		"high": b.way_high, "stun": b.stun > 0.0, "gesture": Players.doing(b), "kick": b.strike / Body.KICK_FOR, "way": maxf(b.way_t, 0.0) if b.drags == 0 and not Players.snacks(b) else Players.which(b) / 255.0, "under": b.at().y < Body.FLOAT - 0.35,
		"gun": _shown(b.arms.gun()), "kit": b.arms.kit() if b.arms.cur != 0 else PackedByteArray(), "arms": b.arms, "back": b.back, "back_kit": _on_back(b, b.back), "back_two": b.back_two, "back_two_kit": _on_back(b, b.back_two), "hip": b.hip, "raised": b.arms.raised > 0.0, "loading": b.arms.loading > 0.0, "carry": b.arms_full(),
		"lean": b.mode == Body.Mode.REST and String(b.spots.row(b.spot).get("kind", "")) == "lean"}


static func _on_back(b: Body, gun: String) -> PackedByteArray:
	for c: Dictionary in b.arms.carried:
		if gun != "" and String(c.get("gun", "")) == gun:
			return c.get("kit", PackedByteArray())
	return PackedByteArray()


static func _shown(gun: String) -> String:
	return gun if gun != "fists" else ""


## Where somebody is drawn who isn't us: in here, on a boat too.
func where(id: int) -> Vector3:
	var a: Array = _at[id]
	return a[0] if a[2] == null else (a[2] as Boats.Boat).hull.get_global_transform_interpolated() * (a[0] as Vector3)


func _other(id: int, tick: float, delta: float) -> void:
	var p := Game.people.position(id, tick)
	var x := Game.people.extra(id)
	if x.size() != Players.LOOKS:
		return
	if hides.is_valid():               # on a floor over us with nothing but walls round it
		if _hidden.size() > 600:       # whoever is hidden is never drawn, so nothing says when they are gone
			_hidden.clear()
		if not _hidden.has(id) or (id + Engine.get_process_frames()) % 12 == 0:
			_hidden[id] = hides.call(Vector3(p[0], p[1], p[2]))
		if _hidden[id]:
			return
	var to := world.from_world(p[0], p[1], p[2])
	var yaw := x[0] / 256.0 * TAU
	var on := Boats.deck_at(Vector3(p[0], p[1], p[2]), tick)
	var ship: Boats.Boat = on[0] if not on.is_empty() else null
	if ship != null:                   # on a deck: where they stand on it, and it is somewhere else by now
		to = on[1]
	var was: Array = _at.get_or_add(id, [to, yaw, ship])
	if was[2] != ship:
		was[0] = to
		was[2] = ship
	var at: Vector3 = was[0]
	at = to if at.distance_to(to) > 3.0 else at.lerp(to, 1.0 - exp(-22.0 * delta))
	yaw = lerp_angle(float(was[1]), yaw, 1.0 - exp(-16.0 * delta))
	was[0] = at
	was[1] = yaw
	var vel := Game.people.velocity(id)
	if ship != null:
		at = ship.hull.get_global_transform_interpolated() * at
		vel -= ship.vel_at(Vector3(p[0], p[1], p[2]))
		vel = vel if vel.length() > 0.3 else Vector3.ZERO
	var mode := x[3] & 15
	var spot := x.decode_s16(7)
	if mode == Body.Mode.REST and spot >= Players.Body.Spots.HIDE:
		return                         # in a wardrobe, under a bed
	var seats: Array = players.spots.seats
	var guns := Players.guns_of(x)
	var look := {"at": at, "yaw": yaw, "look_yaw": x[1] / 256.0 * TAU, "pitch": x.decode_s8(2) / 80.0,
		"vel": vel, "mode": mode, "stance": x[3] >> 4, "aiming": x[4] & 1 == 1, "high": x[4] & 4 != 0, "stun": x[4] & 8 != 0,
		"gesture": x[5] & 15, "kick": (x[5] >> 4) / 15.0, "way": x[6] / 255.0, "under": p[1] < Body.FLOAT - 0.35,
		"gun": _shown(guns[0]), "lit": x[4] & 2 != 0, "back": guns[1], "back_two": guns[2], "hip": guns[3], "raised": x[4] & 16 != 0, "loading": x[4] & 32 != 0, "carry": x[4] & 64 != 0,
		"lean": mode == Body.Mode.REST and spot >= 0 and spot < seats.size() and String((seats[spot] as Dictionary).get("kind", "")) == "lean"}
	if Smith.worn.has(id):
		look.kit = Smith.kit_of(id, String(look.gun))
		look.back_kit = Smith.kit_of(id, String(look.back))
		look.back_two_kit = Smith.kit_of(id, String(look.back_two))
	if mode == Body.Mode.RIDE and fleet != null:
		fleet.sit(look, fleet.ride_of(Players.peer_of(id)), spot, x[6] / 255.0)
	if marks.has(id):
		look.mark = marks[id]
	if shown.has(id) and mode != Body.Mode.RIDE:
		dogs.note(id, at, (look.vel as Vector3).length(), look.raised)
	if not rods.is_empty() and not Players.is_city(id):
		_fishes(look, Players.peer_of(id))
	if dogs.pets(id):
		_pets(look)
	crowd.show_one(id, look, _outfit)
	if x[4] & Players.WITH_DOG != 0 and shown.has(id):
		var n: Person = shown[id]
		dogs.show_one(id, at, yaw, look.vel, n.position + n.basis * n.hand_at(0), delta)


## Both hands on a rod, not on a wheel.
func _fishes(look: Dictionary, peer: int) -> void:
	if rods.has(peer):
		look.rod = rods[peer]
		if look.has("wheel"):
			look.wheel = {}


## Down to the dog, a hand on its back.
static func _pets(look: Dictionary) -> void:
	if int(look.mode) == Body.Mode.GROUND and (look.vel as Vector3).length() < 0.4 and not bool(look.raised):
		look.stance = Body.Stance.CROUCH
		look.gesture = 15
		look.way = 8 / 255.0


## Which umbrella somebody has with them. Most here don't bother.
static func umbrella(id: int) -> int:
	var dice := absi(hash([id, "umbrella"]))
	if not Players.is_city(id) or Officer.is_one(id) or Cast.is_one(id) or dice % 4 != 0:
		return -1
	return dice / 4 % 7 if dice % 3 else 0


func _name(id: int, n: Person) -> void:
	if id != Players.id_of(Net.my_peer()) and not Players.is_city(id) and Ids.kind_of(id) == Ids.Kind.PERSON:
		var l := Label3D.new()
		l.text = String((Net.players.get(Players.peer_of(id), {}) as Dictionary).get("name", ""))
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 2.05
		l.pixel_size = 0.004
		l.modulate = Color(1, 1, 1, 0.8)
		l.visibility_range_end = 40.0
		n.add_child(l)
