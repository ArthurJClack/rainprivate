extends Node3D
## Straps and winch cables: src/vehicles/towing/towing.gd says which there are. A strap hangs in a bow while it is slack
## and shivers when it is tight. Child of the floating origin, like the fleet.

const Origin := preload("res://src/world/origin.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const Towing := preload("res://src/vehicles/towing/towing.gd")
const Pull := preload("res://src/vehicles/towing/pull.gd")
const Fleet := preload("res://src/view/fleet.gd")
const Props := preload("res://src/props/props.gd")
const Ties := preload("res://src/props/ties.gd")
const TowSound := preload("res://src/view/tow_sound.gd")
const PARTS := 14
const SEEN := 90.0
const NET := 40.0                  # m the straps over what is tied down show at

var world: Origin
var cars: Cars
var fleet: Fleet
var props: Props = null:           # what is strapped down in beds
	set(p):
		props = p
		p.ties.changed.connect(func(car: int) -> void: _stale[car] = true)
var _ropes: Dictionary = {}        # what is pulled -> MeshInstance3D
var _nets: Dictionary = {}         # car -> its straps, in the car's own space
var _stale: Dictionary = {}
var _webbing := StandardMaterial3D.new()
var _wire := StandardMaterial3D.new()
var _time := 0.0
var _sound: TowSound = null


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void: position = Vector3.ZERO)
	_webbing.albedo_color = Color(0.86, 0.50, 0.05)
	_webbing.roughness = 0.85
	_webbing.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wire.albedo_color = Color(0.32, 0.32, 0.33)
	_wire.metallic = 0.7
	_wire.roughness = 0.45
	_wire.cull_mode = BaseMaterial3D.CULL_DISABLED


func update(delta: float, eye: Vector3) -> void:
	_time += delta
	if fleet.voices != null:
		if _sound == null:
			_sound = TowSound.new(fleet.voices, cars)
		_sound.update(delta, eye)
	if props != null:
		_strap_down(eye)
	var keep := {}
	for l: Towing.Link in cars.towing.links.values():
		var a: Cars.Row = cars.rows.get(l.by)
		var b: Cars.Row = cars.rows.get(l.what)
		if a == null or b == null or a.car == null or b.car == null or l.kind == Towing.BALL or l.kind == Towing.RAIL:
			continue
		var fa := fleet.drawn(l.by)
		var fb := fleet.drawn(l.what)
		if fa.origin.distance_to(eye) > SEEN:
			continue
		var sa: Dictionary = Models.row(a.model).shape
		var sb: Dictionary = Models.row(b.model).shape
		if l.kind == Towing.DECK and Models.bike(b.model):
			if l.t >= 1.0:
				keep[l.what] = true
				_tie_down(_rope(l), fa, fb, sa, sb)
			continue
		if l.kind == Towing.DECK and Models.boat(a.model):
			keep[l.what] = true
			_lash(_rope(l), fa, fb, Models.row(a.model), sb)
			continue
		if Models.boat(b.model):
			keep[l.what] = true
			_hold_boat(_rope(l), fa, fb, sa, b.model, l.t >= 1.0)
			continue
		var from: Vector3
		var to: Vector3
		var slack := 0.0
		if l.kind == Towing.STRAP:
			from = fa * Pull.hook(sa, 1.0)
			to = fb * Pull.hook(sb, l.end)
			slack = maxf(l.long - from.distance_to(to), 0.0)
		else:
			var near := -1.0 if l.seat.basis.z.z > 0.0 else 1.0
			from = fa * Vector3(0, float(sa.flat) - float(sa.ride) + 0.16, float(sa.bed[0]) + 0.3)
			to = fb * Pull.hook(sb, near)
		keep[l.what] = true
		_draw_rope(_rope(l), from, to, slack, 0.028 if l.kind == Towing.STRAP else 0.007, l.pull)
	for id: int in _ropes.keys():
		if not keep.has(id):
			(_ropes[id] as Node).queue_free()
			_ropes.erase(id)


## Straps from rail to rail over what is tied down in a bed.
func _strap_down(eye: Vector3) -> void:
	for car: int in _nets.keys():
		if not props.ties.any(car) or not cars.rows.has(car):
			(_nets[car] as Node).queue_free()
			_nets.erase(car)
	for car: int in props.ties.of:
		var r: Cars.Row = cars.rows.get(car)
		var near := r != null and r.car != null and r.car.position.distance_to(eye) < NET
		if not _nets.has(car):
			if not near:
				continue
			var m := MeshInstance3D.new()
			m.mesh = ImmediateMesh.new()
			m.material_override = _webbing
			add_child(m)
			_nets[car] = m
			_stale[car] = true
		var node: MeshInstance3D = _nets[car]
		node.visible = near
		if not near:
			continue
		node.transform = fleet.drawn(car)
		if _stale.has(car):
			_stale.erase(car)
			_lay_straps(node.mesh, car, Models.row(r.model).shape)


func _lay_straps(m: ImmediateMesh, car: int, s: Dictionary) -> void:
	m.clear_surfaces()
	var rows: Array = []               # what stands side by side: [z, left, right, how high]
	for i: int in props.ties.of[car]:
		var at: Vector3 = (props.ties.on[i][1] as Transform3D).origin
		var size := Ties.size_of(props.row_of(i))
		var in_ := false
		for row: Array in rows:
			if absf(float(row[0]) - at.z) < 0.22:
				row[1] = minf(float(row[1]), at.x - size.x * 0.5)
				row[2] = maxf(float(row[2]), at.x + size.x * 0.5)
				row[3] = maxf(float(row[3]), at.y + size.y)
				in_ = true
				break
		if not in_:
			rows.append([at.z, at.x - size.x * 0.5, at.x + size.x * 0.5, at.y + size.y])
	var low := Towing.floor_of(s) - float(s.ride) + 0.05
	var wide := Ties.half_of(s) + 0.02
	for row: Array in rows:
		var z := float(row[0])
		var top := float(row[3]) + 0.012
		var way := [Vector3(-wide, low, z), Vector3(float(row[1]) - 0.012, top, z), Vector3(float(row[2]) + 0.012, top, z), Vector3(wide, low, z)]
		for k in 3:
			_draw_rope(m, way[k], way[k + 1], 0.0, 0.022, 0.0, false)


func _rope(l: Towing.Link) -> ImmediateMesh:
	if not _ropes.has(l.what):
		var m := MeshInstance3D.new()
		m.mesh = ImmediateMesh.new()
		m.material_override = _webbing if l.kind == Towing.STRAP or Models.bare((cars.rows[l.what] as Cars.Row).model) else _wire
		add_child(m)
		_ropes[l.what] = m
	return (_ropes[l.what] as MeshInstance3D).mesh


## A boat on a cradle: the winch's strap to the eye in its bow, and once it rests two over the stern.
func _hold_boat(m: ImmediateMesh, fa: Transform3D, fb: Transform3D, sa: Dictionary, boat: String, rests: bool) -> void:
	var row := Models.row(boat)
	var sb: Dictionary = row.shape
	var ride := float(sa.ride)
	var post := fa * Vector3(0, float(sa.cradle.high) + 0.42 - ride, float(sa.cradle.post) + 0.1)
	_draw_rope(m, post, fb * Vector3(0, lerpf(float(sb.ride), float(row.boat.bow), 0.3) - float(sb.ride), float(sb.nose) + 0.12), 0.0, 0.024, 0.0)
	if rests:
		var back := fa.affine_inverse()
		for k: float in [-1.0, 1.0]:
			var from := fb * Vector3(k * float(sb.width) * 0.34, float(sb.tail) - float(sb.ride) - 0.05, float(sb.back) + 0.02)
			_draw_rope(m, from, fa * Vector3(k * 0.42, float(sa.cradle.high) - 0.16 - ride, minf((back * from).z - 0.1, float(sa.back) - 0.1)), 0.0, 0.02, 0.0, false)


## A bike in a bed: a strap from the bars and one from the seat down to either side.
func _tie_down(m: ImmediateMesh, fa: Transform3D, fb: Transform3D, sa: Dictionary, sb: Dictionary) -> void:
	m.clear_surfaces()
	var low := Towing.floor_of(sa) + 0.06 - float(sa.ride)
	var wide := float(sa.width) * 0.5 - 0.24
	var back := fa.affine_inverse()
	for p: Vector3 in [Vector3(0, float(sb.bars[1]) - 0.08, float(sb.bars[0])), Vector3(0, float(sb.seat[1]) - 0.1, float(sb.seat[0]) + 0.15)]:
		for k: float in [-1.0, 1.0]:
			var from := fb * (p + Vector3(k * 0.1, -float(sb.ride), 0))
			var on := back * from
			_draw_rope(m, from, fa * Vector3(k * wide, low, clampf(on.z, float(sa.bed[0]) + 0.1, float(sa.bed[1]) - 0.05)), 0.0, 0.016, 0.0, false)


## On a boat's deck: from both ends of it down to the rings along the sides.
func _lash(m: ImmediateMesh, fa: Transform3D, fb: Transform3D, on: Dictionary, sb: Dictionary) -> void:
	m.clear_surfaces()
	var low := float(on.boat.floor) - float(on.shape.ride) + 0.02
	var ring := float(on.boat.deck.half) - 0.30
	var back := fa.affine_inverse()
	for e: float in [-1.0, 1.0]:
		var hook := Pull.hook(sb, e)
		var end := back * (fb * hook)
		var out := signf(end.z - (back * fb.origin).z)
		for k: float in [-1.0, 1.0]:
			var from := back * (fb * (hook + Vector3(k * float(sb.width) * 0.24, 0.02, -e * 0.12)))
			var to := Vector3(signf(from.x - end.x) * ring, low, clampf(end.z + out * 0.42, float(on.boat.deck.z[0]) + 0.25, float(on.boat.deck.z[1]) - 0.1))
			_draw_rope(m, fa * from, fa * to, 0.0, 0.018, 0.0, false)


## A band as wide as `w` to either side, in two crossed strips so it is there from every angle.
func _draw_rope(m: ImmediateMesh, from: Vector3, to: Vector3, slack: float, w: float, pull: float, only: bool = true) -> void:
	if only:
		m.clear_surfaces()
	var way := (to - from).normalized()
	var side := way.cross(Vector3.UP).normalized() * w
	var up := side.cross(way).normalized() * w * 0.35
	var low := minf(sqrt(slack * from.distance_to(to) * 0.375), 0.38)
	var shiver := sin(_time * 90.0) * clampf(pull / 40000.0, 0.0, 1.0) * 0.012
	for across: Vector3 in [side, up]:
		m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := across.cross(way).normalized()
		for i in PARTS + 1:
			var k := float(i) / PARTS
			var at := from.lerp(to, k) + Vector3.DOWN * 4.0 * k * (1.0 - k) * low + Vector3.UP * sin(k * PI) * shiver
			m.surface_set_normal(n)
			m.surface_add_vertex(at - across)
			m.surface_set_normal(n)
			m.surface_add_vertex(at + across)
		m.surface_end()
