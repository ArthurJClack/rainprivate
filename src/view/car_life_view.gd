extends Node3D
## What sticks to cars and what hangs on them: number plates one can read, tint in the glass, mud and blood on the paint,
## the hose and the cable, crumbs of glass on the road, numbers on the pump. Child of the floating origin.

const EVERYWHERE := AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)      # for MultiMeshes: or the engine works out their box anew each time one moves
const Origin := preload("res://src/world/origin.gd")
const Life := preload("res://src/vehicles/life/life.gd")
const Table := preload("res://src/vehicles/life/table.gd")
const Fleet := preload("res://src/view/fleet.gd")
const Cars := preload("res://src/vehicles/cars.gd")
const Models := preload("res://src/vehicles/models.gd")
const CarMesh := preload("res://src/view/car_mesh.gd")
const Dossier := preload("res://src/police/dossier.gd")
const Dents := preload("res://src/vehicles/dents.gd")
const Players := preload("res://src/actors/players.gd")
const Body := preload("res://src/actors/body.gd")
const Cost := preload("res://src/core/cost.gd")
const FAR := 45.0
const READ := 13.0
const MOST := 48
const WORDS := 8
const PLATE := Vector3(0.31, 0.155, 0.008)
const CRUMBS := 26

var world: Origin
var fleet: Fleet
var life: Life
var _plates := MultiMesh.new()
var _labels: Array[Label3D] = []
var _cords := MeshInstance3D.new()
var _im := ImmediateMesh.new()
var _screens: Array[Label3D] = []
var _worn: Dictionary = {}         # view -> [tint, mud, blood] on it now
var _crumbs := MultiMesh.new()
var _lay: Array = []
static var _where: Dictionary = {} # model -> [front, back] or [back]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.shifted.connect(func(_by: Vector3) -> void:
		position = Vector3.ZERO)
	var box := BoxMesh.new()
	box.size = PLATE
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.60, 0.63, 0.62)
	m.roughness = 0.45
	m.vertex_color_use_as_albedo = true
	box.material = m
	_plates.transform_format = MultiMesh.TRANSFORM_3D
	_plates.use_colors = true
	_plates.mesh = box
	_plates.custom_aabb = EVERYWHERE
	_plates.instance_count = MOST
	_plates.visible_instance_count = 0
	_many(_plates)
	for i in WORDS:
		_labels.append(_label(0.00140, 48, Color(0.05, 0.10, 0.20)))
	for i in 2:
		var l := _label(0.00155, 44, Color(0.03, 0.05, 0.03))
		l.shaded = false
		l.line_spacing = 125.0 / 1.55 - 44.0 * 1.2
		_screens.append(l)
	_cords.mesh = _im
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.012, 0.012, 0.014)
	dark.roughness = 0.6
	_cords.material_override = dark
	_cords.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cords)
	var bit := BoxMesh.new()
	bit.size = Vector3(0.022, 0.008, 0.017)
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.45, 0.58, 0.56)
	g.roughness = 0.05
	g.metallic_specular = 0.9
	bit.material = g
	_crumbs.transform_format = MultiMesh.TRANSFORM_3D
	_crumbs.mesh = bit
	_crumbs.custom_aabb = EVERYWHERE
	_crumbs.instance_count = CRUMBS * 12
	_crumbs.visible_instance_count = 0
	_many(_crumbs)


func _many(m: MultiMesh) -> void:
	var n := MultiMeshInstance3D.new()
	n.multimesh = m
	n.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


func _label(px: float, size: int, c: Color) -> Label3D:
	var l := Label3D.new()
	l.pixel_size = px
	l.font_size = size
	l.outline_size = 0
	l.modulate = c
	l.shaded = true
	l.double_sided = false
	l.visible = false
	l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(l)
	return l


## Where the plates sit, in the car's own space, their faces along +z.
static func spots(model: String) -> Array:
	if _where.has(model):
		return _where[model]
	var out: Array = []
	if Models.bare(model):
		out.append(Transform3D(Basis(Vector3.RIGHT, -0.35), Table.tail(model)))
	else:
		for p: Vector3 in CarMesh.plates(model):
			out.append(Transform3D(Basis(Vector3.UP, PI if p.z < 0.0 else 0.0), p))
	_where[model] = out
	return out


func update(eye: Vector3, night: bool) -> void:
	var t0 := Cost.begin()
	var n := 0
	var words: Array = []
	for r: Cars.Row in life.cars.near_:
		if r.car == null:
			continue
		var d := r.car.position.distance_to(eye)
		if d > FAR:
			continue
		_dress(r)
		if Models.pedal(r.model) or Dossier.bare.has(r.id) or Models.bare(r.model):
			continue
		var xf := fleet.drawn(r.id)
		var list := spots(r.model)
		for i in list.size():
			if n >= MOST or r.shape != null and r.shape.part(Dents.Part.FRONT if i == 0 else Dents.Part.REAR) != Dents.Hang.ON:
				continue
			var at := xf * (list[i] as Transform3D)
			if (eye - at.origin).dot(at.basis.z) < 0.0:
				continue
			_plates.set_instance_transform(n, at)
			_plates.set_instance_color(n, Color.WHITE.lerp(Color(0.16, 0.12, 0.08), clampf(float(r.life.get("m", 0.0)) * 1.1, 0.0, 1.0)))
			n += 1
			if d < READ and float(r.life.get("m", 0.0)) < 0.85:
				words.append([d, at, Dossier.plate(r.id), r])
	_plates.visible_instance_count = n
	words.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in WORDS:
		var l := _labels[i]
		l.visible = i < words.size()
		if l.visible:
			var at: Transform3D = words[i][1]
			l.transform = at.translated_local(Vector3(0, -0.004, PLATE.z * 0.5 + 0.002))
			if l.text != words[i][2]:
				l.text = words[i][2]
	_ropes()
	_show_pump(night)
	_scatter(eye)
	Cost.end(&"car_life_view", t0)


## Tint, mud and blood onto the materials of a car that is drawn whole.
func _dress(r: Cars.Row) -> void:
	var v: Node3D = fleet.near.get(r.id)
	if v == null or not v.has_method(&"soil"):
		return
	var now := [int(r.life.get("t", 0)), snappedf(float(r.life.get("m", 0.0)), 0.05), snappedf(float(r.life.get("b", 0.0)), 0.05)]
	var key := v.get_instance_id()
	if _worn.get(key) == now:
		return
	if _worn.size() > 60:
		_worn.clear()
	_worn[key] = now
	v.call(&"soil", [0.5, 0.68, 0.86, 0.95][clampi(now[0], 0, 3)], now[1], now[2])


func _local(p: Vector3) -> Vector3:
	return world.from_world(p.x, p.y, p.z)


## Hoses to the tank, cables to the plug.
func _ropes() -> void:
	_im.clear_surfaces()
	var list: Array = []
	var mine := life.pumping
	if not mine.is_empty() and bool(mine.on) and life.cars.rows.has(int(mine.get("car", 0))):
		var p: Dictionary = life.sites[int(mine.site)].pumps[int(mine.pump)]
		var r: Cars.Row = life.cars.rows[int(mine.car)]
		if r.car != null:
			list.append([_local(Vector3(float(p.x), float(p.y) + 1.5, float(p.z)) + Basis(Vector3.UP, float(p.yaw)) * Vector3(0, 0, -0.42)), fleet.drawn(r.id) * _near_side(r, Vector3(float(p.x), 0, float(p.z)))])
	for id: int in life.cables:
		var r: Cars.Row = life.cars.rows.get(id)
		if r == null or r.car == null:
			continue
		var post: Dictionary = life.sites[int(life.cables[id][0])].posts[int(life.cables[id][1])]
		var s := Vector3(float(post.screen.x), float(post.screen.y) + 0.95, float(post.screen.z))
		list.append([_local(s), fleet.drawn(id) * _near_side(r, s)])
	if list.is_empty():
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for l: Array in list:
		_rope(l[0], l[1])
	_im.surface_end()


## The flap: behind the back wheel, on the side the hose comes from.
func _near_side(r: Cars.Row, from: Vector3) -> Vector3:
	var p := Table.filler(r.model)
	var q := r.xf().affine_inverse() * Vector3(from.x, r.at.y, from.z)
	p.x = absf(p.x) * (1.0 if q.x > 0.0 else -1.0)
	return p


func _rope(a: Vector3, b: Vector3) -> void:
	const N := 12
	var was := a
	for i in range(1, N + 1):
		var t := i / float(N)
		var p := a.lerp(b, t) + Vector3.DOWN * sin(t * PI) * minf(a.distance_to(b) * 0.28, 0.75)
		var along := (p - was).normalized()
		var x := along.cross(Vector3.UP).normalized() * 0.014
		var y := x.cross(along).normalized() * 0.014
		for k in 4:
			var c0: Vector3 = [x, y, -x, -y][k]
			var c1: Vector3 = [y, -x, -y, x][k]
			for v: Vector3 in [was + c0, p + c0, p + c1, was + c0, p + c1, was + c1]:
				_im.surface_set_normal((c0 + c1).normalized())
				_im.surface_add_vertex(v)
		was = p


## What it says on the pump we stand at.
func _show_pump(_night: bool) -> void:
	var p := life.pumping
	_screens[0].visible = not p.is_empty()
	if p.is_empty():
		return
	var at: Dictionary = life.sites[int(p.site)].pumps[int(p.pump)]
	var turn := Basis(Vector3.UP, float(at.yaw))
	_screens[0].transform = Transform3D(turn, _local(Vector3(float(at.x), float(at.y) + 1.44, float(at.z))) + turn * Vector3(-0.10, 0.128, -0.683))      # on the screens of `pump_island`
	var text := "$%.2f\n%.3f" % [float(p.sum), float(p.l) / Table.GALLON]
	if _screens[0].text != text:
		_screens[0].text = text


func _scatter(_eye: Vector3) -> void:
	var now: Array = life.glass.map(func(g: Array) -> Vector3: return g[0])
	now.append(world.offset_x)
	now.append(world.offset_z)
	if now == _lay:
		return
	_lay = now
	var n := 0
	for g: Array in life.glass.slice(-12):
		var at: Vector3 = g[0]
		for i in CRUMBS:
			var h := hash([at, i])
			var a := (h & 255) / 255.0 * TAU
			var d := sqrt((h >> 8 & 255) / 255.0) * 1.7
			_crumbs.set_instance_transform(n, Transform3D(Basis(Vector3.UP, a * 3.0), _local(at + Vector3(cos(a) * d, 0.012, sin(a) * d))))
			n += 1
	_crumbs.visible_instance_count = n
