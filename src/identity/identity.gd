extends Node
## Who the world thinks somebody is. The police keep files on people without a name (src/police/dossier.gd); this is what turns
## one of those into you, and what doesn't:
##
##   the clothes   a bare face in the same jacket, pants and build as somebody they look for, seen by an officer or a city camera
##   the plate     of a car they look for, when it is on your name. On another name only that one is burned
##   the cuffs     whatever papers you had on you are worth nothing any more
##
## Until then a masked robbery belongs to nobody. And it minds people who cover their face where nobody else does: passers-by
## stare, a clerk asks to see it, a bank doesn't ask for long. Host only; what each agency has on us goes to our phone
## (src/phone/apps/nobody). docs/systems/identity.md

const Masks := preload("res://src/clothing/masks.gd")
const Clothes := preload("res://src/clothing/clothes.gd")
const Outfit := preload("res://src/clothing/outfit.gd")
const Aliases := preload("res://src/identity/aliases.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Combat := preload("res://src/combat/combat.gd")
const Police := preload("res://src/police/police.gd")
const Book := preload("res://src/police/book.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Memory := preload("res://src/pop/memory.gd")
const Minds := preload("res://src/pop/minds.gd")
const Senses := preload("res://src/pop/senses.gd")
const Residents := preload("res://src/pop/residents.gd")
const Interiors := preload("res://src/interiors/interiors.gd")
const Rooms := preload("res://src/crime/rooms.gd")
const Theft := preload("res://src/vehicles/security/theft.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Weather := preload("res://src/world/weather.gd")
const Wallet := preload("res://src/economy/wallet.gd")
const Bank := preload("res://src/economy/bank.gd")
const Cost := preload("res://src/core/cost.gd")
const NEAR_BIKE := 14.0
const KNOCKED := 0.45              # how often a fall costs somebody their mask

signal told(peer: int)             # host: what somebody's phone says about them is old

var cars: Cars = null
var players: Players
var masks: Masks
var clothes: Clothes
var police: Police = null
var minds: Minds = null
var residents: Residents = null
var interiors: Interiors = null
var theft: Theft = null
var weather: Weather = null
var strange: Dictionary = {}       # peer -> what is odd about them right now: {cover, place: "", "shop", "bank"}
var dice := RandomNumberGenerator.new()
var _known: Dictionary = {}        # peer -> [does agency n know their face]
var _runs: Dictionary = {}         # "agency plate" -> police.now() when the name behind it comes back
var _since: Dictionary = {}        # peer -> [room, s in there with a covered face, asked, called]
var _fell: Dictionary = {}         # peer -> off their feet already
var _rides: Dictionary = {}        # peer -> the bike they are on


func _ready() -> void:
	if not Net.is_host() or Game.state == null:
		return
	dice = Game.state.rng.stream("identity")
	Clock.tick.connect(_tick)
	clothes.refitted.connect(masks.fit)
	clothes.combat.hit.connect(_hit)
	players.left.connect(_left)
	if police != null:
		police.identity = self
	if minds != null:
		minds.strange = func(peer: int) -> bool: return strange.has(peer)


func _exit_tree() -> void:
	if Clock.tick.is_connected(_tick):
		Clock.tick.disconnect(_tick)
	if police != null:
		police.identity = null
	if minds != null:
		minds.strange = Callable()


func _left(peer: int) -> void:
	for d: Dictionary in [strange, _known, _since, _fell]:
		d.erase(peer)


## What a face is to those who have seen it.
static func face_of(peer: int) -> int:
	return Outfit.number_of(Players.id_of(peer))


static func festival() -> bool:
	var f: Dictionary = Aliases.rows().festival
	var h := fposmod(Clock.game_s / 3600.0 - float(f.day) * 24.0, 168.0)
	return h >= float(f.from) and h < float(f.to)


# ------------------------------------------------------------------------------------------------------------- what is odd
## Does nobody look twice at that piece here?
func normal(p: Dictionary, b: Body, room: Rooms.Room) -> bool:
	if p.is_empty():
		return true
	for w: String in p.get("normal", []):
		match w:
			"any":
				return true
			"cold":
				if room == null and Clothes.cold(weather) == 2:
					return true
			"festival":
				if festival():
					return true
			"bike":
				if room == null and _bike_near(b):
					return true
	return false


func _bike_near(b: Body) -> bool:
	for r: Cars.Row in police.cars.near_ if police != null else []:
		if bool(Cars.Models.row(r.model).shape.get("bike", false)) and r.at.distance_to(b.at()) < NEAR_BIKE:
			return true
	return false


## How much of the face is covered by something that doesn't belong here, 0 = nothing to see.
func odd(peer: int, room: Rooms.Room) -> float:
	var id := Players.id_of(peer)
	var bits := int(Masks.on.get(id, 0))
	if bits & (Masks.MASK | Masks.HELMET) == 0:
		return 0.0
	var b: Body = players.bodies[peer]
	var w := Clothes.wear(id)
	var fine := not bits & Masks.MASK or w.size() == Outfit.BYTES and w[Outfit.FACE * 3] != 0 and normal(Outfit.at(w, Outfit.FACE), b, room)
	if fine and bits & Masks.HELMET:
		fine = normal(Outfit.at(w, Outfit.HELMET), b, room)
	return 0.0 if fine else Masks.cover(id)


## "bank", "shop" or "".
static func _kind(r: Rooms.Room) -> String:
	if r == null:
		return ""
	var use := String(r.of.get("use", ""))
	if use == "offices" and Bank.is_branch(String(r.of.get("name", ""))):
		return "bank"
	return "shop" if use == "shop" or r.row.has("till") or r.row.has("clerk") else ""


func _notice(peer: int, dt: float) -> void:
	var b: Body = players.bodies[peer]
	var r: Rooms.Room = interiors.at(b.at()) if interiors != null else null
	var c := odd(peer, r) if b.health > 0.0 else 0.0
	var kind := _kind(r)
	if c < Masks.HIDDEN:
		strange.erase(peer)
	else:
		strange[peer] = {"cover": c, "place": kind}
	var s: Dictionary = (Aliases.rows().suspicion as Dictionary).get(kind, {})
	if s.is_empty() or c < float(s.least) or police == null:
		_since.erase(peer)
		return
	var x: Array = _since.get_or_add(peer, [r, 0.0, false, false])
	if x[0] != r:
		x = [r, 0.0, false, false]
		_since[peer] = x
	x[1] = float(x[1]) + dt
	var who := _staff(r)
	if not bool(x[2]) and float(x[1]) > float(s.asks) and who != null:
		x[2] = true
		minds.say(who, minds.talk.line(who.one.slot, "face_" + kind))
		who.gaze = b.at()
		who.gaze_t = 4.0
	if not bool(x[3]) and float(s.calls) > 0.0 and float(x[1]) > float(s.calls) and (who != null or kind == "bank"):      # a bank has cameras
		x[3] = true
		var f := police.agencies.whose(b.at())
		var at := b.at()
		police._take(f.book.report({"what": "masked", "x": at.x, "y": at.y, "z": at.z, "desc": Senses.made_out(Minds.worn(Players.id_of(peer)), 0.6)}, Police.now()), float(f.row.dispatch[0]))
		police._note(Players.id_of(peer), "masked", 0)


## Whoever is in there and works there.
func _staff(r: Rooms.Room) -> Residents.Life:
	for l: Residents.Life in residents.close.values() if residents != null else []:
		if r.holds(l.at) and l.mode == Residents.M.OUT and l.held <= 0.0 and l.scared <= 0.0:
			return l
	return null


# ------------------------------------------------------------------------------------------------------- how they find out
## Somebody was seen that well, by an officer or a city camera of that agency: does a file without a name have one now?
func seen(f: Police.Force, says: Dictionary) -> bool:
	return f.book.link(says, Clock.game_s)


## The papers of whoever is in the cuffs go into a bag with a number on it.
func caught(id: int) -> void:
	var peer := Players.peer_of(id)
	var key := Wallet.key_of(peer)
	var n := int(Aliases.of(key).use)
	if n != 0:
		_burn(key, n)


func _burn(key: String, n: int) -> void:
	if not Aliases.burn(key, n):
		return
	for r: Cars.Row in police.cars.rows.values():      # every car on that name comes up on every list now
		if String(r.theft.get("mine", "")) == key and int(r.theft.get("reg", 0)) == n:
			for f in police.forces:
				f.book.put_on_file("evading", 1, {}, {"model": r.model, "color": r.color}, [Police.plate(r.id)], r.at, Clock.game_s)
	for peer: int in players.bodies:
		if Wallet.key_of(peer) == key:
			police._note(Players.id_of(peer), "burned", 0)
			told.emit(peer)


## The plates they look for, one by one: whose is it?
func _run_plates(now: float) -> void:
	var mine := {}                     # plate -> car
	for peer: int in players.bodies:
		var r: Cars.Row = police.cars.rows.get(theft.own(peer))
		if r != null and r.theft.has("mine"):
			mine[Police.plate(r.id)] = r
	if mine.is_empty():
		return
	for f in police.forces:
		for x: Variant in f.book.cases + f.book.files.filter(func(o: Dictionary) -> bool: return int(o.warrant) > 0 and int(o.face) == 0):
			var file := x is Dictionary
			if not file and (x as Book.Case).desc.has("face"):
				continue
			for p: String in x.plates:
				if not mine.has(p):
					continue
				var key := "%d %s" % [f.n, p]
				if not _runs.has(key):
					var slow: Array = Aliases.rows().slow
					_runs[key] = now + dice.randf_range(float(slow[0]), float(slow[1]))
				elif now > float(_runs[key]):
					_runs.erase(key)
					var r: Cars.Row = mine[p]
					var owner_ := String(r.theft.mine)
					var n := int(r.theft.get("reg", 0))
					if n != 0:
						_burn(owner_, n)
						continue
					var who := _peer(owner_)
					if file:
						f.book.name_file(x, face_of(who))
					else:
						(x as Book.Case).desc.face = face_of(who)
					return             # the lists have changed


func _peer(key: String) -> int:
	for peer: int in players.bodies:
		if Wallet.key_of(peer) == key:
			return peer
	return 0


static func knows(f: Police.Force, face: int) -> bool:
	return f.book.cases.any(func(c: Book.Case) -> bool: return c.desc.get("face", 0) == face) or f.book.files.any(func(o: Dictionary) -> bool: return int(o.face) == face and int(o.warrant) > 0)


## Tell them the moment an agency has put their face to something.
func _tell(peer: int) -> void:
	var face := face_of(peer)
	var now: Array = police.forces.map(func(f: Police.Force) -> bool: return knows(f, face))
	var was: Array = _known.get(peer, [])
	if now == was:
		return
	_known[peer] = now
	told.emit(peer)
	for i in now.size():
		if now[i] and not was.is_empty() and not was[i]:
			police._note(Players.id_of(peer), "known", i)
			return


## What each agency has on them, for their own eyes: [{who, knows, wanted, priors, open: [{what, looks, plate, wears}]}]
func summary(peer: int) -> Array:
	var out: Array = []
	if police == null:
		return out
	var id := Players.id_of(peer)
	var face := face_of(peer)
	var says := Clothes.look(id).says as Dictionary      # what is under the mask
	var r: Cars.Row = police.cars.rows.get(theft.own(peer)) if theft != null else null
	var tag := Police.plate(r.id) if r != null else ""
	for f in police.forces:
		var x := {"who": String(f.row.short), "knows": knows(f, face), "wanted": [], "priors": 0, "open": []}
		var list: Array = f.book.files.duplicate()
		for c in f.book.cases:
			list.append({"face": c.desc.get("face", 0), "warrant": c.level, "priors": 0, "crimes": [{"what": c.what, "level": c.level}], "looks": c.desc, "outfits": [c.desc], "cars": [c.car], "plates": c.plates})
		for o: Dictionary in list:
			if int(o.face) == face:
				x.priors = maxi(int(x.priors), int(o.priors))
				if int(o.warrant) > 0:
					(x.wanted as Array).append(String(Dossier.worst(o).what))
			elif int(o.face) == 0 and int(o.warrant) > 0:
				var wears := Dossier.wears(o, says)
				var plate := tag != "" and (o.plates as Array).has(tag)
				if wears or plate:
					(x.open as Array).append({"what": String(Dossier.worst(o).what), "looks": Memory.words(Dossier.describe(o)), "plate": tag if plate else "", "wears": wears})
		out.append(x)
	return out


# ------------------------------------------------------------------------------------------------------------ knocked off
func _hit(id: int, zone: int, _at: Vector3, _by: int, _took: float, _health: float, sure: bool) -> void:
	if sure and zone == Combat.Targets.Zone.HEAD and Players.peer_of(id) > 0 and dice.randf() < KNOCKED * 0.5:
		_off(Players.peer_of(id))


func _off(peer: int) -> void:
	if masks.knock(Players.id_of(peer)):
		clothes.note(peer, "YOUR FACE IS SHOWING")


## The helmet goes on with the first leg over a bike. It stays on until somebody takes it off.
func _mount(peer: int, b: Body) -> void:
	var r: Cars.Row = cars.rows.get(b.ride) if b.mode == Body.Mode.RIDE and cars != null and not b.way_high else null
	if r == null or not Cars.Models.bike(r.model):
		_rides.erase(peer)
		return
	if int(_rides.get(peer, 0)) == r.id or b.way_t < 0.5:
		return
	_rides[peer] = r.id
	var id := Players.id_of(peer)
	var w := Clothes.wear(id)
	var bits := int(Masks.on.get(id, 0))
	if w.size() != Outfit.BYTES or bits & Masks.HELMET:
		return
	var no := Masks.can(w, bits, Masks.HELMET)
	if no == "":
		masks.put(id, Masks.turned(bits, Masks.HELMET))
	elif not Cars.Models.pedal(r.model):
		clothes.note(peer, no)


func _tick(_dt: float) -> void:
	var t0 := Cost.begin()
	var k := 0
	for peer: int in players.bodies:
		var b: Body = players.bodies[peer]
		var down := b.mode == Body.Mode.DOWN
		if down and not bool(_fell.get(peer, false)) and dice.randf() < KNOCKED:
			_off(peer)
		_fell[peer] = down
		if b.mode == Body.Mode.RIDE or _rides.has(peer):
			_mount(peer, b)
		k += 1
		if (Clock.tick_count + k) % 15 == 0 and minds != null:
			_notice(peer, 0.5)
		if (Clock.tick_count + k) % 30 == 7 and police != null:
			_tell(peer)
	if Clock.tick_count % 30 == 19 and police != null and theft != null:
		_run_plates(Police.now())
	Cost.end(&"identity", t0)
