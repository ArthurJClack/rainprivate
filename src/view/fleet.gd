extends Node3D
## Draws every car: the ones close by as a CarView each, all others with one draw call a model. Child of the floating
## origin. Also knows where a car is drawn this frame, for whoever sits in it and for the camera.

const EVERYWHERE := AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)      # for MultiMeshes: or the engine works out their box anew each time one moves
const Lamplight := preload("res://src/view/lamplight.gd")
const Origin := preload("res://src/world/origin.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Models := preload("res://src/vehicles/models.gd")
const CarMesh := preload("res://src/view/car_mesh.gd")
const Kit := preload("res://src/render/kit_models.gd")
const CarView := preload("res://src/view/car_view.gd")
const BikeView := preload("res://src/view/bike_view.gd")
const TrailerView := preload("res://src/view/trailer_view.gd")
const TrailerMesh := preload("res://src/view/trailer_mesh.gd")
const BoatView := preload("res://src/view/boat_view.gd")
const BoatMesh := preload("res://src/view/boat_mesh.gd")
const BikeMesh := preload("res://src/view/bike_mesh.gd")
const Voices := preload("res://src/view/voices.gd")
const CarSound := preload("res://src/view/car_sound.gd")
const Cost := preload("res://src/core/cost.gd")
const DentLook := preload("res://src/view/dent_look.gd")
const Graph := preload("res://src/roads/graph.gd")
const Humps := preload("res://src/roads/humps.gd")
const Streets := preload("res://src/roads/streets.gd")
const Under := preload("res://src/world/underfoot.gd")
const ROCKS := 70.0                # m: so far traffic is seen to go up and down with the road
const NEAR := 45.0
const SLACK := 4.0
const TINY := 150.0                # m from where a car is its simplest and casts no shadow
const ROOM := 256                  # far cars of one model
const ROUND := 16                  # frames until every parked car has been looked at
const HEARD := 5                   # cars besides our own with an engine of their own
const EARSHOT := 110.0

const BUILDS := 8000               # us a frame for putting together shapes that nobody has seen yet
var _seen: Dictionary = {}         # models drawn from close by once
var _till := 0                      # us: after that, no more of them this frame
var world: Origin
var cars: Cars
var players: Players
var near: Dictionary = {}          # car -> CarView
var night := false
var rain := 0.0                    # what comes down, 0 .. 1
var voices: Voices = null          # null: silent
var sounds: Dictionary = {}        # car -> CarSound
var _shut: Dictionary = {}         # car -> how far its doors were open
var first := false                 # the camera is at our eyes
var _many: Dictionary = {}         # model -> {mesh: MultiMesh, who: [cars, by slot]}; no holes, only as many are drawn as there are
var _slots: Dictionary = {}        # car -> [model, slot, where, look, transform, custom data]
var _wrecks: Dictionary = {}       # car -> [node, its dents, which blow, lamps]: dented ones further off
var _time := 0.0
var _lent := 0                      # the car that has the picture of its dash on
var _all: Array = []               # of all cars about, for a look at some of them each frame: _due()
var _gone := 0                     # how many of them had theirs
var _lively: Dictionary = {}       # numbers of those that move
var graph: Graph = null            # the roads: null where there are none
var _humps: Humps = null
var _rock: Dictionary = {}         # car in the traffic -> [m up, slope along, slope across, surface, when to look again]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO        # what hangs here is placed in the shifted space every frame
		for s: Array in _slots.values():
			s[2] = Vector3.INF)


## The dash of the car we look out of, needles and all, onto the panel behind its steering wheel. 0: nobody's.
func cluster(id: int, hud: Control) -> void:
	if _lent != id and near.has(_lent):
		(near[_lent] as CarView).cluster(null, 0.0)
	_lent = id if near.has(id) else 0
	if _lent != 0:
		var t: Texture2D = hud.call(&"glass")
		(near[id] as CarView).cluster(t, float(t.get_width()) / maxf(t.get_height(), 1.0))


## Where a car is drawn, in the space of the floating origin.
func drawn(id: int) -> Transform3D:
	var r: Cars.Row = cars.rows.get(id)
	if r == null:
		return Transform3D()
	var xf := _flat(r)
	var k: Array = _rock.get(id, [])
	if k.is_empty():
		return xf
	var ride := float(Models.row(r.model).shape.ride)
	var feet := xf.origin - xf.basis.y * ride
	var tilt := Basis(xf.basis.x.normalized(), float(k[1])) * Basis(xf.basis.z.normalized(), float(k[2]))
	return Transform3D(tilt * xf.basis, feet + tilt * (xf.origin - feet) + Vector3.UP * float(k[0]))


## The traffic goes along a flat line; its wheels go over what is there. Eases, so nobody sees it jump.
func _feel(r: Cars.Row, xf: Transform3D, d: float, delta: float) -> void:
	if graph == null or not r.npc or d > ROCKS or Models.bare(r.model) or r.car != null and not r.car.freeze:
		_rock.erase(r.id)
		return
	var k: Array = _rock.get(r.id, [])
	if k.is_empty():
		k = [0.0, 0.0, 0.0, "tarmac", 0.0]
		_rock[r.id] = k
	if _time >= float(k[4]):
		k[4] = _time + 0.5
		var n := Streets.nearest(graph, r.at)
		k[3] = String(graph.edges[int(n.edge)].surface) if not n.is_empty() and float(n.off) < 12.0 else "tarmac"
	var fwd := -xf.basis.z
	var side := xf.basis.x
	var h: Array[float] = []
	for a: float in [1.3, -1.3]:
		for x: float in [-0.75, 0.75]:
			var p := xf.origin + fwd * a + side * x
			h.append(Under.relief(p.x, p.z, k[3]) + _humps.lift(p.x + Under.offset.x, p.z + Under.offset.y))
	var w := 1.0 - exp(-14.0 * delta)
	k[0] = lerpf(k[0], (h[0] + h[1] + h[2] + h[3]) * 0.25, w)
	k[1] = lerpf(k[1], (h[0] + h[1] - h[2] - h[3]) / 5.2, w)
	k[2] = lerpf(k[2], (h[1] + h[3] - h[0] - h[2]) / 3.0, w)


func roads(g: Graph) -> void:
	graph = g
	_humps = Humps.new(g)


func _flat(r: Cars.Row) -> Transform3D:
	if r.car == null:
		var at := r.at + r.vel * minf(r.moved, 0.5)
		if Models.boat(r.model):
			at = Cars.Boat.rest(Models.row(r.model), at)
		return Transform3D(Basis(r.q), world.from_world(at.x, at.y, at.z))
	return r.car.get_global_transform_interpolated() if r.car.is_inside_tree() else r.car.transform


func ride_of(peer: int) -> int:
	var r := cars.of(peer)
	return r.id if r != null else 0


## Puts someone's look where the seat is, tilted the way the car is, hands on the wheel if it's theirs.
func sit(look: Dictionary, id: int, seat: int, w: float) -> void:
	var r: Cars.Row = cars.rows.get(id)
	if r == null:
		return
	var xf := drawn(id)
	if Models.bike(r.model):
		_straddle(look, r, xf, seat, w)
		return
	var p := Cars.seated(r.model, seat, w, cars.other_side(r, seat))
	var yaw := xf.basis.get_euler().y
	look.at = xf * (p.at as Vector3)
	look.yaw = yaw + float(p.yaw)
	look.tilt = Basis().slerp(xf.basis.orthonormalized() * Basis(Vector3.UP, -yaw), smoothstep(0.3, 0.9, w))
	look.vel = Vector3.ZERO
	look.goes = r.vel
	look.click = Cars.CLICK
	look.left = (p.at as Vector3).x < 0.0
	if r.npc or r.mate and seat > 0:
		look.belt = Cars.careful(r.id, seat)
	look.perch = float((Models.seats(r.model)[seat] as Dictionary).get("perch", 0.0))
	look.room = 9.0 if Models.boat(r.model) else float(Models.row(r.model).shape.height) - Models.floor_of(r.model) - 0.05
	if seat > 0 and bool(look.aiming) and w >= 1.0:
		look.side = signf((Models.seats(r.model)[seat] as Dictionary).at.x)
		if near.has(id):
			(near[id] as CarView).down[int(p.door)] = Engine.get_process_frames()
	if seat == 0 and r.car != null:
		var rim := Models.rim(r.model)
		look.wheel = {"at": (rim[0] as Vector3) - (p.at as Vector3), "tilt": rim[1], "radius": rim[2], "turn": (near[id] as CarView).rim_angle() if near.has(id) else 0.0, "gear": r.car.gear_now()}
		if near.has(id) and Models.boat(r.model) and Models.pedal(r.model):
			var hands: Array = (near[id] as BoatView).grips()
			look.wheel.grips = [(hands[0] as Vector3) - (p.at as Vector3), (hands[1] as Vector3) - (p.at as Vector3)]
		if Models.manual(r.model):
			look.wheel.lever = Vector3(-(p.at as Vector3).x, 0.40, -0.375)


## The same on two wheels. look.bike: where hands and feet go, in their own space.
func _straddle(look: Dictionary, r: Cars.Row, xf: Transform3D, seat: int, w: float) -> void:
	var on := Cars.astride(xf, r.model, seat, w)
	var yaw := Cars.upright(xf, r.model).basis.get_euler().y
	look.at = on.at
	look.yaw = on.yaw
	look.tilt = Basis().slerp(xf.basis.orthonormalized() * Basis(Vector3.UP, -yaw), smoothstep(0.5, 1.0, float(on.k)))
	look.vel = Vector3.ZERO
	var s: Dictionary = Models.row(r.model).shape
	var sit_: Vector3 = Models.seats(r.model)[seat].at
	var up := Vector3(0, float(s.ride), 0) + sit_
	var turn := Basis()
	var b := {"k": on.k, "seat": seat, "tuck": deg_to_rad(float(s.tuck)), "stands": bool(s.get("stand", false)), "ground": -up.y, "slow": r.vel.length() < 1.1, "reach": 0.0, "lean": 0.0}
	if near.has(r.id) and r.car is Cars.Bike:
		var v: BikeView = near[r.id]
		var p := BikeMesh.parts_of(r.model)
		turn = Basis(p.axis as Vector3, -v.rim_angle())
		b.lean = (r.car as Cars.Bike).lean
		b.reach = (r.car as Cars.Bike).reach
		if p.has("cranks"):
			var feet: Array = []
			for k: float in [-1.0, 1.0]:
				feet.append((p.crank as Vector3) + Basis(Vector3.RIGHT, -v.crank_at) * Vector3(k * 0.125, -k * 0.17, 0) - sit_)
			b.feet = feet
	var hands: Array = []
	var pin := BikeMesh.parts_of(r.model).head as Vector3
	for k: float in [-1.0, 1.0]:
		var grip := Vector3(k * (float(s.bars[2]) - 0.05), float(s.bars[1]) - float(s.ride), float(s.bars[0]))
		hands.append(pin + turn * (grip - pin) - sit_)
	b.hands = hands
	if not b.has("feet"):
		b.feet = [Vector3(-float(s.pegs[2]), float(s.pegs[1]), float(s.pegs[0])) - up, Vector3(float(s.pegs[2]), float(s.pegs[1]), float(s.pegs[0])) - up]
	look.bike = b


## Every frame, before the people: they sit in what is drawn here.
func update(delta: float, cam: Camera3D) -> void:
	var t0 := Cost.begin()
	_time += delta
	var eye := cam.global_position
	_till = Time.get_ticks_usec() + BUILDS
	for r: Cars.Row in cars.near_:
		if not _shut.has(r.id) and not Models.bare(r.model) and (r.npc or not r.riders.is_empty()) and Array(_doors(r)).max() > 0.02:
			_shut[r.id] = PackedFloat32Array()      # someone gets in: worth a voice
	for r: Cars.Row in _due():
		var xf := _flat(r)
		var d := xf.origin.distance_to(eye)
		_feel(r, xf, d, delta)
		if _rock.has(r.id):
			xf = drawn(r.id)
		var v: CarView = near.get(r.id)
		if r.car != null and d < (NEAR if v == null else NEAR + SLACK) and (v != null or _made(r.model)):
			if v == null:
				_free(r.id)
				_clear(r.id)
				v = BikeView.new() if Models.bike(r.model) else TrailerView.new() if Models.trailer(r.model) else BoatView.new() if Models.boat(r.model) else CarView.new()
				v.setup(r)
				add_child(v)
				near[r.id] = v
			v.transform = xf
			v.rain = rain
			v.update(delta, eye, _doors(r), night, _time)
			continue
		if v != null:
			v.queue_free()
			near.erase(r.id)
		_far(r, xf, d)
	for id: int in near.keys():
		if not cars.about.has(id):
			(near[id] as Node).queue_free()
			near.erase(id)
	if _gone >= _all.size():           # once a round
		for id: int in _rock.keys():
			if not cars.about.has(id):
				_rock.erase(id)
		for id: int in _slots.keys():
			if not cars.about.has(id):
				_free(id)
		for id: int in _wrecks.keys():
			if not cars.about.has(id):
				_clear(id)
	Cost.end(&"car_view", t0)
	if voices != null:
		var t1 := Cost.begin()
		_listen(delta, eye)
		Cost.end(&"car_sound", t1)


## May this one be seen from close by? Its models are read on other threads, and until they are here it is drawn like one far
## off. A kind nobody has seen yet takes a while to put together: one of those a frame.
func _made(model: String) -> bool:
	if _seen.has(model):
		return true
	var all := true
	for of: String in ["cabins", "rims", "wheels"]:
		for i in Kit.count(of, model):
			all = Kit.has(of, model, i) and all
	if not Models.bare(model) and not Models.boat(model):
		all = CarMesh.ready(model) and all
	if not all or Time.get_ticks_usec() > _till:
		return false
	_till = 0
	_seen[model] = true
	return true


## Whose turn it is. Most cars are parked far off and stay where they are drawn: a look every ROUND frames will do for them, and
## whoever is found to be on the move then gets one every frame.
func _due() -> Array:
	if _gone >= _all.size():
		_all = cars.about.values()
		_gone = 0
	var out: Dictionary = {}
	for r: Cars.Row in cars.near_:
		out[r.id] = r
	for id: int in _lively.keys():
		var r: Cars.Row = cars.about.get(id)
		if r == null or not _moves(r):
			_lively.erase(id)
		if r != null:
			out[id] = r
	var upto := mini(_gone + ceili(_all.size() / float(ROUND)), _all.size())
	for n in range(_gone, upto):
		var r: Cars.Row = _all[n]
		if not cars.about.has(r.id):
			continue
		if _moves(r):
			_lively[r.id] = true
		out[r.id] = r
	_gone = upto
	return out.values()


static func _moves(r: Cars.Row) -> bool:
	return r.car != null or r.trip != null or r.vel != Vector3.ZERO


## The closest cars that make any noise get a voice, ours a full one.
func _listen(delta: float, eye: Vector3) -> void:
	var me := players.mine()
	var own := me.ride if me != null and me.mode == Body.Mode.RIDE else 0
	var list: Array = []
	for r: Cars.Row in cars.near_:
		if Models.trailer(r.model):
			continue
		var busy: bool = r.look[16] & (Cars.F.RUNNING | Cars.F.HORN) != 0 or r.vel.length_squared() > 0.5 or r.id == own or _shut.has(r.id)
		if busy:
			var d := r.car.position.distance_to(eye) - (15.0 if sounds.has(r.id) else 0.0)
			if d < EARSHOT or r.id == own:
				list.append([d if r.id != own else -1000.0, r])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var keep := {}
	for i in mini(list.size(), HEARD + 1):
		var r: Cars.Row = list[i][1]
		keep[r.id] = true
		var s: CarSound = sounds.get(r.id)
		if s != null and s.full != (r.id == own):
			s.stop()
			s = null
		if s == null:
			s = CarSound.new()
			s.setup(voices, r, r.id == own)
			sounds[r.id] = s
		s.update(delta)
		_latches(r, s)
	for id: int in sounds.keys():
		if not keep.has(id):
			(sounds[id] as CarSound).stop()
			sounds.erase(id)
	voices.inside = null
	if own != 0 and cars.rows.has(own) and near.has(own) and first:
		voices.inside = (cars.rows[own] as Cars.Row).car
		voices.open = (near[own] as CarView).ajar()


## Doors that open or fall shut.
func _latches(r: Cars.Row, s: CarSound) -> void:
	var now: PackedFloat32Array = _shut.get(r.id, PackedFloat32Array())
	var doors := _doors(r)
	var any := false
	for i in doors.size():
		var was := now[i] if i < now.size() else 0.0
		if was <= 0.02 and doors[i] > 0.02:
			s.door(float(Models.doors(r.model)[i].side), false)
		elif was > 0.02 and doors[i] <= 0.02:
			s.door(float(Models.doors(r.model)[i].side), true)
		any = any or doors[i] > 0.0
	if any:
		_shut[r.id] = doors
	else:
		_shut.erase(r.id)


## How far each door is open, from the people on their way through them.
func _doors(r: Cars.Row) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(Models.doors(r.model).size())
	if out.is_empty():
		return out
	var me := players.mine()
	if r.windows & Cars.PRIED or me != null and me.mode == Body.Mode.RIDE and me.ride == r.id and me.way_t < 0.0 and me.way_t > -0.9:
		out[int(Cars.seated(r.model, 0, 1.0).door)] = 1.0
	for seat: int in r.riders:
		var peer: int = r.riders[seat]
		var t := 1.0
		var leaves := false
		var b: Body = players.bodies.get(peer)
		if b != null:
			t = b.way_t
			leaves = b.way_high
		elif Game.people.has(Players.id_of(peer)):      # the news of the car can be quicker than the one of the person
			var x := Game.people.extra(Players.id_of(peer))
			if x.size() == Players.LOOKS:
				t = x[6] / 255.0
				leaves = x[4] & 4 != 0
		if t >= 1.0:
			continue
		var door := int(Cars.seated(r.model, seat, 1.0).door)
		out[door] = maxf(out[door], 1.0 - smoothstep(0.85, 1.0, t) if leaves else smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.72, 0.85, t)))
	return out


func _clear(id: int) -> void:
	if _wrecks.has(id):
		(_wrecks[id][0] as Node).queue_free()
		_wrecks.erase(id)


## The far mesh with this car's own dents. One draw each, but there are never many.
func _wreck(r: Cars.Row, xf: Transform3D, bits: int) -> void:
	var w: Array = _wrecks.get(r.id, [])
	if w.is_empty():
		_free(r.id)
		var n := MeshInstance3D.new()
		n.mesh = CarMesh.far_of(r.model)
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://src/render/car.gdshader")
		var c := Models.color(r.model, r.color)
		mat.set_shader_parameter("paint", Vector3(c.r, c.g, c.b))
		if Models.row(r.model).shape.has("police"):
			mat.set_shader_parameter("stripe", Vector3(0.62, 0.62, 0.60))
		n.material_override = mat
		n.layers |= Lamplight.LAYER
		add_child(n)
		w = [n, null, 0, -1]
		_wrecks[r.id] = w
	var node: MeshInstance3D = w[0]
	node.transform = xf
	var m: ShaderMaterial = node.material_override
	if w[1] != r.shape or int(w[2]) != r.shape.number:
		w[1] = r.shape
		w[2] = r.shape.number
		DentLook.dress(m, r.shape, DentLook.texture(r.shape))
		DentLook.out(m, r.shape)
	if int(w[3]) != bits:
		w[3] = bits
		m.set_shader_parameter("lamps", Vector4((bits & 3) * 0.5, (bits >> 2 & 3) * 0.6, bits >> 4 & 1, bits >> 5 & 1))
		m.set_shader_parameter("more", Vector4(bits >> 6 & 1, 0.0, bits >> 7 & 1, 0.3))


func _far(r: Cars.Row, xf: Transform3D, away: float) -> void:
	if r.shape != null and r.shape.number > 0:
		_wreck(r, xf, _bits(r))
		return
	_clear(r.id)
	var s: Array = _slots.get(r.id, [])
	var bits := _bits(r)
	var kind := r.model + ("+" if Models.bike(r.model) and (r.npc or not r.riders.is_empty()) else "")
	if away > (TINY if s.is_empty() or not String(s[0]).ends_with("~") else TINY - 12.0):
		kind += "~"
	if not s.is_empty() and s[0] != kind:      # someone got on, or off, or it is nearer now
		_free(r.id)
		s = []
	if s.is_empty():
		Kit.soon("cabins", r.model, 0)
		Kit.soon("rims", r.model, 0)
		for i in Kit.count("wheels", r.model):
			Kit.soon("wheels", r.model, i)
		if not _many.has(kind) and Time.get_ticks_usec() > _till:
			return                     # next frame
		var m := _batch(kind)
		var who: Array = m.who
		if who.size() >= ROOM:
			return
		s = [kind, who.size(), Vector3.INF, -1, xf, Color()]
		who.append(r.id)
		(m.mesh as MultiMesh).visible_instance_count = who.size()
		_slots[r.id] = s
	var mesh: MultiMesh = _many[s[0]].mesh
	if (s[2] as Vector3).distance_squared_to(xf.origin) > 0.0001:
		s[2] = xf.origin
		s[4] = xf
		mesh.set_instance_transform(s[1], xf)
	if int(s[3]) != bits:
		s[3] = bits
		var c := Models.color(r.model, r.color)
		s[5] = Color(c.r, c.g, c.b, bits)
		mesh.set_instance_custom_data(s[1], s[5])


## What src/render/car.gdshader reads back.
func _bits(r: Cars.Row) -> int:
	var f := r.look[16]
	var on := mini(f & 3, 2)
	var blink := fmod(_time, 0.72) < 0.38
	return on | ((1 if on > 0 else 0) + (2 if f & Cars.F.BRAKE else 0)) << 2 | (16 if blink and f & Cars.F.LEFT else 0) | (32 if blink and f & Cars.F.RIGHT else 0) | (64 if f & Cars.F.REVERSE else 0) | (128 if f & Cars.F.BRAKE else 0)


func _free(id: int) -> void:
	var s: Array = _slots.get(id, [])
	if s.is_empty():
		return
	var mesh: MultiMesh = _many[s[0]].mesh
	var who: Array = _many[s[0]].who
	var last: int = who.pop_back()
	if last != id:                     # the last one takes the place
		var l: Array = _slots[last]
		l[1] = s[1]
		who[s[1]] = last
		mesh.set_instance_transform(l[1], l[4])
		mesh.set_instance_custom_data(l[1], l[5])
	mesh.visible_instance_count = who.size()
	_slots.erase(id)


func _batch(model: String) -> Dictionary:
	if _many.has(model):
		return _many[model]
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.use_colors = true                # without them the mesh's own colors come out as 0
	var tiny := model.ends_with("~")
	var ridden := model.trim_suffix("~").ends_with("+")
	var id := model.trim_suffix("~").trim_suffix("+")
	m.mesh = BikeMesh.far_bike(id, ridden) if Models.bike(id) else TrailerMesh.far_trailer(id) if Models.trailer(id) else BoatMesh.far_boat(id) if Models.boat(id) else CarMesh.tiny_of(id) if tiny else CarMesh.far_of(id)
	m.custom_aabb = EVERYWHERE
	m.instance_count = ROOM
	m.visible_instance_count = 0
	m.custom_aabb = AABB(Vector3(-3500, -300, -3500), Vector3(7000, 600, 7000))
	for i in ROOM:
		m.set_instance_color(i, Color.WHITE)
	var n := MultiMeshInstance3D.new()
	n.multimesh = m
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/render/car.gdshader")
	if Models.row(id).shape.has("police"):
		mat.set_shader_parameter("stripe", Vector3(0.62, 0.62, 0.60))
	mat.set_shader_parameter("many", true)
	n.material_override = mat
	if tiny:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	_many[model] = {"mesh": m, "who": []}
	return _many[model]


## What wet ground shows of the lamps on cars (Lamplight.movers): the pair that looks at us.
func lit(eye: Vector3, out: Array) -> void:
	for r: Cars.Row in cars.about.values():
		if r.look.size() < 17 or r.look[16] & (3 | Cars.F.BRAKE) == 0 or Models.trailer(r.model) or Models.boat(r.model):
			continue
		var xf := drawn(r.id)
		var to := eye - xf.origin
		var d := to.length()
		if d > Lamplight.MOVES or d < 3.0:
			continue
		var ahead := -xf.basis.z.dot(to) / d
		var f := r.look[16]
		var s: Dictionary = Models.row(r.model).shape
		var front := ahead > 0.0
		var k := (0.55 if f & 3 == 1 else 0.9) * smoothstep(0.0, 0.8, ahead) if front else (0.22 if f & 3 != 0 else 0.0) + (0.6 if f & Cars.F.BRAKE else 0.0)
		if front and f & 3 == 0 or k < 0.02:
			continue
		var one := Models.bike(r.model)
		var z := -absf(float(s.nose)) if front else absf(float(s.back))
		for e: float in ([0.0] if one else [-0.62, 0.62]):
			out.append([d, xf * Vector3(e, 0.2 if front else 0.35, z), Color(1.0, 0.93, 0.80) if front else Color(1.0, 0.05, 0.02), k])
