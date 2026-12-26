extends RefCounted
## What is pulled, heard: a trailer's tires, everything loose on it over a bump (most when it is empty), the slack in the
## hitch when the truck stops pulling and starts to brake, a strap that snaps, the winch. Made like the cars' own sounds.

const Voices := preload("res://src/view/voices.gd")
const CarSound := preload("res://src/view/car_sound.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const Trailer := preload("res://src/vehicles/towing/trailer.gd")
const Pull := preload("res://src/vehicles/towing/pull.gd")
const Boat := preload("res://src/vehicles/boat/boat.gd")
const Surfaces := preload("res://src/world/surfaces.gd")
const Hit := CarSound.Hit
const EARSHOT := 45.0
const MOST := 3                    # trailers at a time
const LOOSE := 0.045               # m/s a spring has to move at before anything rattles: a seam in the road is 0.1, a pothole 0.5 and up


class Heard:
	var hits: Voices.Voice
	var tire: Voices.Voice
	var was := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var rest := 0.0                # s until the next rattle
	var vel := 0.0
	var way := 0.0                 # which side of the slack the hitch is on

var _to: Voices
var _cars: Cars
var _on: Dictionary = {}           # trailer -> Heard
var _winch: Dictionary = {}        # truck -> Voice
var _bow: Dictionary = {}          # boat -> [how its ramp hung, moving]
var _t := PackedFloat32Array()


func _init(to: Voices, cars: Cars) -> void:
	_to = to
	_cars = cars
	_t.resize(12)
	cars.towing.linked.connect(_linked)
	cars.towing.parted.connect(_parted)


func update(delta: float, eye: Vector3) -> void:
	var list: Array = []
	for r: Cars.Row in _cars.near_:
		if r.car is Trailer:
			var d := r.car.position.distance_to(eye) - (10.0 if _on.has(r.id) else 0.0)
			if d < EARSHOT and (r.pulled != null or r.vel.length_squared() > 0.3):
				list.append([d, r])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var keep := {}
	for i in mini(list.size(), MOST):
		var r: Cars.Row = list[i][1]
		keep[r.id] = true
		if not _on.has(r.id):
			var n := Heard.new()
			n.hits = _to.add(Voices.Kind.HITS, r.car, Vector3.ZERO, 3.0, 2600.0, 0.6, 0.7)
			n.hits.gain = 0.9
			n.tire = _to.add(Voices.Kind.TIRE, r.car, Vector3(0, -0.4, 0), 2.5, 1300.0, 0.5, 0.35)
			_on[r.id] = n
		_roll(_on[r.id], r)
		_rattle(_on[r.id], r, delta)
	for id: int in _on.keys():
		if not keep.has(id):
			_to.remove((_on[id] as Heard).hits)
			_to.remove((_on[id] as Heard).tire)
			_on.erase(id)
	_reel(eye, delta)


func _roll(h: Heard, r: Cars.Row) -> void:
	var c: Trailer = r.car
	var v := absf(c.speed)
	var w := c.wheels[2]
	var sd: Dictionary = Surfaces.get_def(w.surface)
	_t.fill(0.0)
	_t[0] = v
	_t[1] = w.slip_speed() if not c.freeze else 0.0
	_t[2] = 1.0
	_t[3] = 1.0 if String(sd.sound) == "hard" else 0.0
	_t[4] = 1.0 if String(sd.sound) == "gravel" else 0.0
	_t[5] = 1.0 if String(sd.sound) == "soft" else 0.0
	_t[6] = c.wetness
	_t[7] = 640.0
	_t[8] = clampf(float(sd.rough) * 18.0, 0.0, 1.0)
	h.tire.put(_t)
	h.tire.gain = 0.8 if v > 0.4 else 0.0


func _rattle(h: Heard, r: Cars.Row, delta: float) -> void:
	var c: Trailer = r.car
	h.rest -= delta
	var jolt := 0.0
	var at := 0
	for i in 4:
		var by := absf(c.wheels[i].compression - h.was[i]) / maxf(delta, 1.0 / 60.0)
		h.was[i] = c.wheels[i].compression
		if by > jolt:
			jolt = by
			at = i
	if c.freeze:                       # driven elsewhere: its springs aren't worked out here
		jolt = absf(c.speed) * randf() * randf() * 0.012
	# What stands on it holds things down.
	var light := clampf(1.0 - (c.deck_kg + c.cargo_kg) / maxf(float(c.row.trailer.gross) - float(c.row.trailer.mass), 1.0), 0.25, 1.0)
	if jolt > LOOSE and h.rest <= 0.0 and absf(c.speed) > 0.8:
		var k := clampf((jolt - LOOSE) * 1.8, 0.06, 0.9) * light
		h.rest = randf_range(0.05, 0.13)
		h.hits.at = c.wheels[at].position
		h.hits.trigger(Hit.PANEL if c.row.shape.has("cargo") else Hit.CLUNK, k, randf_range(0.65, 0.85))
		if randf() < 0.6:
			h.hits.trigger(Hit.PING, k * 0.4, randf_range(0.6, 1.1))
	if r.pulled == null or r.pulled.kind != Towing.BALL and r.pulled.kind != Towing.RAIL:
		return
	# The play in the coupler, taken up one way and then the other.
	var pull := (c.speed - h.vel) / maxf(delta, 0.001)
	h.vel = lerpf(h.vel, c.speed, 1.0 - exp(-6.0 * delta))
	var way := signf(pull) if absf(pull) > 4.0 else h.way
	if way != h.way and h.way != 0.0 and h.rest <= 0.0:
		h.rest = 0.25
		h.hits.at = c.cup()
		h.hits.trigger(Hit.CLUNK, 0.3, 0.7)
		h.hits.trigger(Hit.SHUNT, 0.2)
	h.way = way


## An electric winch: it sings while the cable runs.
func _reel(eye: Vector3, delta: float) -> void:
	var keep := {}
	for l: Towing.Link in _cars.towing.links.values():
		var a: Cars.Row = _cars.rows.get(l.by)
		var b: Cars.Row = _cars.rows.get(l.what)
		if l.kind != Towing.DECK or l.way == 0.0 or l.t <= 0.0 or l.t >= 1.0 or a == null or b == null or a.car == null or Models.bike(b.model) or a.car.position.distance_to(eye) > EARSHOT:
			continue
		keep[a.id] = true
		if not _winch.has(a.id):
			_winch[a.id] = _to.add(Voices.Kind.GEAR, a.car, Vector3(0, 0.3, float((Models.row(a.model).shape.get("bed", [0.0]) as Array)[0])), 2.0, 5000.0, 0.8, 0.5)
		var turns := 13.0 if l.way > 0.0 else 9.0
		var v: Voices.Voice = _winch[a.id]
		v.put(PackedFloat32Array([turns * 24.0, turns, 0.8 if l.way > 0.0 else -0.3, 0.7, turns * 41.0, turns, 0.0]))
		v.gain = 0.45
	_bows(eye, delta, keep)
	for id: int in _winch.keys():
		if not keep.has(id):
			_to.remove(_winch[id])
			_winch.erase(id)


## The bow ramp of a landing craft: its cables run, and steel comes down on concrete or shut against the hull.
func _bows(eye: Vector3, delta: float, keep: Dictionary) -> void:
	for id: int in _bow.keys():
		if not _cars.boats.has(id):
			_bow.erase(id)
	for id: int in _cars.boats:
		var r: Cars.Row = _cars.boats[id]
		var b := r.car as Boat
		if b == null or b.deck.is_empty() or b.position.distance_to(eye) > EARSHOT:
			_bow.erase(id)
			continue
		var was: Array = _bow.get(id, [b.ramp, 0.0])
		var way := b.ramp - float(was[0])
		var moves := absf(way) > 0.05 * delta
		var left := 0.12 if moves else float(was[1]) - delta      # it only moves on some frames
		_bow[id] = [b.ramp, left]
		if left > 0.0:
			keep[id] = true
			if not _winch.has(id):
				_winch[id] = _to.add(Voices.Kind.GEAR, b, b.hinge() + Vector3(0, 0.9, 0.3), 2.5, 5000.0, 0.8, 0.5)
			var v: Voices.Voice = _winch[id]
			if moves:
				var turns := 10.0 if way > 0.0 else 7.0
				v.put(PackedFloat32Array([turns * 24.0, turns, 0.8 if way > 0.0 else -0.3, 0.7, turns * 41.0, turns, 0.0]))
			v.gain = 0.5
		elif float(was[1]) > 0.0:
			_ring(b, b.hinge(), [[Hit.CLUNK, 0.8, 0.6], [Hit.PANEL, 0.6, 0.5]])


func _linked(l: Towing.Link) -> void:
	_strike(l, [[Hit.CLUNK, 0.6, 0.8], [Hit.PING, 0.3, 0.7]] if l.kind == Towing.BALL else [[Hit.TICK, 0.5, 0.9]])


func _parted(l: Towing.Link, why: String) -> void:
	if why == "snap":
		_strike(l, [[Hit.PING, 1.0, 0.5], [Hit.PANEL, 0.7, 1.5], [Hit.CLUNK, 0.6, 1.2]])
	elif why in ["knock", "roll"]:
		_strike(l, [[Hit.SHUNT, 0.9, 1.0], [Hit.PANEL, 0.8, 0.8]])
	elif why in ["", "seat"]:
		_strike(l, [[Hit.CLUNK, 0.4, 1.0]])


## Heard where it happens; a car or trailer without a voice of its own gets one for as long as it rings.
func _strike(l: Towing.Link, hits: Array) -> void:
	var r: Cars.Row = _cars.rows.get(l.what)
	if r == null or r.car == null:
		return
	_ring(r.car, Pull.hook(Models.row(r.model).shape, l.end if l.kind == Towing.STRAP else -1.0), hits)


func _ring(on: Node3D, at: Vector3, hits: Array) -> void:
	var v := _to.add(Voices.Kind.HITS, on, at, 3.0, 4000.0, 1.0, 0.7)
	v.gain = 1.0
	for h: Array in hits:
		v.trigger(h[0], h[1], h[2])
	var to := _to
	to.get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if is_instance_valid(to) and to.list.has(v):
			to.remove(v))
